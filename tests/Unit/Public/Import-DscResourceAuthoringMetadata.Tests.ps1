# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Import-DscResourceAuthoringMetadata' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..') -ChildPath 'Fixtures'
        $commandResourcePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'CommandResource') -ChildPath 'simple-tool.dsc.resource.json'
        $adapterCachePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'AdapterCache') -ChildPath 'PSAdapterCache.json'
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
}