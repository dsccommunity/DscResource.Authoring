# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-DscAuthoringHashtable' {

    Context 'Microsoft DSC authoring objects' {

        It 'Converts DSC expressions to their expression text' {
            InModuleScope 'DscResource.Authoring' {
                $expression = [Microsoft.DSC.Expression]::new('[parameters(''name'')]')
                $result = ConvertTo-DscAuthoringHashtable -InputObject $expression

                $result | Should -BeExactly '[parameters(''name'')]'
            }
        }

        It 'Uses ToHashtable when an object exposes it' {
            InModuleScope 'DscResource.Authoring' {
                $resource = [Microsoft.DSC.Resource]::new()
                $resource.Name = 'Example'
                $resource.Type = 'Test/Resource'
                $resource.Properties = @{ name = 'example' }

                $result = ConvertTo-DscAuthoringHashtable -InputObject $resource

                $result['name'] | Should -BeExactly 'Example'
                $result['type'] | Should -BeExactly 'Test/Resource'
                $result['properties']['name'] | Should -BeExactly 'example'
            }
        }
    }

    Context 'Nested object graphs' {

        It 'Recursively converts PSCustomObjects and arrays' {
            InModuleScope 'DscResource.Authoring' {
                $inputObject = [PSCustomObject]@{
                    Name  = 'Example'
                    Items = @(
                        [PSCustomObject]@{ Value = 'one' }
                        [PSCustomObject]@{ Value = 'two' }
                    )
                }

                $result = ConvertTo-DscAuthoringHashtable -InputObject $inputObject

                $result['Name'] | Should -BeExactly 'Example'
                $result['Items'][0]['Value'] | Should -BeExactly 'one'
                $result['Items'][1]['Value'] | Should -BeExactly 'two'
            }
        }
    }
}