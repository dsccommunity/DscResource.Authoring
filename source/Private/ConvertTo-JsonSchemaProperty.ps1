<#
    .SYNOPSIS
        Converts a DSC resource property into its JSON schema.

    .DESCRIPTION
        Produces the ordered hashtable that describes one property in the
        embedded JSON schema of an adapted resource manifest. Complex class
        types are emitted as a reference to a shared definition that is added
        to the supplied definitions dictionary, enum values are emitted as an
        enum (under items for array properties, and converted to the mapped
        type for numeric and boolean properties), credentials reference the
        shared PSCredential definition, and every other type is mapped with
        ConvertTo-JsonSchemaType. PowerShell compares the values of an enum and
        of a [ValidateSet()] without regard to case, so string values are
        emitted as an anyOf of the enum, which editors use for completion, and
        a case-insensitive pattern that accepts the other spellings. A
        [ValidateSet()] with IgnoreCase set to false is emitted as a plain
        enum. A [Flags()] enum is emitted as a string without values, because
        it accepts combinations of its members. The property description comes from the class
        comment-based help, then from a [Description()] attribute, then from a
        default sentence.

    .PARAMETER Property
        The property hashtable produced by Add-AstProperty.

    .PARAMETER AllTypeDefinitions
        All type definition AST nodes discovered in the script. Used to build
        definitions for complex class types.

    .PARAMETER Definitions
        The ordered dictionary that collects shared definitions for the $defs
        keyword of the embedded schema. Entries are added as needed.

    .PARAMETER ClassHelp
        Optional hashtable produced by Get-ClassCommentBasedHelp containing
        per-parameter descriptions.

    .PARAMETER AllowNonEcmaPattern
        When specified, [ValidatePattern()] values containing .NET-specific
        regex constructs are still emitted as the pattern keyword.

    .EXAMPLE
        $definitions = [ordered]@{}
        $schema = ConvertTo-JsonSchemaProperty -Property $property -AllTypeDefinitions $allTypes -Definitions $definitions

        Builds the schema for one property and adds any definition it needs to $definitions.

    .OUTPUTS
        Returns an ordered hashtable object describing the JSON schema of the property.
#>
function ConvertTo-JsonSchemaProperty
{
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param
    (
        [Parameter(Mandatory = $true)]
        [hashtable]
        $Property,

        [Parameter()]
        [System.Management.Automation.Language.TypeDefinitionAst[]]
        $AllTypeDefinitions,

        [Parameter(Mandatory = $true)]
        [System.Collections.Specialized.OrderedDictionary]
        $Definitions,

        [Parameter()]
        [hashtable]
        $ClassHelp,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AllowNonEcmaPattern
    )

    $schemaProperty = [ordered]@{}
    $isArray = [bool] $Property['IsArray']
    $itemSchema = $null

    if ($Property['ComplexTypeName'] -and $AllTypeDefinitions)
    {
        Add-JsonSchemaDefinition -Name $Property['ComplexTypeName'] -AllTypeDefinitions $AllTypeDefinitions `
            -Definitions $Definitions -AllowNonEcmaPattern:$AllowNonEcmaPattern

        $itemSchema = [ordered]@{ '$ref' = '#/$defs/{0}' -f $Property['ComplexTypeName'] }
    }
    elseif ($Property['EnumValues'])
    {
        # A [ValidateSet()] on a numeric or boolean property lists its values as strings. Emit the
        # mapped type with the values converted, so a configuration can carry the value as a number.
        $jsonType = ConvertTo-JsonSchemaType -TypeName $Property['TypeName']
        $leaf = $jsonType
        while ($leaf.Contains('items'))
        {
            $leaf = $leaf['items']
        }

        $leafType = if ($leaf.Contains('type')) { $leaf['type'] } else { 'string' }

        if ($leafType -in @('integer', 'number', 'boolean'))
        {
            $typedValues = [System.Collections.Generic.List[object]]::new()
            $convertible = $true
            foreach ($value in $Property['EnumValues'])
            {
                $text = [string] $value
                switch ($leafType)
                {
                    'integer'
                    {
                        $parsedInteger = [System.Int64] 0
                        $convertible = [System.Int64]::TryParse($text, [System.Globalization.NumberStyles]::Integer, [System.Globalization.CultureInfo]::InvariantCulture, [ref] $parsedInteger)
                        $typedValues.Add($parsedInteger)
                    }
                    'number'
                    {
                        $parsedNumber = [System.Double] 0
                        $convertible = [System.Double]::TryParse($text, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref] $parsedNumber)
                        $typedValues.Add($parsedNumber)
                    }
                    'boolean'
                    {
                        $parsedBoolean = $false
                        $convertible = [System.Boolean]::TryParse($text, [ref] $parsedBoolean)
                        $typedValues.Add($parsedBoolean)
                    }
                }

                if (-not $convertible)
                {
                    break
                }
            }

            $itemSchema = [ordered]@{ type = $leafType }
            if ($convertible)
            {
                $itemSchema['enum'] = @($typedValues)
            }
            else
            {
                Write-Verbose "Property '$($Property['Name'])': not every ValidateSet value is a valid $leafType, so the enum keyword is not emitted."
            }
        }
        else
        {
            $values = @($Property['EnumValues'] | ForEach-Object { [string] $_ })
            $itemSchema = [ordered]@{ type = 'string' }

            if ($Property.ContainsKey('IgnoreCase') -and -not $Property['IgnoreCase'])
            {
                $itemSchema['enum'] = $values
            }
            else
            {
                # Regex.Escape also escapes a space, which ECMA 262 does not need.
                $alternatives = $values | ForEach-Object { [regex]::Escape($_) -replace '\\ ', ' ' }
                $itemSchema['anyOf'] = @(
                    [ordered]@{ enum = $values }
                    [ordered]@{ pattern = '^(?i:{0})$' -f ($alternatives -join '|') }
                )
            }
        }
    }
    elseif ($Property['IsEnum'])
    {
        # A [Flags()] enum accepts combinations of its members, so the values are not listed.
        $itemSchema = [ordered]@{ type = 'string' }
    }

    if ($null -ne $itemSchema)
    {
        if ($isArray)
        {
            $schemaProperty['type'] = 'array'
            $schemaProperty['items'] = $itemSchema
        }
        else
        {
            foreach ($key in $itemSchema.Keys)
            {
                $schemaProperty[$key] = $itemSchema[$key]
            }
        }
    }
    else
    {
        $jsonType = ConvertTo-JsonSchemaType -TypeName $Property['TypeName']
        foreach ($key in $jsonType.Keys)
        {
            $schemaProperty[$key] = $jsonType[$key]
        }

        # Credentials reference one shared definition that the adapter can turn into a PSCredential.
        $leaf = $jsonType
        while ($leaf.Contains('items'))
        {
            $leaf = $leaf['items']
        }

        if ($leaf['$ref'] -eq '#/$defs/PSCredential' -and -not $Definitions.Contains('PSCredential'))
        {
            $Definitions['PSCredential'] = [ordered]@{
                type       = 'object'
                properties = [ordered]@{
                    username = [ordered]@{ type = 'string' }
                    password = [ordered]@{ type = 'string' }
                }
            }
        }
    }

    $schemaProperty['title'] = $Property['Name']

    if (-not $Property['EnumValues'] -and $Property['PatternValue'])
    {
        if ($AllowNonEcmaPattern -or (Test-IsEcmaCompatiblePattern -Pattern $Property['PatternValue']))
        {
            $schemaProperty['pattern'] = $Property['PatternValue']
        }
        else
        {
            Write-Warning "Property '$($Property['Name'])': ValidatePattern value contains .NET-specific regex constructs that are not ECMA 262 compatible and will not be emitted. Use -AllowNonEcmaPattern to override."
        }
    }

    if ($Property['IsNotConfigurable'])
    {
        $schemaProperty['readOnly'] = $true
    }

    if ($ClassHelp -and $ClassHelp.Parameters -and $ClassHelp.Parameters.ContainsKey($Property['Name']))
    {
        $schemaProperty['description'] = $ClassHelp.Parameters[$Property['Name']]
    }
    elseif (-not [string]::IsNullOrWhiteSpace($Property['Description']))
    {
        $schemaProperty['description'] = $Property['Description']
    }
    else
    {
        $schemaProperty['description'] = "The $($Property['Name']) property."
    }

    return $schemaProperty
}
