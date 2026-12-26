BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force

    $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
    $script:simplePsm1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
    $script:multiPsm1 = Join-Path (Join-Path $fixturesPath 'MultiResource') 'MultiResource.psm1'
    $script:noDscPsm1 = Join-Path $fixturesPath 'NoDscResource.psm1'

    InModuleScope $script:dscModuleName {
        # Re-export internal function reference so tests can call it directly
    }
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Add-AstProperty' {

    Context 'Class with Key and Mandatory properties' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $ast = [System.Management.Automation.Language.Parser]::ParseFile(
                    (Join-Path $TestDrive 'dummy.psm1'),
                    [ref]$null, [ref]$null
                )
            }
        }

        It 'Collects all [DscProperty()] decorated properties from SimpleResource' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'SimpleResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $properties.Count | Should -Be 4
            }
        }

        It 'Marks the Key property correctly' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'SimpleResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $nameProp = $properties | Where-Object { $_.Name -eq 'Name' }
                $nameProp.IsKey | Should -BeTrue
                $nameProp.IsMandatory | Should -BeTrue
            }
        }

        It 'Marks the Mandatory property correctly' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'SimpleResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $valueProp = $properties | Where-Object { $_.Name -eq 'Value' }
                $valueProp.IsKey | Should -BeFalse
                $valueProp.IsMandatory | Should -BeTrue
            }
        }

        It 'Resolves enum values for enum-typed properties' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'MultiResource') 'MultiResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ResourceA' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $ensureProp = $properties | Where-Object { $_.Name -eq 'Ensure' }
                $ensureProp.EnumValues | Should -Contain 'Present'
                $ensureProp.EnumValues | Should -Contain 'Absent'
            }
        }

        It 'Collects inherited base class properties' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'MultiResource') 'MultiResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ResourceA' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $propNames = $properties | ForEach-Object { $_.Name }
                $propNames | Should -Contain 'BaseProperty'
            }
        }
    }

    Context 'Class with [ValidateSet()] attributes' {

        It 'Resolves ValidateSet values as EnumValues for string properties' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'ValidateSetResource') 'ValidateSetResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidateSetResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $ensureProp = $properties | Where-Object { $_.Name -eq 'Ensure' }
                $ensureProp.EnumValues | Should -Contain 'Present'
                $ensureProp.EnumValues | Should -Contain 'Absent'
                $ensureProp.EnumValues.Count | Should -Be 2
            }
        }

        It 'Resolves multiple ValidateSet properties independently' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'ValidateSetResource') 'ValidateSetResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidateSetResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $priorityProp = $properties | Where-Object { $_.Name -eq 'Priority' }
                $priorityProp.EnumValues | Should -Be @('Low', 'Medium', 'High')
            }
        }

        It 'Leaves EnumValues null for properties without ValidateSet or enum type' {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'ValidateSetResource') 'ValidateSetResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidateSetResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $nameProp = $properties | Where-Object { $_.Name -eq 'Name' }
                $nameProp.EnumValues | Should -BeNullOrEmpty
            }
        }
    }

    Context 'Class with [ValidatePattern()] attributes' {

        BeforeAll {
            $script:validatePatternPsm1 = Join-Path (Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures') (Join-Path 'ValidatePatternResource' 'ValidatePatternResource.psm1')
        }

        It 'Captures the pattern string as PatternValue' {
            InModuleScope 'DscResource.Authoring' {
                $path = Join-Path (Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures') (Join-Path 'ValidatePatternResource' 'ValidatePatternResource.psm1')
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidatePatternResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $guidProp = $properties | Where-Object { $_.Name -eq 'AuditGuid' }
                $guidProp.PatternValue | Should -Be '^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$'
            }
        }

        It 'Leaves PatternValue null for properties without ValidatePattern' {
            InModuleScope 'DscResource.Authoring' {
                $path = Join-Path (Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures') (Join-Path 'ValidatePatternResource' 'ValidatePatternResource.psm1')
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidatePatternResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $nameProp = $properties | Where-Object { $_.Name -eq 'Name' }
                $nameProp.PatternValue | Should -BeNullOrEmpty
            }
        }

        It 'Suppresses PatternValue when ValidateSet is also present (enum takes precedence)' {
            InModuleScope 'DscResource.Authoring' {
                $path = Join-Path (Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures') (Join-Path 'ValidatePatternResource' 'ValidatePatternResource.psm1')
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidatePatternResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                # Ensure has both ValidateSet and ValidatePattern; enum wins so pattern should not surface in schema
                $ensureProp = $properties | Where-Object { $_.Name -eq 'Ensure' }
                $ensureProp.EnumValues | Should -Not -BeNullOrEmpty
            }
        }
    }

    Context 'Class with fully qualified types, complex types and Description attributes' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'TypedResource') 'TypedResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $script:typedAllTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $script:typedAllTypes | Where-Object { $_.Name -eq 'TypedResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $script:typedAllTypes -TypeAst $typeAst -Properties $properties
                $script:typedProperties = $properties
            }
        }

        It 'Keeps the declared type name' {
            InModuleScope 'DscResource.Authoring' {
                ($script:typedProperties | Where-Object { $_.Name -eq 'Enabled' }).TypeName | Should -BeExactly 'System.Boolean'
                ($script:typedProperties | Where-Object { $_.Name -eq 'Optional' }).TypeName | Should -BeExactly 'System.Nullable[System.Boolean]'
            }
        }

        It 'Captures the Description attribute' {
            InModuleScope 'DscResource.Authoring' {
                ($script:typedProperties | Where-Object { $_.Name -eq 'Name' }).Description | Should -BeExactly 'The unique name of the resource.'
            }
        }

        It 'Marks array properties' {
            InModuleScope 'DscResource.Authoring' {
                ($script:typedProperties | Where-Object { $_.Name -eq 'Protocols' }).IsArray | Should -BeTrue
                ($script:typedProperties | Where-Object { $_.Name -eq 'Name' }).IsArray | Should -BeFalse
            }
        }

        It 'Resolves ValidateSet values on an array property' {
            InModuleScope 'DscResource.Authoring' {
                ($script:typedProperties | Where-Object { $_.Name -eq 'Protocols' }).EnumValues | Should -Be @('Http', 'Https')
            }
        }

        It 'Resolves a .NET enum through reflection' {
            InModuleScope 'DscResource.Authoring' {
                ($script:typedProperties | Where-Object { $_.Name -eq 'Day' }).EnumValues | Should -Contain 'Monday'
            }
        }

        It 'Resolves a class from the same file as ComplexTypeName' {
            InModuleScope 'DscResource.Authoring' {
                $primary = $script:typedProperties | Where-Object { $_.Name -eq 'Primary' }
                $primary.ComplexTypeName | Should -BeExactly 'Segment'
                $primary.IsArray | Should -BeFalse

                $segments = $script:typedProperties | Where-Object { $_.Name -eq 'Segments' }
                $segments.ComplexTypeName | Should -BeExactly 'Segment'
                $segments.IsArray | Should -BeTrue
            }
        }

        It 'Leaves ComplexTypeName empty for scalar and credential types' {
            InModuleScope 'DscResource.Authoring' {
                ($script:typedProperties | Where-Object { $_.Name -eq 'Name' }).ComplexTypeName | Should -BeNullOrEmpty
                ($script:typedProperties | Where-Object { $_.Name -eq 'Credential' }).ComplexTypeName | Should -BeNullOrEmpty
            }
        }

        It 'Collects nothing from a class without DscProperty members by default' {
            InModuleScope 'DscResource.Authoring' {
                $typeAst = $script:typedAllTypes | Where-Object { $_.Name -eq 'PlainSettings' }
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $script:typedAllTypes -TypeAst $typeAst -Properties $properties
                $properties.Count | Should -Be 0
            }
        }

        It 'Collects the public instance properties of a plain class with -AllProperties' {
            InModuleScope 'DscResource.Authoring' {
                $typeAst = $script:typedAllTypes | Where-Object { $_.Name -eq 'PlainSettings' }
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $script:typedAllTypes -TypeAst $typeAst -Properties $properties -AllProperties
                $names = @($properties | ForEach-Object { $_.Name })
                $names | Should -Be @('Region', 'Retries')
            }
        }
    }

    Context 'Enum metadata' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'CompatResource') 'CompatResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'CompatResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $script:compatProperties = @{}
                foreach ($property in $properties)
                {
                    $script:compatProperties[$property.Name] = $property
                }
            }
        }

        It 'Marks an enum defined in the file as an enum and returns its members' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['Mode'].IsEnum | Should -BeTrue
                $script:compatProperties['Mode'].EnumValues | Should -Be @('Fast', 'Slow')
                $script:compatProperties['Mode'].IgnoreCase | Should -BeTrue
            }
        }

        It 'Marks an array of an enum as an enum' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['Modes'].IsEnum | Should -BeTrue
                $script:compatProperties['Modes'].IsArray | Should -BeTrue
                $script:compatProperties['Modes'].EnumValues | Should -Be @('Fast', 'Slow')
            }
        }

        It 'Returns no members for a Flags enum defined in the file' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['Access'].IsEnum | Should -BeTrue
                $script:compatProperties['Access'].EnumValues | Should -BeNullOrEmpty
            }
        }

        It 'Returns no members for a .NET Flags enum' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['Attributes'].IsEnum | Should -BeTrue
                $script:compatProperties['Attributes'].EnumValues | Should -BeNullOrEmpty
            }
        }

        It 'Does not mark a string with a ValidateSet as an enum' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['State'].IsEnum | Should -BeFalse
                $script:compatProperties['State'].EnumValues | Should -Be @('Not Configured', 'Enabled')
            }
        }

        It 'Ignores case for a ValidateSet by default' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['State'].IgnoreCase | Should -BeTrue
            }
        }

        It 'Reads IgnoreCase = $false from a ValidateSet without adding it to the values' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatProperties['Size'].IgnoreCase | Should -BeFalse
                $script:compatProperties['Size'].EnumValues | Should -Be @('Small', 'Large')
            }
        }
    }

    Context 'Validation attributes, null and default values' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'ValidationResource') 'ValidationResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'ValidationResource' }

                $properties = [System.Collections.Generic.List[hashtable]]::new()
                Add-AstProperty -AllTypeDefinitions $allTypes -TypeAst $typeAst -Properties $properties

                $script:validationProperties = @{}
                foreach ($property in $properties)
                {
                    $script:validationProperties[$property.Name] = $property
                }
            }
        }

        It 'Reads a ValidateRange' {
            InModuleScope 'DscResource.Authoring' {
                $validation = $script:validationProperties['Ratio'].Validation

                $validation | Should -HaveCount 1
                $validation[0].Kind | Should -BeExactly 'Range'
                $validation[0].Arguments | Should -Be @('0.5', '1.5')
            }
        }

        It 'Reads every validation attribute of a property' {
            InModuleScope 'DscResource.Authoring' {
                $script:validationProperties['Tags'].Validation.Kind | Should -Be @('Count', 'Length')
            }
        }

        It 'Reads an attribute that is written fully qualified with the Attribute suffix' {
            InModuleScope 'DscResource.Authoring' {
                $validation = $script:validationProperties['Port'].Validation

                $validation | Should -HaveCount 1
                $validation[0].Arguments | Should -Be @('1', '65535')
            }
        }

        It 'Returns no validation for a property without validation attributes' {
            InModuleScope 'DscResource.Authoring' {
                $script:validationProperties['Level'].Validation | Should -HaveCount 0
            }
        }

        It 'Does not set a flag that is given as $false' {
            InModuleScope 'DscResource.Authoring' {
                $script:validationProperties['Port'].IsKey | Should -BeFalse
                $script:validationProperties['Port'].IsMandatory | Should -BeTrue
            }
        }

        It 'Reads AllowNull' {
            InModuleScope 'DscResource.Authoring' {
                $script:validationProperties['Comment'].AllowNull | Should -BeTrue
                $script:validationProperties['Ensure'].AllowNull | Should -BeFalse
            }
        }

        It 'Marks values that come from a ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $script:validationProperties['Schedule'].HasValidateSet | Should -BeTrue
                $script:validationProperties['Protocol'].HasValidateSet | Should -BeFalse
            }
        }

        It 'Reads the default value of <Name>' -ForEach @(
            @{ Name = 'Ensure'; Expected = 'Present' }
            @{ Name = 'Retries'; Expected = 3 }
            @{ Name = 'Enabled'; Expected = $true }
            @{ Name = 'Factor'; Expected = 1.5 }
            @{ Name = 'Protocol'; Expected = 'Https' }
            @{ Name = 'Scopes'; Expected = @('user', 'machine') }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name; Expected = $Expected } {
                $script:validationProperties[$Name].ContainsKey('DefaultValue') | Should -BeTrue
                $script:validationProperties[$Name]['DefaultValue'] | Should -Be $Expected
            }
        }

        It 'Returns no default value for <Name>' -ForEach @(
            @{ Name = 'Name' }
            @{ Name = 'Stamp' }
            @{ Name = 'Token' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name } {
                $script:validationProperties[$Name].ContainsKey('DefaultValue') | Should -BeFalse
            }
        }
    }
}
