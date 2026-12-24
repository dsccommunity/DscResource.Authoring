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
}
