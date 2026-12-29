BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-Hashtable' {

    Context 'PSCustomObject input' {

        It 'Converts a flat PSCustomObject to an ordered hashtable' {
            InModuleScope 'DscResource.Authoring' {
                $obj = [PSCustomObject]@{ Name = 'Alice'; Age = 30 }
                $result = ConvertTo-Hashtable -InputObject $obj
                $result | Should -BeOfType [System.Collections.Specialized.OrderedDictionary]
                $result['Name'] | Should -BeExactly 'Alice'
                $result['Age'] | Should -Be 30
            }
        }

        It 'Recursively converts nested PSCustomObjects' {
            InModuleScope 'DscResource.Authoring' {
                $inner = [PSCustomObject]@{ City = 'London' }
                $obj = [PSCustomObject]@{ Name = 'Bob'; Address = $inner }
                $result = ConvertTo-Hashtable -InputObject $obj
                $result['Address'] | Should -BeOfType [System.Collections.Specialized.OrderedDictionary]
                $result['Address']['City'] | Should -BeExactly 'London'
            }
        }
    }

    Context 'Array/IList input' {

        It 'Converts an array of PSCustomObjects to an array of hashtables' {
            InModuleScope 'DscResource.Authoring' {
                $list = @(
                    [PSCustomObject]@{ Id = 1 }
                    [PSCustomObject]@{ Id = 2 }
                )
                $result = ConvertTo-Hashtable -InputObject $list
                $result | Should -HaveCount 2
                $result[0]['Id'] | Should -Be 1
                $result[1]['Id'] | Should -Be 2
            }
        }

        It 'Keeps an array with one item as an array' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-Hashtable -InputObject @('name')
                Should -ActualValue $result -BeOfType [System.Object[]]
                $result | Should -HaveCount 1
                $result[0] | Should -BeExactly 'name'
            }
        }

        It 'Keeps an empty array as an array' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-Hashtable -InputObject @()
                Should -ActualValue $result -BeOfType [System.Object[]]
                $result | Should -HaveCount 0
            }
        }

        It 'Converts an array with one PSCustomObject to an array with one hashtable' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-Hashtable -InputObject @([PSCustomObject]@{ Id = 1 })
                Should -ActualValue $result -BeOfType [System.Object[]]
                $result | Should -HaveCount 1
                $result[0] | Should -BeOfType [System.Collections.Specialized.OrderedDictionary]
                $result[0]['Id'] | Should -Be 1
            }
        }

        It 'Keeps the array <Json> in a property' -ForEach @(
            @{ Json = '["name"]' }
            @{ Json = '[]' }
            @{ Json = '[["a"]]' }
            @{ Json = '[[]]' }
            @{ Json = '[["a","b"],["c"],[]]' }
            @{ Json = '[{"required":["name"]}]' }
            @{ Json = '["a",null]' }
            @{ Json = '[null]' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Json = $Json } {
                param ($Json)

                $document = '{{"value":{0}}}' -f $Json
                $result = ConvertTo-Hashtable -InputObject (ConvertFrom-Json -InputObject $document)
                ConvertTo-Json -InputObject $result -Depth 10 -Compress | Should -BeExactly $document
            }
        }
    }

    Context 'Scalar input' {

        It 'Returns a string unchanged' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-Hashtable -InputObject 'hello'
                $result | Should -BeExactly 'hello'
            }
        }

        It 'Returns an integer unchanged' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-Hashtable -InputObject 42
                $result | Should -Be 42
            }
        }
    }

    Context 'Null input' {

        It 'Returns null unchanged' {
            InModuleScope 'DscResource.Authoring' {
                ConvertTo-Hashtable -InputObject $null | Should -BeNullOrEmpty
            }
        }

        It 'Keeps a property with a null value' {
            InModuleScope 'DscResource.Authoring' {
                $result = ConvertTo-Hashtable -InputObject ([PSCustomObject]@{ default = $null })
                $result.Contains('default') | Should -BeTrue
                $result['default'] | Should -BeNullOrEmpty
            }
        }
    }

    Context 'ConvertFrom-Json round-trip' {

        It 'Converts ConvertFrom-Json output to nested hashtables' {
            InModuleScope 'DscResource.Authoring' {
                $json = '{"type":"MyModule/MyRes","capabilities":["get","set"],"nested":{"key":"value"}}'
                $parsed = ConvertFrom-Json -InputObject $json
                $result = ConvertTo-Hashtable -InputObject $parsed
                $result['type'] | Should -BeExactly 'MyModule/MyRes'
                $result['capabilities'] | Should -HaveCount 2
                $result['nested']['key'] | Should -BeExactly 'value'
            }
        }
    }
}
