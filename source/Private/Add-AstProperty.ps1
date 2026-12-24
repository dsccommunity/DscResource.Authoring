<#
    .SYNOPSIS
        Recursively collects DSC properties from a class type definition AST.

    .DESCRIPTION
        Walks the base type chain of the supplied type definition AST and adds a
        hashtable describing each property decorated with the [DscProperty()]
        attribute to the supplied list. Properties from base classes are added
        first so that derived class properties override them when the list is
        consumed.

        For every property the element type is resolved by stripping an array
        suffix and unwrapping Nullable[T]. When that element type is an enum
        defined in the same file, or a .NET enum that can be reflected, the enum
        member names are returned as EnumValues and IsEnum is set. A [Flags()]
        enum accepts combinations of its members, so it is marked as an enum
        but returns no EnumValues. When the element type is a class defined in
        the same file, its name is returned as ComplexTypeName so the schema can
        reference a shared definition for it. IgnoreCase tells whether
        PowerShell compares the EnumValues without regard to case, which it does
        unless [ValidateSet()] sets IgnoreCase to false.

    .PARAMETER AllTypeDefinitions
        All type definition AST nodes discovered in the script. Used to resolve
        base class types, enum types and complex class types defined in the same
        file.

    .PARAMETER TypeAst
        The type definition AST to collect properties from.

    .PARAMETER Properties
        The list to which property hashtables are added. Each hashtable contains
        the property Name, TypeName, IsArray, IsKey, IsMandatory,
        IsNotConfigurable, EnumValues, IsEnum, IgnoreCase, PatternValue,
        ComplexTypeName and Description.

    .PARAMETER AllProperties
        Collect every public instance property instead of only those decorated
        with [DscProperty()]. Used for complex classes that describe nested
        values and therefore carry no DSC attributes.

    .EXAMPLE
        $properties = [System.Collections.Generic.List[hashtable]]::new()
        Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

        Collects all [DscProperty()] decorated properties from $typeAst into $properties.

    .OUTPUTS
        Returns no object. The property hashtables are added to the list object
        passed in the Properties parameter.
#>
function Add-AstProperty
{
    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.TypeDefinitionAst[]]
        $AllTypeDefinitions,

        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.TypeDefinitionAst]
        $TypeAst,

        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [System.Collections.Generic.List[hashtable]]
        $Properties,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AllProperties
    )

    $descriptionAttributeNames = @(
        'Description',
        'DescriptionAttribute',
        'System.ComponentModel.Description',
        'System.ComponentModel.DescriptionAttribute'
    )

    foreach ($typeConstraint in $TypeAst.BaseTypes)
    {
        $baseType = $AllTypeDefinitions | Where-Object { $_.Name -eq $typeConstraint.TypeName.Name }
        if ($baseType)
        {
            Add-AstProperty -AllTypeDefinitions $AllTypeDefinitions -TypeAst $baseType -Properties $Properties -AllProperties:$AllProperties
        }
    }

    foreach ($member in $TypeAst.Members)
    {
        $propertyAst = $member -as [System.Management.Automation.Language.PropertyMemberAst]
        if (($null -eq $propertyAst) -or ($propertyAst.IsStatic) -or ($propertyAst.IsHidden))
        {
            continue
        }

        $isDscProperty = $false
        $isKey = $false
        $isMandatory = $false
        $isNotConfigurable = $false
        $validateSetValues = $null
        $validateSetIgnoreCase = $true
        $validatePatternValue = $null
        $description = $null
        foreach ($attr in $propertyAst.Attributes)
        {
            if ($attr.TypeName.Name -eq 'DscProperty')
            {
                $isDscProperty = $true
                foreach ($namedArg in $attr.NamedArguments)
                {
                    switch ($namedArg.ArgumentName)
                    {
                        'Key' { $isKey = $true }
                        'Mandatory' { $isMandatory = $true }
                        'NotConfigurable' { $isNotConfigurable = $true }
                    }
                }
            }

            if ($attr.TypeName.Name -eq 'ValidateSet')
            {
                $validateSetValues = @($attr.PositionalArguments | ForEach-Object { $_.Value })
                foreach ($namedArg in $attr.NamedArguments)
                {
                    if ($namedArg.ArgumentName -ne 'IgnoreCase' -or $namedArg.ExpressionOmitted)
                    {
                        continue
                    }

                    try
                    {
                        $validateSetIgnoreCase = [bool] $namedArg.Argument.SafeGetValue()
                    }
                    catch
                    {
                        # The value is not a constant. Keep the default, which accepts more values.
                        $validateSetIgnoreCase = $true
                    }
                }
            }

            if ($attr.TypeName.Name -eq 'ValidatePattern')
            {
                $validatePatternValue = $attr.PositionalArguments[0].Value
            }

            if ($attr.TypeName.Name -in $descriptionAttributeNames -and $attr.PositionalArguments.Count -gt 0)
            {
                $argument = $attr.PositionalArguments[0]
                if ($argument -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
                    $argument -is [System.Management.Automation.Language.ExpandableStringExpressionAst])
                {
                    $description = $argument.Value
                }
            }
        }

        if (-not $isDscProperty -and -not $AllProperties)
        {
            continue
        }

        $typeName = 'string'
        $elementTypeAst = $null
        if ($propertyAst.PropertyType)
        {
            $typeName = $propertyAst.PropertyType.TypeName.Name
            $elementTypeAst = $propertyAst.PropertyType.TypeName
        }

        # Resolve the element type: strip an array suffix, then unwrap Nullable[T].
        $isArray = $false
        $elementTypeName = $typeName
        if ($elementTypeName -match '^(.+)\[\]$')
        {
            $isArray = $true
            $elementTypeName = $Matches[1]
        }
        elseif ($elementTypeName -match '^(?:System\.Collections\.Generic\.)?(?:I?List|IEnumerable|ICollection|HashSet)\[(.+)\]$')
        {
            $isArray = $true
            $elementTypeName = $Matches[1]
        }

        if ($elementTypeName -match '^(?:System\.)?Nullable\[(.+)\]$')
        {
            $elementTypeName = $Matches[1]
        }

        if ($elementTypeAst -is [System.Management.Automation.Language.ArrayTypeName])
        {
            $elementTypeAst = $elementTypeAst.ElementType
        }

        if ($elementTypeAst -is [System.Management.Automation.Language.GenericTypeName] -and
            $elementTypeAst.GenericArguments.Count -eq 1)
        {
            $elementTypeAst = $elementTypeAst.GenericArguments[0]
        }

        # check if the type is an enum or a class defined in the same file
        $enumValues = $null
        $isEnum = $false
        $ignoreCase = $true
        $complexTypeName = $null
        $enumAst = $AllTypeDefinitions | Where-Object {
            $_.Name -eq $elementTypeName -and $_.IsEnum
        }
        $classAst = $AllTypeDefinitions | Where-Object {
            $_.Name -eq $elementTypeName -and $_.IsClass
        }

        if ($enumAst)
        {
            $isEnum = $true
            $isFlagsEnum = [bool] (@($enumAst)[0].Attributes | Where-Object {
                    $_.TypeName.Name -match '^(System\.)?Flags(Attribute)?$'
                })
            if (-not $isFlagsEnum)
            {
                $enumValues = @(@($enumAst)[0].Members | ForEach-Object { $_.Name })
            }
        }
        elseif ($classAst)
        {
            $complexTypeName = @($classAst)[0].Name
        }
        elseif ($validateSetValues)
        {
            $enumValues = $validateSetValues
            $ignoreCase = $validateSetIgnoreCase
        }
        elseif ($null -ne $elementTypeAst)
        {
            # A .NET enum that is not defined in the file can still be reflected.
            $reflectionType = $null
            try
            {
                $reflectionType = $elementTypeAst.GetReflectionType()
            }
            catch
            {
                $reflectionType = $null
            }

            if ($null -ne $reflectionType -and $reflectionType.IsEnum)
            {
                $isEnum = $true
                if (-not $reflectionType.IsDefined([System.FlagsAttribute], $false))
                {
                    $enumValues = @([System.Enum]::GetNames($reflectionType))
                }
            }
        }

        $Properties.Add(@{
                Name              = $propertyAst.Name
                TypeName          = $typeName
                IsArray           = $isArray
                IsKey             = $isKey
                IsMandatory       = $isMandatory -or $isKey
                IsNotConfigurable = $isNotConfigurable
                EnumValues        = $enumValues
                IsEnum            = $isEnum
                IgnoreCase        = $ignoreCase
                PatternValue      = $validatePatternValue
                ComplexTypeName   = $complexTypeName
                Description       = $description
            })
    }
}
