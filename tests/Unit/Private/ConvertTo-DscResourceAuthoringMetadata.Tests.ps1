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

    It 'Skips adapter cache entries without resource info' {
        InModuleScope 'DscResource.Authoring' {
            $entry = [PSCustomObject]@{
                Type            = 'Cache.Module/Missing'
                DscResourceInfo = $null
            }

            ConvertTo-DscResourceAuthoringMetadata -AdapterCacheEntry $entry |
                Should -BeNullOrEmpty
        }
    }

    It 'Maps adapter cache property types to JSON schema types' {
        InModuleScope 'DscResource.Authoring' {
            $entry = [PSCustomObject]@{
                Type            = 'Cache.Module/TypedResource'
                DscResourceInfo = [PSCustomObject]@{
                    Name         = 'TypedResource'
                    FriendlyName = $null
                    Version      = $null
                    Properties   = @(
                        [PSCustomObject]@{ Name = 'Enabled'; PropertyType = 'Boolean'; IsMandatory = $false; Values = @() }
                        [PSCustomObject]@{ Name = 'Count'; PropertyType = 'UInt32'; IsMandatory = $false; Values = @() }
                        [PSCustomObject]@{ Name = 'Ratio'; PropertyType = 'Decimal'; IsMandatory = $false; Values = @() }
                        [PSCustomObject]@{ Name = 'Options'; PropertyType = 'Hashtable'; IsMandatory = $false; Values = @() }
                        [PSCustomObject]@{ Name = 'Items'; PropertyType = 'Array'; IsMandatory = $false; Values = @() }
                        [PSCustomObject]@{ Name = 'Identifier'; PropertyType = 'Guid'; IsMandatory = $false; Values = @() }
                    )
                    Capabilities = @('get')
                }
            }

            $result = ConvertTo-DscResourceAuthoringMetadata -AdapterCacheEntry $entry

            $result.Schema.properties['Enabled'].type | Should -BeExactly 'boolean'
            $result.Schema.properties['Count'].type | Should -BeExactly 'integer'
            $result.Schema.properties['Ratio'].type | Should -BeExactly 'number'
            $result.Schema.properties['Options'].type | Should -BeExactly 'object'
            $result.Schema.properties['Items'].type | Should -BeExactly 'array'
            $result.Schema.properties['Identifier'].type | Should -BeExactly 'string'
        }
    }
}