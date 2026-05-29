<#
    .SYNOPSIS
        Builds C# source for a generated DSC resource property type.

    .DESCRIPTION
        The function New-DscResourceAuthoringTypeSource creates the C# source text used by
        Register-DscResourceAuthoringType to compile a resource-specific property object type. The
        generated class exposes one public object-typed property for each JSON schema property so
        PowerShell can provide type conversion and tab completion against the generated .NET type.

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

    $lastDot = $TypeName.LastIndexOf('.')
    $namespace = $TypeName.Substring(0, $lastDot)
    $className = $TypeName.Substring($lastDot + 1)
    $properties = [System.Collections.Generic.List[System.String]]::new()

    if ($Schema.Contains('properties') -and $Schema['properties'] -is [System.Collections.IDictionary])
    {
        foreach ($propertyName in $Schema['properties'].Keys)
        {
            $identifier = [System.String]$propertyName
            $identifier = $identifier -replace '[^A-Za-z0-9_]', '_'
            if ($identifier -notmatch '^[A-Za-z_]')
            {
                $identifier = "_$identifier"
            }

            $properties.Add("        public object $identifier { get; set; }")
        }
    }

    $propertyText = if ($properties.Count -gt 0)
    {
        $properties -join [System.Environment]::NewLine
    }
    else
    {
        '        public object Value { get; set; }'
    }

    if ($PSCmdlet.ShouldProcess($TypeName, 'Create DSC resource authoring type source'))
    {
        return @"
using System;

namespace $namespace
{
    public sealed class $className
    {
$propertyText
    }
}
"@
    }
}