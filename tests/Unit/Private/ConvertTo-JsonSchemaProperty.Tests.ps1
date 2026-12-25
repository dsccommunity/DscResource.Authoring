BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-JsonSchemaProperty' {

    Context 'Scalar property' {

        It 'Maps the type and adds the title and a default description' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Count'; TypeName = 'System.Int32' } -Definitions $definitions

                $result['type'] | Should -BeExactly 'integer'
                $result['title'] | Should -BeExactly 'Count'
                $result['description'] | Should -BeExactly 'The Count property.'
                $definitions.Count | Should -Be 0
            }
        }

        It 'Uses the Description attribute text' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Count'; TypeName = 'int'; Description = 'From the attribute.' } -Definitions $definitions

                $result['description'] | Should -BeExactly 'From the attribute.'
            }
        }

        It 'Prefers the comment-based help description' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $classHelp = @{ Parameters = @{ Count = 'From help.' } }
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Count'; TypeName = 'int'; Description = 'From the attribute.' } `
                    -Definitions $definitions -ClassHelp $classHelp

                $result['description'] | Should -BeExactly 'From help.'
            }
        }

        It 'Marks a NotConfigurable property as readOnly' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'State'; TypeName = 'string'; IsNotConfigurable = $true } -Definitions $definitions

                $result['readOnly'] | Should -BeTrue
            }
        }
    }

    Context 'Enum values' {

        It 'Emits the values and a case-insensitive pattern for a scalar property' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Ensure'; TypeName = 'string'; EnumValues = @('Present', 'Absent') } -Definitions $definitions

                $result['type'] | Should -BeExactly 'string'
                $result.Contains('enum') | Should -BeFalse
                $result['anyOf'] | Should -HaveCount 2
                $result['anyOf'][0]['enum'] | Should -Be @('Present', 'Absent')
                $result['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Present|Absent)$'
            }
        }

        It 'Emits a pattern that accepts the values in any case' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Ensure'; TypeName = 'string'; EnumValues = @('Present', 'Absent') } -Definitions $definitions

                # The inline group is .NET syntax too, so the pattern can be exercised here.
                'present' | Should -Match $result['anyOf'][1]['pattern']
                'ABSENT' | Should -Match $result['anyOf'][1]['pattern']
                'Presents' | Should -Not -Match $result['anyOf'][1]['pattern']
            }
        }

        It 'Escapes regex characters in the values but leaves a space as it is' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Mode'; TypeName = 'string'; EnumValues = @('Not Configured', 'C++', 'a.b') } -Definitions $definitions

                $result['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Not Configured|C\+\+|a\.b)$'
            }
        }

        It 'Emits a plain enum when the ValidateSet is case-sensitive' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Ensure'; TypeName = 'string'; EnumValues = @('Present', 'Absent'); IgnoreCase = $false } -Definitions $definitions

                $result['type'] | Should -BeExactly 'string'
                $result['enum'] | Should -Be @('Present', 'Absent')
                $result.Contains('anyOf') | Should -BeFalse
            }
        }

        It 'Emits a string without values for a Flags enum' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Access'; TypeName = 'FileAccess'; IsEnum = $true } -Definitions $definitions

                $result['type'] | Should -BeExactly 'string'
                $result.Contains('enum') | Should -BeFalse
                $result.Contains('anyOf') | Should -BeFalse
            }
        }

        It 'Emits the enum under items for an array property' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Protocols'; TypeName = 'string[]'; IsArray = $true; EnumValues = @('Http', 'Https') } -Definitions $definitions

                $result['type'] | Should -BeExactly 'array'
                $result.Contains('enum') | Should -BeFalse
                $result['items']['type'] | Should -BeExactly 'string'
                $result['items']['anyOf'][0]['enum'] | Should -Be @('Http', 'Https')
                $result['items']['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Http|Https)$'
            }
        }

        It 'Converts a ValidateSet on a numeric property to an integer enum' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Level'; TypeName = 'System.Nullable[System.Int32]'; EnumValues = @('0', '1', '2') } -Definitions $definitions

                $result['type'] | Should -BeExactly 'integer'
                $result['enum'] | Should -Be @(0, 1, 2)
                $result['enum'][0] | Should -BeOfType [System.Int64]
            }
        }

        It 'Converts a ValidateSet on a numeric array property under items' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Masks'; TypeName = 'System.Int32[]'; IsArray = $true; EnumValues = @('1', '2', '4') } -Definitions $definitions

                $result['type'] | Should -BeExactly 'array'
                $result['items']['type'] | Should -BeExactly 'integer'
                $result['items']['enum'] | Should -Be @(1, 2, 4)
            }
        }

        It 'Converts a ValidateSet on a boolean property to a boolean enum' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Flag'; TypeName = 'System.Boolean'; EnumValues = @('True') } -Definitions $definitions

                $result['type'] | Should -BeExactly 'boolean'
                $result['enum'] | Should -Be @($true)
            }
        }

        It 'Keeps the numeric type and drops the enum when a ValidateSet value is not numeric' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Level'; TypeName = 'int'; EnumValues = @('0', 'High') } -Definitions $definitions

                $result['type'] | Should -BeExactly 'integer'
                $result.Contains('enum') | Should -BeFalse
            }
        }

        It 'Does not emit a pattern when enum values are present' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Ensure'; TypeName = 'string'; EnumValues = @('Present', 'Absent'); PatternValue = '^P' } -Definitions $definitions

                $result.Contains('pattern') | Should -BeFalse
            }
        }
    }

    Context 'Credential property' {

        It 'References and registers the PSCredential definition' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Credential'; TypeName = 'System.Management.Automation.PSCredential' } -Definitions $definitions

                $result['$ref'] | Should -BeExactly '#/$defs/PSCredential'
                $result.Contains('type') | Should -BeFalse
                $definitions['PSCredential']['type'] | Should -BeExactly 'object'
                $definitions['PSCredential']['properties']['username']['type'] | Should -BeExactly 'string'
                $definitions['PSCredential']['properties']['password']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Registers the definition once for an array of credentials' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $null = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Credential'; TypeName = 'PSCredential' } -Definitions $definitions
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Credentials'; TypeName = 'PSCredential[]' } -Definitions $definitions

                $result['type'] | Should -BeExactly 'array'
                $result['items']['$ref'] | Should -BeExactly '#/$defs/PSCredential'
                $definitions.Count | Should -Be 1
            }
        }
    }

    Context 'Complex property' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'TypedResource') 'TypedResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $script:propertyAllTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
            }
        }

        It 'References the class definition and adds it' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Primary'; TypeName = 'Segment'; ComplexTypeName = 'Segment' } `
                    -AllTypeDefinitions $script:propertyAllTypes -Definitions $definitions

                $result['$ref'] | Should -BeExactly '#/$defs/Segment'
                $result.Contains('type') | Should -BeFalse
                $definitions['Segment']['type'] | Should -BeExactly 'object'
                $definitions['Cors']['type'] | Should -BeExactly 'object'
            }
        }

        It 'Wraps an array of a class under items' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Segments'; TypeName = 'Segment[]'; IsArray = $true; ComplexTypeName = 'Segment' } `
                    -AllTypeDefinitions $script:propertyAllTypes -Definitions $definitions

                $result['type'] | Should -BeExactly 'array'
                $result['items']['$ref'] | Should -BeExactly '#/$defs/Segment'
            }
        }

        It 'Falls back to the type map when no type definitions are supplied' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Primary'; TypeName = 'Segment'; ComplexTypeName = 'Segment' } -Definitions $definitions

                # The type map does not know the class, so the property accepts any value.
                $result.Contains('type') | Should -BeFalse
                $result.Contains('$ref') | Should -BeFalse
                $definitions.Count | Should -Be 0
            }
        }
    }

    Context 'ValidatePattern' {

        It 'Emits an ECMA-compatible pattern' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Id'; TypeName = 'string'; PatternValue = '^[a-z]+$' } -Definitions $definitions

                $result['pattern'] | Should -BeExactly '^[a-z]+$'
            }
        }

        It 'Warns and skips a .NET-specific pattern' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Id'; TypeName = 'string'; PatternValue = '\Afoo\Z' } `
                    -Definitions $definitions -WarningVariable warnings -WarningAction SilentlyContinue

                $result.Contains('pattern') | Should -BeFalse
                $warnings | Should -Not -BeNullOrEmpty
            }
        }

        It 'Emits a .NET-specific pattern with -AllowNonEcmaPattern' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Id'; TypeName = 'string'; PatternValue = '\Afoo\Z' } `
                    -Definitions $definitions -AllowNonEcmaPattern

                $result['pattern'] | Should -BeExactly '\Afoo\Z'
            }
        }
    }

    Context 'Validation keywords' {

        It 'Adds the bounds of an integer type' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Level'; TypeName = 'byte' } -Definitions ([ordered]@{})

                $result['minimum'] | Should -Be 0
                $result['maximum'] | Should -Be 255
            }
        }

        It 'Adds the bounds of the inner type of a nullable integer' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Level'; TypeName = 'System.Nullable[System.Byte]' } -Definitions ([ordered]@{})

                $result['type'] | Should -BeExactly 'integer'
                $result['maximum'] | Should -Be 255
            }
        }

        It 'Maps a ValidateRange to minimum and maximum' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Port'
                    TypeName   = 'int'
                    Validation = @(@{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['minimum'] | Should -Be 1
                $result['maximum'] | Should -Be 65535
            }
        }

        It 'Maps a ValidateLength to minLength and maxLength' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Name'
                    TypeName   = 'string'
                    Validation = @(@{ Kind = 'Length'; Arguments = @('1', '64'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['minLength'] | Should -Be 1
                $result['maxLength'] | Should -Be 64
            }
        }

        It 'Maps a ValidateCount to the array and the other attributes to its items' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Tags'
                    TypeName   = 'string[]'
                    IsArray    = $true
                    Validation = @(
                        @{ Kind = 'Count'; Arguments = @('1', '5'); ArgumentTypes = @('Int32', 'Int32') }
                        @{ Kind = 'Length'; Arguments = @('1', '20'); ArgumentTypes = @('Int32', 'Int32') }
                    )
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['minItems'] | Should -Be 1
                $result['maxItems'] | Should -Be 5
                $result.Contains('maxLength') | Should -BeFalse
                $result['items']['minLength'] | Should -Be 1
                $result['items']['maxLength'] | Should -Be 20
            }
        }

        It 'Adds the bounds to the items of <TypeName>' -ForEach @(
            @{ TypeName = 'byte[]' }
            @{ TypeName = 'System.Collections.Generic.List[byte]' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Levels'; TypeName = $TypeName } -Definitions ([ordered]@{})

                $result['type'] | Should -BeExactly 'array'
                $result.Contains('maximum') | Should -BeFalse
                $result['items']['maximum'] | Should -Be 255
            }
        }

        It 'Ignores a ValidateCount on a property that is not an array' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Name'
                    TypeName   = 'string'
                    Validation = @(@{ Kind = 'Count'; Arguments = @('1', '5'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result.Contains('minItems') | Should -BeFalse
            }
        }

        It 'Adds no bounds next to a list of valid values' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name           = 'Tier'
                    TypeName       = 'int'
                    EnumValues     = @('1', '2', '3')
                    HasValidateSet = $true
                    Validation     = @(@{ Kind = 'Range'; Arguments = @('1', '3'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['enum'] | Should -Be @(1, 2, 3)
                $result.Contains('minimum') | Should -BeFalse
            }
        }

        It 'Adds no keywords to an enum type' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Mode'; TypeName = 'Mode'; IsEnum = $true; EnumValues = @('Fast', 'Slow') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result.Contains('minimum') | Should -BeFalse
                $result.Contains('maxLength') | Should -BeFalse
            }
        }

        It 'Puts the pattern of an array property on its items' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Codes'; TypeName = 'string[]'; IsArray = $true; PatternValue = '^[a-z]+$' }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result.Contains('pattern') | Should -BeFalse
                $result['items']['pattern'] | Should -BeExactly '^[a-z]+$'
            }
        }
    }

    Context 'Secrets' {

        It 'Marks a secure string as writeOnly' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Secret'; TypeName = 'securestring' } -Definitions ([ordered]@{})

                $result['type'] | Should -BeExactly 'string'
                $result['writeOnly'] | Should -BeTrue
            }
        }

        It 'Marks a credential as writeOnly next to its reference' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Credential'; TypeName = 'PSCredential' } -Definitions ([ordered]@{})

                $result['$ref'] | Should -BeExactly '#/$defs/PSCredential'
                $result['writeOnly'] | Should -BeTrue
            }
        }

        It 'Marks an array of credentials as writeOnly on the property itself' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Credentials'; TypeName = 'PSCredential[]'; IsArray = $true } -Definitions ([ordered]@{})

                $result['writeOnly'] | Should -BeTrue
            }
        }

        It 'Does not mark a string as writeOnly' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Name'; TypeName = 'string' } -Definitions ([ordered]@{})

                $result.Contains('writeOnly') | Should -BeFalse
            }
        }
    }

    Context 'Default values' {

        It 'Emits the default <Expected> for the type <TypeName>' -ForEach @(
            @{ TypeName = 'string'; Value = 'Present'; Expected = 'Present' }
            @{ TypeName = 'int'; Value = 3; Expected = 3 }
            @{ TypeName = 'double'; Value = 1.5; Expected = 1.5 }
            @{ TypeName = 'double'; Value = 2; Expected = 2 }
            @{ TypeName = 'bool'; Value = $false; Expected = $false }
            @{ TypeName = 'version'; Value = '1.0.0'; Expected = '1.0.0' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName; Value = $Value; Expected = $Expected } {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Value'; TypeName = $TypeName; DefaultValue = $Value } -Definitions ([ordered]@{})

                $result.Contains('default') | Should -BeTrue
                $result['default'] | Should -Be $Expected
            }
        }

        It 'Emits the name of an enum member as the default' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Mode'; TypeName = 'Mode'; IsEnum = $true; EnumValues = @('Fast', 'Slow'); DefaultValue = 'Slow' }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['default'] | Should -BeExactly 'Slow'
            }
        }

        It 'Emits an array default as an array' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Scopes'; TypeName = 'string[]'; IsArray = $true; DefaultValue = @('user') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result | ConvertTo-Json -Compress -Depth 5 | Should -Match '"default":\["user"\]'
            }
        }

        It 'Emits no default when the property has none' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Name'; TypeName = 'string' } -Definitions ([ordered]@{})

                $result.Contains('default') | Should -BeFalse
            }
        }

        It 'Emits no default when the value does not have the type of the schema' -ForEach @(
            @{ TypeName = 'int'; Value = '5' }
            @{ TypeName = 'int'; Value = 1.5 }
            @{ TypeName = 'string'; Value = 5 }
            @{ TypeName = 'bool'; Value = 'true' }
            @{ TypeName = 'string'; Value = @('a', 'b') }
            @{ TypeName = 'hashtable'; Value = 'text' }
            @{ TypeName = 'object'; Value = 'text' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName; Value = $Value } {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Value'; TypeName = $TypeName; DefaultValue = $Value } -Definitions ([ordered]@{})

                $result.Contains('default') | Should -BeFalse
            }
        }

        It 'Emits no default for a secret' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Secret'; TypeName = 'securestring'; DefaultValue = 'secret' } -Definitions ([ordered]@{})

                $result.Contains('default') | Should -BeFalse
            }
        }

        It 'Emits no default for a read-only property' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Status'; TypeName = 'string'; IsNotConfigurable = $true; DefaultValue = 'Unknown' }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result.Contains('default') | Should -BeFalse
            }
        }
    }

    Context 'Null' {

        It 'Rejects null by default' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Comment'; TypeName = 'string' } -Definitions ([ordered]@{})

                $result['type'] | Should -BeExactly 'string'
            }
        }

        It 'Accepts null for a property with AllowNull' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Comment'; TypeName = 'string'; AllowNull = $true } -Definitions ([ordered]@{})

                $result['type'] | Should -Be @('string', 'null')
            }
        }

        It 'Accepts null for a mandatory nullable property' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Limit'; TypeName = 'Nullable[int]'; IsMandatory = $true } -Definitions ([ordered]@{})

                $result['type'] | Should -Be @('integer', 'null')
            }
        }

        It 'Accepts a null array with AllowNull but not a null item' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Owners'; TypeName = 'string[]'; IsArray = $true; AllowNull = $true }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['type'] | Should -Be @('array', 'null')
                $result['items']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Accepts a null item in an array of a nullable type' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Limits'; TypeName = 'Nullable[int][]'; IsArray = $true }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['type'] | Should -BeExactly 'array'
                $result['items']['type'] | Should -Be @('integer', 'null')
            }
        }

        It 'Adds null to the values of a case-insensitive ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Schedule'; TypeName = 'string'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('', 'Daily') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['type'] | Should -Be @('string', 'null')
                $result['anyOf'] | Should -HaveCount 3
                $result['anyOf'][2]['type'] | Should -BeExactly 'null'
            }
        }

        It 'Adds null to the values of a case-sensitive ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Schedule'; TypeName = 'string'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('', 'Daily'); IgnoreCase = $false }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['enum'] | Should -HaveCount 3
                $result['enum'][2] | Should -BeNullOrEmpty
                $result | ConvertTo-Json -Compress -Depth 5 | Should -Match '"enum":\["","Daily",null\]'
            }
        }

        It 'Adds null to the values of a numeric ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Tier'; TypeName = 'int'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('0', '1') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result | ConvertTo-Json -Compress -Depth 5 | Should -Match '"enum":\[0,1,null\]'
            }
        }

        It 'Rejects null when a validation attribute rejects the value null converts to' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Retries'
                    TypeName   = 'int'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Range'; Arguments = @('1', '10'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['type'] | Should -BeExactly 'integer'
            }
        }

        It 'Keeps the pattern of a string that accepts null' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Code'; TypeName = 'string'; AllowNull = $true; PatternValue = '^[a-z]*$' }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{})

                $result['type'] | Should -Be @('string', 'null')
                $result['pattern'] | Should -BeExactly '^[a-z]*$'
            }
        }
    }

    Context 'Null for class and credential properties' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'ValidationResource') 'ValidationResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $script:validationAllTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
            }
        }

        It 'Wraps the reference to a class in an anyOf with null' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Primary'; TypeName = 'Endpoint'; ComplexTypeName = 'Endpoint'; AllowNull = $true }
                $result = ConvertTo-JsonSchemaProperty -Property $property -AllTypeDefinitions $script:validationAllTypes -Definitions ([ordered]@{})

                $result.Contains('$ref') | Should -BeFalse
                $result['anyOf'][0]['$ref'] | Should -BeExactly '#/$defs/Endpoint'
                $result['anyOf'][1]['type'] | Should -BeExactly 'null'
            }
        }

        It 'Keeps writeOnly on a credential that accepts null' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Credential'; TypeName = 'PSCredential'; AllowNull = $true } -Definitions $definitions

                $result['anyOf'][0]['$ref'] | Should -BeExactly '#/$defs/PSCredential'
                $result['writeOnly'] | Should -BeTrue
                $definitions.Contains('PSCredential') | Should -BeTrue
            }
        }
    }

    Context 'A resource that can export' {

        It 'Widens the range of an optional number to include zero' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Port'
                    TypeName   = 'int'
                    Validation = @(@{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -AcceptUnsetValue

                $result['minimum'] | Should -Be 0
                $result['maximum'] | Should -Be 65535
            }
        }

        It 'Keeps the range of <Case>' -ForEach @(
            @{ Case = 'a mandatory number'; Extra = @{ TypeName = 'int'; IsMandatory = $true } }
            @{ Case = 'a nullable number'; Extra = @{ TypeName = 'Nullable[int]' } }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Extra = $Extra } {
                $property = @{
                    Name       = 'Port'
                    Validation = @(@{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') })
                } + $Extra
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -AcceptUnsetValue

                $result['minimum'] | Should -Be 1
            }
        }

        It 'Keeps the range of the items of an array' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Ports'
                    TypeName   = 'int[]'
                    IsArray    = $true
                    Validation = @(@{ Kind = 'Range'; Arguments = @('1', '100'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -AcceptUnsetValue

                $result['items']['minimum'] | Should -Be 1
            }
        }

        It 'Adds zero to the values of an optional numeric ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Tier'; TypeName = 'int'; HasValidateSet = $true; EnumValues = @('1', '2') }

                (ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -AcceptUnsetValue)['enum'] | Should -Be @(1, 2, 0)
                (ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}))['enum'] | Should -Be @(1, 2)
            }
        }

        It 'Adds false to the values of an optional boolean ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Enabled'; TypeName = 'bool'; HasValidateSet = $true; EnumValues = @('true') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -AcceptUnsetValue

                $result['enum'] | Should -Be @($true, $false)
            }
        }

        It 'Accepts null for a property with AllowNull whatever its attributes' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Code'
                    TypeName   = 'string'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Length'; Arguments = @('1', '10'); ArgumentTypes = @('Int32', 'Int32') })
                }

                (ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -AcceptUnsetValue)['type'] | Should -Be @('string', 'null')
                (ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}))['type'] | Should -BeExactly 'string'
            }
        }

        It 'Does not accept null for a property that does not declare it' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'Name'; TypeName = 'string' } -Definitions ([ordered]@{}) -AcceptUnsetValue

                $result['type'] | Should -BeExactly 'string'
            }
        }
    }

    Context 'A nested value' {

        It 'Stays exact for a resource that cannot export' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Mode'; TypeName = 'Mode'; IsEnum = $true; EnumValues = @('Fast', 'Slow') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -NestedValue

                $result['type'] | Should -BeExactly 'string'
                $result['anyOf'] | Should -HaveCount 2
            }
        }

        It 'Accepts null for every property of a resource that can export' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaProperty -Property @{ Name = 'HostName'; TypeName = 'string' } -Definitions ([ordered]@{}) -NestedValue -AcceptUnsetValue

                $result['type'] | Should -Be @('string', 'null')
            }
        }

        It 'Accepts the name or the number of an enum member' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Mode'; TypeName = 'Mode'; IsEnum = $true; EnumValues = @('Fast', 'Slow') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -NestedValue -AcceptUnsetValue

                $result['type'] | Should -Be @('string', 'integer', 'null')
                $result['anyOf'] | Should -HaveCount 4
                $result['anyOf'][2]['type'] | Should -BeExactly 'integer'
                $result['anyOf'][3]['type'] | Should -BeExactly 'null'
            }
        }

        It 'Accepts the number of a Flags enum' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Access'; TypeName = 'Access'; IsEnum = $true }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -NestedValue -AcceptUnsetValue

                $result['type'] | Should -Be @('string', 'integer', 'null')
            }
        }

        It 'Accepts only the listed values and null for a ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Priority'; TypeName = 'string'; HasValidateSet = $true; EnumValues = @('Low', 'High') }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -NestedValue -AcceptUnsetValue

                $result['type'] | Should -Be @('string', 'null')
                $result['anyOf'] | Should -HaveCount 3
            }
        }

        It 'Widens the range of a number to include zero' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name        = 'Port'
                    TypeName    = 'int'
                    IsMandatory = $true
                    Validation  = @(@{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') })
                }
                $result = ConvertTo-JsonSchemaProperty -Property $property -Definitions ([ordered]@{}) -NestedValue -AcceptUnsetValue

                $result['minimum'] | Should -Be 0
            }
        }
    }
}
