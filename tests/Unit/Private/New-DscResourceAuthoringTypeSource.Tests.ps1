# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'New-DscResourceAuthoringTypeSource' {

    It 'Builds C# source with schema property names as public object properties' {
        InModuleScope 'DscResource.Authoring' {
            $schema = [ordered]@{
                type       = 'object'
                properties = [ordered]@{
                    Name           = @{ type = 'string' }
                    '1Value'       = @{ type = 'string' }
                    'display-name' = @{ type = 'string' }
                }
            }

            $result = New-DscResourceAuthoringTypeSource -TypeName 'DSC.Test.Company.Tool' -Schema $schema

            $result | Should -Match 'namespace DSC.Test.Company'
            $result | Should -Match 'public sealed class Tool'
            $result | Should -Match 'public object Name \{ get; set; \}'
            $result | Should -Match 'public object _1Value \{ get; set; \}'
            $result | Should -Match 'public object display_name \{ get; set; \}'
        }
    }

    It 'Adds a Value property when no schema properties are available' {
        InModuleScope 'DscResource.Authoring' {
            $schema = [ordered]@{ type = 'object'; properties = [ordered]@{} }
            $result = New-DscResourceAuthoringTypeSource -TypeName 'DSC.Test.Empty' -Schema $schema

            $result | Should -Match 'public object Value \{ get; set; \}'
        }
    }
}