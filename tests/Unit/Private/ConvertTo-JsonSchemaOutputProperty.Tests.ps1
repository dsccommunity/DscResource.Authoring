BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-JsonSchemaOutputProperty' {

    Context 'Nullability' {

        It 'Does not let a key property return null' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Name'; TypeName = 'string'; IsKey = $true }

                $result['type'] | Should -BeExactly 'string'
            }
        }

        It 'Lets a property that is not a key return null' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Count'; TypeName = 'int'; IsKey = $false }

                $result['type'] | Should -Be @('integer', 'null')
            }
        }

        It 'Lets a mandatory property that is not a key return null' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Value'; TypeName = 'string'; IsMandatory = $true }

                $result['type'] | Should -Be @('string', 'null')
            }
        }

        It 'Adds null only once for a nullable type' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Limit'; TypeName = 'Nullable[int]' }

                $result['type'] | Should -Be @('integer', 'null')
            }
        }

        It 'Adds no type to a property that accepts any value' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Anything'; TypeName = 'object' }

                $result.Contains('type') | Should -BeFalse
            }
        }
    }

    Context 'Types' {

        It 'Describes an enum as a string without values' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Ensure'; TypeName = 'Ensure'; IsEnum = $true; EnumValues = @('Present', 'Absent') }

                $result['type'] | Should -Be @('string', 'null')
                $result.Contains('enum') | Should -BeFalse
                $result.Contains('anyOf') | Should -BeFalse
            }
        }

        It 'Keeps the type of a property with a ValidateSet' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'KeySize'; TypeName = 'int'; EnumValues = @('1024', '2048') }

                $result['type'] | Should -Be @('integer', 'null')
                $result.Contains('enum') | Should -BeFalse
            }
        }

        It 'Describes a class as an object without a reference' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Primary'; TypeName = 'Segment'; ComplexTypeName = 'Segment' }

                $result['type'] | Should -Be @('object', 'null')
                $result.Contains('$ref') | Should -BeFalse
            }
        }

        It 'Describes an array of a class as an array of objects' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Segments'; TypeName = 'Segment[]'; IsArray = $true; ComplexTypeName = 'Segment' }

                $result['type'] | Should -Be @('array', 'null')
                $result['items']['type'] | Should -BeExactly 'object'
            }
        }

        It 'Describes an array of an enum as an array of strings' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Modes'; TypeName = 'Mode[]'; IsArray = $true; IsEnum = $true }

                $result['type'] | Should -Be @('array', 'null')
                $result['items']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Describes a credential and a secure string as an object' {
            InModuleScope 'DscResource.Authoring' {
                $credential = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Credential'; TypeName = 'PSCredential' }
                $secret = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Secret'; TypeName = 'securestring' }

                $credential['type'] | Should -Be @('object', 'null')
                $credential.Contains('$ref') | Should -BeFalse
                $secret['type'] | Should -Be @('object', 'null')
            }
        }
    }

    Context 'Read-only properties' {

        It 'Marks a NotConfigurable property as readOnly' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Status'; TypeName = 'string'; IsNotConfigurable = $true }

                $result['readOnly'] | Should -BeTrue
            }
        }

        It 'Does not add readOnly to a configurable property' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Value'; TypeName = 'string' }

                $result.Contains('readOnly') | Should -BeFalse
            }
        }
    }
}
