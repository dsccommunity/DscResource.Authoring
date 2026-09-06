BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-JsonSchemaType' {

    Context 'String types' {

        It 'Maps string to { type = string }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'string'
                $result['type'] | Should -BeExactly 'string'
            }
        }

        It 'Maps datetime to { type = string; format = date-time }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'datetime'
                $result['type'] | Should -BeExactly 'string'
                $result['format'] | Should -BeExactly 'date-time'
            }
        }
    }

    Context 'Integer types' {

        It 'Maps int to { type = integer }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'int'
                $result['type'] | Should -BeExactly 'integer'
            }
        }

        It 'Maps int32 to { type = integer }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'int32'
                $result['type'] | Should -BeExactly 'integer'
            }
        }

        It 'Maps int64 to { type = integer }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'int64'
                $result['type'] | Should -BeExactly 'integer'
            }
        }

        It 'Maps long to { type = integer }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'long'
                $result['type'] | Should -BeExactly 'integer'
            }
        }
    }

    Context 'Number types' {

        It 'Maps double to { type = number }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'double'
                $result['type'] | Should -BeExactly 'number'
            }
        }

        It 'Maps float to { type = number }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'float'
                $result['type'] | Should -BeExactly 'number'
            }
        }
    }

    Context 'Boolean types' {

        It 'Maps bool to { type = boolean }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'bool'
                $result['type'] | Should -BeExactly 'boolean'
            }
        }

        It 'Maps boolean to { type = boolean }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'boolean'
                $result['type'] | Should -BeExactly 'boolean'
            }
        }

        It 'Maps switch to { type = boolean }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'switch'
                $result['type'] | Should -BeExactly 'boolean'
            }
        }
    }

    Context 'Object types' {

        It 'Maps hashtable to { type = object }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'hashtable'
                $result['type'] | Should -BeExactly 'object'
            }
        }
    }

    Context 'Array types' {

        It 'Maps string[] to { type = array; items = { type = string } }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'string[]'
                $result['type'] | Should -BeExactly 'array'
                $result['items']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Maps int[] to { type = array; items = { type = integer } }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'int[]'
                $result['type'] | Should -BeExactly 'array'
                $result['items']['type'] | Should -BeExactly 'integer'
            }
        }
    }

    Context 'Unknown types' {

        It 'Falls back to { type = string } for unknown type names' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'SomeCustomClass'
                $result['type'] | Should -BeExactly 'string'
            }
        }
    }

    Context 'Fully qualified type names' {

        It 'Maps <TypeName> to <Expected>' -ForEach @(
            @{ TypeName = 'System.String'; Expected = 'string' }
            @{ TypeName = 'System.Boolean'; Expected = 'boolean' }
            @{ TypeName = 'System.Int16'; Expected = 'integer' }
            @{ TypeName = 'System.Int32'; Expected = 'integer' }
            @{ TypeName = 'System.Int64'; Expected = 'integer' }
            @{ TypeName = 'System.UInt16'; Expected = 'integer' }
            @{ TypeName = 'System.UInt32'; Expected = 'integer' }
            @{ TypeName = 'System.UInt64'; Expected = 'integer' }
            @{ TypeName = 'System.Byte'; Expected = 'integer' }
            @{ TypeName = 'System.Single'; Expected = 'number' }
            @{ TypeName = 'System.Double'; Expected = 'number' }
            @{ TypeName = 'System.Decimal'; Expected = 'number' }
            @{ TypeName = 'System.Collections.Hashtable'; Expected = 'object' }
            @{ TypeName = 'System.Collections.Specialized.OrderedDictionary'; Expected = 'object' }
            @{ TypeName = 'System.Security.SecureString'; Expected = 'string' }
            @{ TypeName = 'System.Guid'; Expected = 'string' }
            @{ TypeName = 'System.TimeSpan'; Expected = 'string' }
            @{ TypeName = 'System.Char'; Expected = 'string' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName; Expected = $Expected } {
                $result = ConvertTo-JsonSchemaType -TypeName $TypeName
                $result['type'] | Should -BeExactly $Expected
            }
        }

        It 'Maps System.DateTime to { type = string; format = date-time }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'System.DateTime'
                $result['type'] | Should -BeExactly 'string'
                $result['format'] | Should -BeExactly 'date-time'
            }
        }

        It 'Maps System.Management.Automation.PSCredential to a reference to the PSCredential definition' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'System.Management.Automation.PSCredential'
                $result['$ref'] | Should -BeExactly '#/$defs/PSCredential'
                $result.Contains('type') | Should -BeFalse
            }
        }

        It 'Maps PSCredential to the same reference' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'PSCredential'
                $result['$ref'] | Should -BeExactly '#/$defs/PSCredential'
            }
        }
    }

    Context 'Nullable type names' {

        It 'Maps System.Nullable[System.Boolean] to { type = boolean }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'System.Nullable[System.Boolean]'
                $result['type'] | Should -BeExactly 'boolean'
            }
        }

        It 'Maps Nullable[int] to { type = integer }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'Nullable[int]'
                $result['type'] | Should -BeExactly 'integer'
            }
        }
    }

    Context 'Qualified arrays and generic collections' {

        It 'Maps System.String[] to { type = array; items = { type = string } }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'System.String[]'
                $result['type'] | Should -BeExactly 'array'
                $result['items']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Maps System.Collections.Generic.List[string] to an array of strings' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'System.Collections.Generic.List[string]'
                $result['type'] | Should -BeExactly 'array'
                $result['items']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Maps System.Collections.Generic.Dictionary[string, int] to { type = object }' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'System.Collections.Generic.Dictionary[string, int]'
                $result['type'] | Should -BeExactly 'object'
            }
        }

        It 'Maps PSCredential[] to an array of credential references' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-JsonSchemaType -TypeName 'PSCredential[]'
                $result['type'] | Should -BeExactly 'array'
                $result['items']['$ref'] | Should -BeExactly '#/$defs/PSCredential'
            }
        }
    }

    Context 'Untyped values' {

        It 'Maps <TypeName> to a schema without a type keyword' -ForEach @(
            @{ TypeName = 'object' }
            @{ TypeName = 'System.Object' }
            @{ TypeName = 'PSObject' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                $result = ConvertTo-JsonSchemaType -TypeName $TypeName
                $result.Contains('type') | Should -BeFalse
            }
        }
    }
}
