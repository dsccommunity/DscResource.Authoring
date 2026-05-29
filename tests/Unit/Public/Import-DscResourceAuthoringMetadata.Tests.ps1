# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeDiscovery {
    if (-not (Get-Command -Name dsc -ErrorAction SilentlyContinue) -and $env:TF_BUILD -and $PSVersionTable.PSVersion -ge [System.Version]'7.2')
    {
        if (-not (Get-Module -Name PSDSC -ListAvailable))
        {
            if (Get-Command -Name Install-PSResource -ErrorAction SilentlyContinue)
            {
                Install-PSResource -Name PSDSC -Scope CurrentUser -TrustRepository -ErrorAction Stop
            }
            else
            {
                Install-Module -Name PSDSC -Scope CurrentUser -Force -ErrorAction Stop
            }
        }

        Import-Module -Name PSDSC -Force -ErrorAction Stop
        Install-DscExe -ErrorAction Stop
    }
}

Describe 'Import-DscResourceAuthoringMetadata' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..') -ChildPath 'Fixtures'
        $commandResourcePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'CommandResource') -ChildPath 'simple-tool.dsc.resource.json'
        $adapterCachePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'AdapterCache') -ChildPath 'PSAdapterCache.json'
        $adaptedResourcePath = Join-Path -Path $fixturesPath -ChildPath 'SimpleResource.dsc.adaptedResource.json'
        $manifestListPath = Join-Path -Path $fixturesPath -ChildPath 'TestModule.dsc.manifests.json'

        $fakeDscPath = Join-Path -Path $TestDrive -ChildPath 'fake-dsc.ps1'
        @'
$commandArguments = $args

if ($commandArguments[0] -eq 'resource' -and $commandArguments[1] -eq 'list')
{
    @{
        type = 'Dsc.Executable/Tool'
        kind = 'resource'
        version = '1.0.0'
        capabilities = @('get')
        description = 'Resource from dsc.exe.'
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

Write-Error "Unexpected fake dsc arguments: $($commandArguments -join ' ')"
exit 1
'@ | Set-Content -Path $fakeDscPath
    }

    Context 'When importing a command resource manifest' {
        BeforeAll {
            $metadata = Import-DscResourceAuthoringMetadata -Path $commandResourcePath
        }

        It 'Returns normalized resource metadata' {
            $metadata.Type | Should -BeExactly 'Test.Company/Tool'
            $metadata.Kind | Should -BeExactly 'resource'
            $metadata.Version | Should -BeExactly '1.0.0'
        }

        It 'Reads the embedded schema without invoking dsc.exe' {
            $metadata.Schema.properties.Keys | Should -Contain 'name'
            $metadata.Schema.properties.Keys | Should -Contain 'enabled'
        }

        It 'Infers capabilities from manifest operations' {
            $metadata.Capabilities | Should -Contain 'get'
            $metadata.Capabilities | Should -Contain 'set'
            $metadata.Capabilities | Should -Contain 'test'
        }
    }

    Context 'When importing manifests with null JSON values' {
        It 'Does not fail while normalizing the manifest' {
            $manifestPath = Join-Path -Path $TestDrive -ChildPath 'null-value-tool.dsc.resource.json'
            @'
{
  "type": "Test.Company/NullValueTool",
  "set": {
    "executable": "tool",
    "implementsPretest": null
  },
  "schema": {
    "embedded": {
      "type": "object",
      "properties": {
        "name": {
          "type": "string",
          "default": null
        }
      }
    }
  }
}
'@ | Set-Content -Path $manifestPath

            { Import-DscResourceAuthoringMetadata -Path $manifestPath } |
                Should -Not -Throw
        }
    }

    Context 'When resolving a schema command' {
        BeforeAll {
            $powerShellExecutable = (Get-Process -Id $PID).Path
            $schemaCommand = @'
$schema = [ordered]@{
    type = 'object'
    properties = [ordered]@{
        keyPath = [ordered]@{ type = 'string' }
        valueName = [ordered]@{ type = 'string' }
    }
}
$schema | ConvertTo-Json -Depth 10 -Compress
'@
            $manifestPath = Join-Path -Path $TestDrive -ChildPath 'schema-command-tool.dsc.resource.json'
            [ordered]@{
                type   = 'Test.Company/SchemaCommandTool'
                schema = [ordered]@{
                    command = [ordered]@{
                        executable = $powerShellExecutable
                        args       = @('-NoLogo', '-NoProfile', '-NonInteractive', '-Command', $schemaCommand)
                    }
                }
            } | ConvertTo-Json -Depth 20 | Set-Content -Path $manifestPath
        }

        It 'Does not run schema commands by default' {
            $metadata = Import-DscResourceAuthoringMetadata -Path $manifestPath

            $metadata.Schema | Should -BeNullOrEmpty
        }

        It 'Uses schema command output when requested' {
            $metadata = Import-DscResourceAuthoringMetadata -Path $manifestPath -ResolveSchemaCommand

            $metadata.Schema.properties.Keys | Should -Contain 'keyPath'
            $metadata.Schema.properties.Keys | Should -Contain 'valueName'
        }
    }

    Context 'When importing a PowerShell adapter cache' {
        BeforeAll {
            $metadata = Import-DscResourceAuthoringMetadata -AdapterCachePath $adapterCachePath
        }

        It 'Returns metadata for cached adapted resources' {
            $metadata.Type | Should -BeExactly 'Cache.Module/Resource'
            $metadata.RequireAdapter | Should -BeExactly 'Microsoft.Adapter/PowerShell'
        }

        It 'Builds a schema from cached DSC resource properties' {
            @($metadata.Schema.required) | Should -Contain 'Name'
            @($metadata.Schema.properties['Ensure'].enum) | Should -Contain 'Present'
        }
    }

    Context 'When importing an adapted resource manifest' {
        BeforeAll {
            $metadata = Import-DscResourceAuthoringMetadata -Path $adaptedResourcePath
        }

        It 'Returns metadata for adapted resources' {
            $metadata.Type | Should -BeExactly 'SimpleResource/SimpleResource'
            $metadata.RequireAdapter | Should -BeExactly 'Microsoft.Adapter/PowerShell'
            $metadata.Capabilities | Should -Contain 'test'
        }

        It 'Reads the embedded adapted resource schema' {
            $metadata.Schema.properties.Keys | Should -Contain 'Name'
            $metadata.Schema.properties.Keys | Should -Contain 'Value'
        }
    }

    Context 'When importing a manifest list with adapted resources' {
        BeforeAll {
            $metadata = @(Import-DscResourceAuthoringMetadata -Path $manifestListPath)
        }

        It 'Includes adapted resources from the manifest list' {
            $metadata.Type | Should -Contain 'TestModule/ResourceOne'
            $metadata.Type | Should -Contain 'TestModule/ResourceTwo'
        }

        It 'Includes command resources from the manifest list' {
            $metadata.Type | Should -Contain 'Test/CommandResource'
        }
    }

    Context 'When importing from dsc.exe discovery' {
        BeforeAll {
            $metadata = @(Import-DscResourceAuthoringMetadata -UseDscExecutable -DscExecutablePath $fakeDscPath)
        }

        It 'Returns metadata discovered from dsc.exe' {
            $metadata.Type | Should -Contain 'Dsc.Executable/Tool'
            ($metadata | Where-Object Type -EQ 'Dsc.Executable/Tool').Schema.properties.Keys | Should -Contain 'name'
        }

        It 'Includes adapted resources discovered by dsc.exe' {
            $adapted = $metadata | Where-Object Type -EQ 'Adapted/Tool'

            $adapted.RequireAdapter | Should -BeExactly 'Test/Adapter'
            $adapted.Schema.properties.Keys | Should -Contain 'value'
        }
    }

    Context 'When importing from an installed dsc.exe' -Skip:(-not (Get-Command -Name dsc -ErrorAction SilentlyContinue) -or $PSVersionTable.PSVersion -lt [System.Version]'7.2') {
        It 'Discovers a built-in resource' {
            $metadata = Import-DscResourceAuthoringMetadata -UseDscExecutable -ResourceType 'Microsoft/OSInfo'

            $metadata.Type | Should -BeExactly 'Microsoft/OSInfo'
            $metadata.Schema.properties.Keys | Should -Contain 'family'
        }
    }
}