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
        it accepts combinations of its members.

        The bounds of an integer type, [ValidateRange()], [ValidateLength()]
        and [ValidateCount()] are emitted as the matching keywords, see
        Add-JsonSchemaValidationKeyword. A secure string or credential is
        marked as writeOnly. A constant the property is initialized with is
        emitted as the default. A property also accepts null when
        Test-PropertyAllowsNull says so.

        The property description comes from the class comment-based help, then
        from a [Description()] attribute, then from a default sentence.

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

    .PARAMETER NestedValue
        The property belongs to a class that is used as a nested value.

    .PARAMETER AcceptUnsetValue
        The resource can export instances. DSC validates an exported instance
        against this schema, and the adapter returns a property that was not
        set as it is: an optional number is zero and a property that declares
        null is null. The schema then accepts those values too. In a nested
        value, which the adapter returns the way PowerShell serializes it,
        every property accepts null and an enum also accepts the number of a
        member.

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
        $AllowNonEcmaPattern,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $NestedValue,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AcceptUnsetValue
    )

    $typeName = ([string] $Property['TypeName']).Trim()

    # Resolve the type of one value: strip an array suffix or a collection, then unwrap Nullable[T].
    $isArray = [bool] $Property['IsArray']
    $itemTypeName = $typeName
    if ($typeName -match '^(.+)\[\]$')
    {
        $isArray = $true
        $itemTypeName = $Matches[1]
    }
    elseif ($typeName -match '^(?:System\.Collections\.Generic\.)?(?:I?List|IEnumerable|ICollection|HashSet)\[(.+)\]$')
    {
        $isArray = $true
        $itemTypeName = $Matches[1]
    }

    $scalarTypeName = $itemTypeName
    if ($itemTypeName -match '^(?:System\.)?Nullable\[(.+)\]$')
    {
        $scalarTypeName = $Matches[1]
    }

    # ValidateCount applies to the array. The other attributes apply to each value.
    $validation = @($Property['Validation'] | Where-Object { $null -ne $_ })
    $valueValidation = [hashtable[]] @($validation | Where-Object { $_.Kind -ne 'Count' })
    $hasValues = [bool] $Property['EnumValues']

    # An exported instance is validated against this schema. A nested object is returned the way
    # PowerShell serializes it: a property that was not set is null and an enum is its number.
    $acceptNestedShape = $NestedValue -and $AcceptUnsetValue
    $isNestedEnum = $acceptNestedShape -and $Property['IsEnum'] -and -not $Property['HasValidateSet']
    $propertyAllowsNull = $acceptNestedShape -or (Test-PropertyAllowsNull -Property $Property -SkipConstraint:$AcceptUnsetValue)
    $valueAllowsNull = if ($isArray) { Test-PropertyAllowsNull -Property $Property -Item -SkipConstraint:$AcceptUnsetValue } else { $propertyAllowsNull }

    # An optional number that was not set is exported as zero, so zero has to stay valid.
    $includeZero = $AcceptUnsetValue -and -not $isArray -and $itemTypeName -eq $scalarTypeName -and
        ($NestedValue -or -not $Property['IsMandatory'])

    $valueSchema = $null
    if ($Property['ComplexTypeName'] -and $AllTypeDefinitions)
    {
        Add-JsonSchemaDefinition -Name $Property['ComplexTypeName'] -AllTypeDefinitions $AllTypeDefinitions `
            -Definitions $Definitions -AllowNonEcmaPattern:$AllowNonEcmaPattern -AcceptUnsetValue:$AcceptUnsetValue

        $valueSchema = [ordered]@{ '$ref' = '#/$defs/{0}' -f $Property['ComplexTypeName'] }
    }
    elseif ($hasValues)
    {
        # A [ValidateSet()] on a numeric or boolean property lists its values as strings. Emit the
        # mapped type with the values converted, so a configuration can carry the value as a number.
        $jsonType = ConvertTo-JsonSchemaType -TypeName $itemTypeName
        $leafType = if ($jsonType.Contains('type')) { $jsonType['type'] } else { 'string' }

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

            $valueSchema = [ordered]@{ type = $leafType }
            if ($convertible)
            {
                # A number that was not set is exported as zero and a boolean as false.
                $unsetValue = if ($leafType -eq 'boolean') { $false } else { 0 }
                if ($includeZero -and $typedValues -notcontains $unsetValue)
                {
                    $typedValues.Add($unsetValue)
                }

                $valueSchema['enum'] = @($typedValues)
            }
            else
            {
                Write-Verbose "Property '$($Property['Name'])': not every ValidateSet value is a valid $leafType, so the enum keyword is not emitted."
            }
        }
        else
        {
            $values = @($Property['EnumValues'] | ForEach-Object { [string] $_ })
            $valueSchema = [ordered]@{ type = 'string' }

            if ($Property.ContainsKey('IgnoreCase') -and -not $Property['IgnoreCase'])
            {
                $valueSchema['enum'] = $values
            }
            else
            {
                # Regex.Escape also escapes a space, which ECMA 262 does not need.
                $alternatives = $values | ForEach-Object { [regex]::Escape($_) -replace '\\ ', ' ' }
                $valueSchema['anyOf'] = @(
                    [ordered]@{ enum = $values }
                    [ordered]@{ pattern = '^(?i:{0})$' -f ($alternatives -join '|') }
                )
            }

            if ($isNestedEnum)
            {
                $valueSchema['type'] = @('string', 'integer')
                $valueSchema['anyOf'] = @($valueSchema['anyOf']) + [ordered]@{ type = 'integer' }
            }
        }
    }
    elseif ($Property['IsEnum'])
    {
        # A [Flags()] enum accepts combinations of its members, so the values are not listed.
        $valueSchema = [ordered]@{ type = 'string' }
        if ($isNestedEnum)
        {
            $valueSchema['type'] = @('string', 'integer')
        }
    }
    else
    {
        $valueSchema = ConvertTo-JsonSchemaType -TypeName $itemTypeName

        # Credentials reference one shared definition that the adapter can turn into a PSCredential.
        $leaf = $valueSchema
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


    # The bounds of the type and the validation attributes. A list of valid values already limits
    # the value, so it gets none.
    if (-not $Property['ComplexTypeName'] -and -not $Property['IsEnum'] -and -not $hasValues)
    {
        Add-JsonSchemaValidationKeyword -Schema $valueSchema -TypeName $scalarTypeName -Validation $valueValidation -IncludeZero:$includeZero
    }

    if (-not $hasValues -and $Property['PatternValue'])
    {
        if ($AllowNonEcmaPattern -or (Test-IsEcmaCompatiblePattern -Pattern $Property['PatternValue']))
        {
            $valueSchema['pattern'] = $Property['PatternValue']
        }
        else
        {
            Write-Warning "Property '$($Property['Name'])': ValidatePattern value contains .NET-specific regex constructs that are not ECMA 262 compatible and will not be emitted. Use -AllowNonEcmaPattern to override."
        }
    }

    # Lets a schema also accept null. A keyword that lists the valid values has to list null too.
    $addNull = {
        param
        (
            $Schema
        )

        if ($Schema.Contains('type'))
        {
            if ($Schema['type'] -notcontains 'null')
            {
                $Schema['type'] = @($Schema['type']) + 'null'
            }
        }
        elseif ($Schema.Contains('$ref'))
        {
            $reference = $Schema['$ref']
            $Schema.Remove('$ref')
            $Schema['anyOf'] = @(
                [ordered]@{ '$ref' = $reference }
                [ordered]@{ type = 'null' }
            )

            return
        }

        if ($Schema.Contains('enum'))
        {
            $Schema['enum'] = @($Schema['enum']) + $null
        }
        elseif ($Schema.Contains('anyOf') -and @($Schema['anyOf'])[0].Contains('enum'))
        {
            $Schema['anyOf'] = @($Schema['anyOf']) + [ordered]@{ type = 'null' }
        }
    }

    if ($valueAllowsNull)
    {
        & $addNull $valueSchema
    }

    if ($isArray)
    {
        $schemaProperty = [ordered]@{
            type  = if ($propertyAllowsNull) { @('array', 'null') } else { 'array' }
            items = $valueSchema
        }

        foreach ($entry in $validation)
        {
            $count = @($entry.Arguments)
            if ($entry.Kind -eq 'Count' -and $count.Count -eq 2 -and
                $null -ne ($count[0] -as [int]) -and $null -ne ($count[1] -as [int]))
            {
                $schemaProperty['minItems'] = [int] $count[0]
                $schemaProperty['maxItems'] = [int] $count[1]
            }
        }

        if ($valueSchema['writeOnly'])
        {
            # DSC looks for the keyword on the property itself.
            $schemaProperty['writeOnly'] = $true
        }
    }
    else
    {
        $schemaProperty = $valueSchema
    }

    $schemaProperty['title'] = $Property['Name']

    if ($Property['IsNotConfigurable'])
    {
        $schemaProperty['readOnly'] = $true
    }

    # The value a property is initialized with is its default. A property that is read-only or
    # holds a secret gets none, and neither does a value that does not have the type of the schema.
    if ($Property.ContainsKey('DefaultValue') -and -not $Property['IsNotConfigurable'] -and -not $schemaProperty['writeOnly'])
    {
        $defaultValues = @($Property['DefaultValue'])
        $jsonTypes = @($valueSchema['type'])
        $matchesType = $valueSchema.Contains('type') -and ($isArray -or $defaultValues.Count -eq 1)
        foreach ($defaultValue in $defaultValues)
        {
            $isInteger = $defaultValue -is [byte] -or $defaultValue -is [sbyte] -or $defaultValue -is [int16] -or
                $defaultValue -is [uint16] -or $defaultValue -is [int32] -or $defaultValue -is [uint32] -or
                $defaultValue -is [int64] -or $defaultValue -is [uint64]
            $isNumber = $isInteger -or $defaultValue -is [double] -or $defaultValue -is [single] -or $defaultValue -is [decimal]

            if (-not (
                    ($defaultValue -is [string] -and $jsonTypes -contains 'string') -or
                    ($defaultValue -is [bool] -and $jsonTypes -contains 'boolean') -or
                    ($isInteger -and $jsonTypes -contains 'integer') -or
                    ($isNumber -and $jsonTypes -contains 'number')))
            {
                $matchesType = $false
            }
        }

        if ($matchesType)
        {
            $schemaProperty['default'] = if ($isArray) { , $defaultValues } else { $defaultValues[0] }
        }
        else
        {
            Write-Verbose "Property '$($Property['Name'])': the initial value does not have the type of the schema, so the default keyword is not emitted."
        }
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
