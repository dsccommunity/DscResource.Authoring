# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Invoke-DscResourceDiscovery' {
    BeforeAll {
        $fakeDscPath = Join-Path -Path $TestDrive -ChildPath 'fake-dsc.ps1'
        @'
$commandArguments = $args

if ($commandArguments[0] -eq 'resource' -and $commandArguments[1] -eq 'list')
{
    if ($commandArguments -contains '--adapter')
    {
        @{
            type = 'Adapted/Tool'
            kind = 'resource'
            version = '2.0.0'
            capabilities = @('get', 'set')
            description = 'Adapted resource from dsc.exe.'
            requireAdapter = 'Test/Adapter'
            path = 'C:\dsc\adapted.dsc.adaptedResource.json'
            schema = @{
                embedded = @{
                    type = 'object'
                    properties = @{
                        value = @{ type = 'string' }
                    }
                }
            }
        } | ConvertTo-Json -Depth 20 -Compress
        exit 0
    }

    if ($commandArguments[2] -eq 'Array/Output')
    {
        @(
            @{
                type = 'Array/One'
                kind = 'resource'
                capabilities = @('get')
                schema = @{
                    embedded = @{
                        type = 'object'
                        properties = @{
                            first = @{ type = 'string' }
                        }
                    }
                }
            }
            @{
                type = 'Array/Two'
                kind = 'resource'
                capabilities = @('get')
                schema = @{
                    embedded = @{
                        type = 'object'
                        properties = @{
                            second = @{ type = 'string' }
                        }
                    }
                }
            }
        ) | ConvertTo-Json -Depth 20 -Compress
        exit 0
    }

    if ($commandArguments[2] -eq 'NoSchema/Tool')
    {
        @{
            type = 'NoSchema/Tool'
            kind = 'resource'
            version = '1.0.0'
            capabilities = @('get')
            description = 'Resource without schema in list output.'
            path = 'C:\dsc\noschema.dsc.resource.json'
        } | ConvertTo-Json -Depth 20 -Compress
        exit 0
    }

    @{
        type = 'Dsc.Executable/Tool'
        kind = 'resource'
        version = '1.0.0'
        capabilities = @('get')
        description = 'Resource from dsc.exe.'
        requireAdapter = $null
        path = 'C:\dsc\tool.dsc.resource.json'
        manifest = @{
            schema = @{
                embedded = @{
                    type = 'object'
                    properties = @{
                        name = @{ type = 'string' }
                    }
                }
            }
        }
    } | ConvertTo-Json -Depth 20 -Compress
    exit 0
}

if ($commandArguments[0] -eq 'resource' -and $commandArguments[1] -eq 'schema')
{
    Write-Error 'The discovery helper should not call dsc resource schema.'
    exit 9
}

Write-Error "Unexpected fake dsc arguments: $($commandArguments -join ' ')"
exit 1
'@ | Set-Content -Path $fakeDscPath
    }

    It 'Converts dsc resource list output into authoring metadata' {
        InModuleScope 'DscResource.Authoring' -Parameters @{ FakeDscPath = $fakeDscPath } {
            param($FakeDscPath)

            $metadata = Invoke-DscResourceDiscovery -DscExecutablePath $FakeDscPath

            $metadata.Type | Should -BeExactly 'Dsc.Executable/Tool'
            $metadata.Kind | Should -BeExactly 'resource'
            $metadata.Capabilities | Should -Contain 'get'
            $metadata.Schema.properties.Keys | Should -Contain 'name'
            $metadata.SourcePath | Should -BeExactly 'C:\dsc\tool.dsc.resource.json'
        }
    }

    It 'Discovers adapted resources through dsc resource list adapter filtering' {
        InModuleScope 'DscResource.Authoring' -Parameters @{ FakeDscPath = $fakeDscPath } {
            param($FakeDscPath)

            $metadata = Invoke-DscResourceDiscovery -DscExecutablePath $FakeDscPath -Adapter 'Test/Adapter'

            $metadata.Type | Should -BeExactly 'Adapted/Tool'
            $metadata.RequireAdapter | Should -BeExactly 'Test/Adapter'
            $metadata.Schema.properties.Keys | Should -Contain 'value'
        }
    }

    It 'Flattens top-level JSON arrays returned by dsc resource list' {
        InModuleScope 'DscResource.Authoring' -Parameters @{ FakeDscPath = $fakeDscPath } {
            param($FakeDscPath)

            $metadata = @(Invoke-DscResourceDiscovery -DscExecutablePath $FakeDscPath -ResourceType 'Array/Output')

            $metadata | Should -HaveCount 2
            $metadata.Type | Should -Contain 'Array/One'
            $metadata.Type | Should -Contain 'Array/Two'
        }
    }

    It 'Does not call dsc resource schema when list output does not include a schema' {
        InModuleScope 'DscResource.Authoring' -Parameters @{ FakeDscPath = $fakeDscPath } {
            param($FakeDscPath)

            $metadata = Invoke-DscResourceDiscovery -DscExecutablePath $FakeDscPath -ResourceType 'NoSchema/Tool'

            $metadata.Type | Should -BeExactly 'NoSchema/Tool'
            $metadata.Schema | Should -BeNullOrEmpty
        }
    }
}
