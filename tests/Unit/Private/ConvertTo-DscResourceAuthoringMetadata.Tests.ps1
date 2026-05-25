# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-DscResourceAuthoringMetadata' {

    It 'Normalizes command resource manifests with embedded schemas' {
        InModuleScope 'DscResource.Authoring' {
            $manifest = [ordered]@{
                type        = 'Test.Company/Tool'
                kind        = 'resource'
                version     = '1.0.0'
                description = 'A test resource.'
                get         = @{ executable = 'tool'; args = @('get') }
                set         = @{ executable = 'tool'; args = @('set') }
                schema      = @{
                    embedded = [ordered]@{
                        type       = 'object'
                        properties = [ordered]@{ name = @{ type = 'string' } }
                    }
                }
            }

            $result = ConvertTo-DscResourceAuthoringMetadata -Manifest $manifest -SourcePath 'resource.json'

            $result.Type | Should -BeExactly 'Test.Company/Tool'
            $result.Capabilities | Should -Contain 'get'
            $result.Capabilities | Should -Contain 'set'
            $result.Schema.properties.Keys | Should -Contain 'name'
            $result.SourcePath | Should -BeExactly 'resource.json'
        }
    }

    It 'Normalizes adapter cache entries into schema-backed metadata' {
        InModuleScope 'DscResource.Authoring' {
            $entry = [PSCustomObject]@{
                Type            = 'Cache.Module/Resource'
                DscResourceInfo = [PSCustomObject]@{
                    Name         = 'Resource'
                    FriendlyName = 'Cached Resource'
                    ModuleName   = 'Cache.Module'
                    Version      = '2.0.0'
                    Properties   = @(
                        [PSCustomObject]@{
                            Name         = 'Name'
                            PropertyType = 'System.String'
                            IsMandatory  = $true
                            Values       = @()
                        }
                        [PSCustomObject]@{
                            Name         = 'Ensure'
                            PropertyType = 'System.String'
                            IsMandatory  = $false
                            Values       = @('Present', 'Absent')
                        }
                    )
                    Capabilities = @('get', 'set', 'test')
                }
            }

            $result = ConvertTo-DscResourceAuthoringMetadata -AdapterCacheEntry $entry -SourcePath 'cache.json' -RequireAdapter 'Microsoft.Adapter/PowerShell'

            $result.Type | Should -BeExactly 'Cache.Module/Resource'
            $result.RequireAdapter | Should -BeExactly 'Microsoft.Adapter/PowerShell'
            @($result.Schema.required) | Should -Contain 'Name'
            @($result.Schema.properties['Ensure'].enum) | Should -Contain 'Present'
        }
    }
}