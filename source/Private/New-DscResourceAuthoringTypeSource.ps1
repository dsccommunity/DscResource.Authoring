<#
    .SYNOPSIS
        Builds C# source for a generated DSC resource property type.

    .DESCRIPTION
        The function New-DscResourceAuthoringTypeSource creates the C# source text used by
        Register-DscResourceAuthoringType to compile a resource-specific property object type. The
        generated class exposes one public property for each JSON schema property so PowerShell can
        provide type conversion and tab completion against the generated .NET type.

    .PARAMETER TypeName
        The fully qualified .NET type name to generate, including namespace and class name.

    .PARAMETER Schema
        The normalized JSON schema for the DSC resource instance properties.

    .EXAMPLE
        New-DscResourceAuthoringTypeSource -TypeName 'DSC.Test.Company.Tool' -Schema $metadata.Schema

        Builds C# source for a generated authoring type with properties from the schema.

    .OUTPUTS
        Returns C# source code as a string.
#>
function New-DscResourceAuthoringTypeSource
{
    [CmdletBinding(SupportsShouldProcess = $true)]
    [OutputType([System.String])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.String]
        $TypeName,

        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]
        $Schema
    )

    function ConvertTo-CSharpIdentifier
    {
        param
        (
            [Parameter(Mandatory = $true)]
            [System.String]
            $Name,

            [Parameter()]
            [System.String]
            $Fallback = 'Value'
        )

        $identifier = $Name -replace '[^A-Za-z0-9_]', '_'
        if ([System.String]::IsNullOrWhiteSpace($identifier))
        {
            $identifier = $Fallback
        }

        if ($identifier -notmatch '^[A-Za-z_]')
        {
            $identifier = "_$identifier"
        }

        return $identifier
    }

    function ConvertTo-CSharpStringLiteral
    {
        param
        (
            [Parameter(Mandatory = $true)]
            [AllowEmptyString()]
            [System.String]
            $Value
        )

        $escaped = $Value.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
        return '"{0}"' -f $escaped
    }

    function ConvertTo-CSharpLiteral
    {
        param
        (
            [Parameter()]
            [AllowNull()]
            [System.Object]
            $Value
        )

        if ($null -eq $Value)
        {
            return 'null'
        }

        if ($Value -is [System.Boolean])
        {
            return $Value.ToString().ToLowerInvariant()
        }

        if ($Value -is [System.Byte] -or
            $Value -is [System.Int16] -or
            $Value -is [System.Int32] -or
            $Value -is [System.Int64] -or
            $Value -is [System.UInt16] -or
            $Value -is [System.UInt32] -or
            $Value -is [System.UInt64] -or
            $Value -is [System.Single] -or
            $Value -is [System.Double] -or
            $Value -is [System.Decimal])
        {
            return [System.Convert]::ToString($Value, [System.Globalization.CultureInfo]::InvariantCulture)
        }

        if ($Value -is [System.Collections.IDictionary])
        {
            $entries = [System.Collections.Generic.List[System.String]]::new()
            foreach ($key in $Value.Keys)
            {
                $entries.Add('{{ {0}, {1} }}' -f (ConvertTo-CSharpStringLiteral -Value ([System.String]$key)), (ConvertTo-CSharpLiteral -Value $Value[$key]))
            }

            return 'new Hashtable(StringComparer.OrdinalIgnoreCase) { {0} }' -f ($entries -join ', ')
        }

        if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [System.String])
        {
            $items = @($Value | ForEach-Object -Process { ConvertTo-CSharpLiteral -Value $_ })
            return 'new object[] { {0} }' -f ($items -join ', ')
        }

        return ConvertTo-CSharpStringLiteral -Value ([System.String]$Value)
    }

    $lastDot = $TypeName.LastIndexOf('.')
    $namespace = $TypeName.Substring(0, $lastDot)
    $className = $TypeName.Substring($lastDot + 1)
    $properties = [System.Collections.Generic.List[System.String]]::new()
    $enumDefinitions = [System.Collections.Generic.List[System.String]]::new()
    $defaultAssignments = [System.Collections.Generic.List[System.String]]::new()
    $members = [System.Collections.Generic.List[System.String]]::new()

    if ($Schema.Contains('properties') -and $Schema['properties'] -is [System.Collections.IDictionary])
    {
        foreach ($propertyName in $Schema['properties'].Keys)
        {
            $identifier = ConvertTo-CSharpIdentifier -Name ([System.String]$propertyName)
            $propertySchema = $Schema['properties'][$propertyName]
            $propertyType = 'object'
            $enumMembers = [ordered]@{}

            if ($propertySchema -is [System.Collections.IDictionary] -and $propertySchema.Contains('enum'))
            {
                $enumTypeName = '{0}{1}' -f $className, (Get-Culture).TextInfo.ToTitleCase($identifier).Replace('_', '')
                $memberLines = [System.Collections.Generic.List[System.String]]::new()

                foreach ($enumValue in @($propertySchema['enum']))
                {
                    if ($null -eq $enumValue)
                    {
                        continue
                    }

                    $memberIdentifier = ConvertTo-CSharpIdentifier -Name ([System.String]$enumValue) -Fallback 'Value'
                    if ($enumMembers.Contains($memberIdentifier))
                    {
                        $memberIdentifier = '{0}_{1}' -f $memberIdentifier, $enumMembers.Count
                    }

                    $enumMembers[$memberIdentifier] = [System.String]$enumValue
                    $memberLines.Add("        $memberIdentifier")
                }

                if ($memberLines.Count -gt 0)
                {
                    $propertyType = $enumTypeName
                    $enumDefinitions.Add(@"
    public enum $enumTypeName
    {
$($memberLines -join ",$([System.Environment]::NewLine)")
    }
"@)
                }
            }

            if ($propertySchema -is [System.Collections.IDictionary] -and $propertySchema.Contains('default'))
            {
                $defaultValue = $propertySchema['default']
                if ($enumMembers.Count -gt 0 -and $null -ne $defaultValue)
                {
                    $enumMemberName = ($enumMembers.Keys | Where-Object -FilterScript { $enumMembers[$_] -eq [System.String]$defaultValue } | Select-Object -First 1)
                    if ($enumMemberName)
                    {
                        $defaultAssignments.Add("            this.$identifier = $($propertyType.TrimEnd('?')).$enumMemberName;")
                    }
                }
                else
                {
                    $defaultAssignments.Add("            this.$identifier = $(ConvertTo-CSharpLiteral -Value $defaultValue);")
                }
            }

            if ($enumMembers.Count -gt 0)
            {
                $members.Add(@"
        private ${propertyType}? ${identifier}Value;

        public $propertyType $identifier
        {
            get
            {
                return this.${identifier}Value.GetValueOrDefault();
            }

            set
            {
                this.${identifier}Value = value;
            }
        }

        public bool ShouldSerialize$identifier()
        {
            return this.${identifier}Value.HasValue;
        }
"@)
            }
            else
            {
                $properties.Add("        public $propertyType $identifier { get; set; }")
            }
        }
    }

    foreach ($property in $properties)
    {
        $members.Add($property)
    }

    $propertyText = if ($members.Count -gt 0)
    {
        ($members -join [System.Environment]::NewLine) + [System.Environment]::NewLine
    }
    else
    {
        '        public object Value { get; set; }' + [System.Environment]::NewLine
    }

    $constructorAssignments = if ($defaultAssignments.Count -gt 0)
    {
        [System.Environment]::NewLine + ($defaultAssignments -join [System.Environment]::NewLine) + [System.Environment]::NewLine
    }
    else
    {
        [System.Environment]::NewLine
    }

    $constructorText = @"
        public $className()
        {$constructorAssignments        }
"@

    $enumText = if ($enumDefinitions.Count -gt 0)
    {
        ($enumDefinitions -join [System.Environment]::NewLine) + [System.Environment]::NewLine
    }
    else
    {
        ''
    }

    if ($PSCmdlet.ShouldProcess($TypeName, 'Create DSC resource authoring type source'))
    {
        return @"
using System;
using System.Collections;

namespace $namespace
{
$enumText    public sealed class $className
    {
$constructorText

$propertyText
    }
}
"@
    }
}
