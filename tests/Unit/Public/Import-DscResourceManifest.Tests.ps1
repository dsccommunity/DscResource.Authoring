# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Import-DscResourceManifest' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
    }

    Context 'Importing a manifest list with all sections' {

        BeforeAll {
            $jsonPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $result = Import-DscResourceManifest -Path $jsonPath
        }

        It 'Returns a DscResourceManifestList object' {
            $result.GetType().Name | Should -BeExactly 'DscResourceManifestList'
        }

        It 'Imports two adapted resources' {
            $result.AdaptedResources | Should -HaveCount 2
        }

        It 'Imports the first adapted resource type' {
            $result.AdaptedResources[0]['type'] | Should -BeExactly 'TestModule/ResourceOne'
        }

        It 'Imports the second adapted resource type' {
            $result.AdaptedResources[1]['type'] | Should -BeExactly 'TestModule/ResourceTwo'
        }

        It 'Imports adapted resource capabilities' {
            $result.AdaptedResources[0]['capabilities'] | Should -Contain 'get'
            $result.AdaptedResources[0]['capabilities'] | Should -Contain 'set'
        }

        It 'Imports adapted resource version' {
            $result.AdaptedResources[0]['version'] | Should -BeExactly '1.0.0'
        }

        It 'Imports adapted resource requireAdapter' {
            $result.AdaptedResources[0]['requireAdapter'] | Should -BeExactly 'Microsoft.Adapter/PowerShell'
        }

        It 'Imports an adapted resource schema wrapped in embedded as the schema itself' {
            $result.AdaptedResources[0]['schema'] | Should -Not -BeNullOrEmpty
            $result.AdaptedResources[0]['schema'].Contains('embedded') | Should -BeFalse
            $result.AdaptedResources[0]['schema']['properties'] | Should -Not -BeNullOrEmpty
        }

        It 'Imports one command-based resource' {
            $result.Resources | Should -HaveCount 1
        }

        It 'Imports the resource type' {
            $result.Resources[0]['type'] | Should -BeExactly 'Test/CommandResource'
        }

        It 'Imports the resource version' {
            $result.Resources[0]['version'] | Should -BeExactly '0.1.0'
        }

        It 'Imports the resource get command' {
            $result.Resources[0]['get'] | Should -Not -BeNullOrEmpty
            $result.Resources[0]['get']['executable'] | Should -BeExactly 'testcmd'
        }

        It 'Imports one extension' {
            $result.Extensions | Should -HaveCount 1
        }

        It 'Imports the extension type' {
            $result.Extensions[0]['type'] | Should -BeExactly 'Test/Extension'
        }

        It 'Imports the extension discover command' {
            $result.Extensions[0]['discover'] | Should -Not -BeNullOrEmpty
            $result.Extensions[0]['discover']['executable'] | Should -BeExactly 'testcmd'
        }
    }

    Context 'Importing a manifest list with only adapted resources' {

        BeforeAll {
            $json = @{
                adaptedResources = @(
                    @{
                        '$schema'      = 'https://aka.ms/dsc/schemas/v3/bundled/adaptedresource/manifest.json'
                        type           = 'OnlyAdapted/Resource'
                        version        = '2.0.0'
                        requireAdapter = 'Microsoft.Adapter/PowerShell'
                        schema         = @{
                            embedded = @{
                                type       = 'object'
                                properties = @{}
                            }
                        }
                    }
                )
            } | ConvertTo-Json -Depth 10

            $tempFile = Join-Path $TestDrive 'adapted-only.dsc.manifests.json'
            $json | Set-Content -LiteralPath $tempFile -Encoding utf8
            $result = Import-DscResourceManifest -Path $tempFile
        }

        It 'Imports the adapted resource' {
            $result.AdaptedResources | Should -HaveCount 1
            $result.AdaptedResources[0]['type'] | Should -BeExactly 'OnlyAdapted/Resource'
        }

        It 'Has empty resources list' {
            $result.Resources | Should -HaveCount 0
        }

        It 'Has empty extensions list' {
            $result.Extensions | Should -HaveCount 0
        }
    }

    Context 'Importing a manifest list with only resources' {

        BeforeAll {
            $json = @{
                resources = @(
                    @{
                        '$schema' = 'https://aka.ms/dsc/schemas/v3/bundled/resource/manifest.json'
                        type      = 'OnlyCommand/Resource'
                        version   = '0.5.0'
                        get       = @{
                            executable = 'mycmd'
                            args       = @('get')
                        }
                    }
                )
            } | ConvertTo-Json -Depth 10

            $tempFile = Join-Path $TestDrive 'resources-only.dsc.manifests.json'
            $json | Set-Content -LiteralPath $tempFile -Encoding utf8
            $result = Import-DscResourceManifest -Path $tempFile
        }

        It 'Has empty adapted resources list' {
            $result.AdaptedResources | Should -HaveCount 0
        }

        It 'Imports the resource' {
            $result.Resources | Should -HaveCount 1
            $result.Resources[0]['type'] | Should -BeExactly 'OnlyCommand/Resource'
        }

        It 'Has empty extensions list' {
            $result.Extensions | Should -HaveCount 0
        }
    }

    Context 'Pipeline input' {

        It 'Accepts paths from the pipeline' {
            $jsonPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $result = $jsonPath | Import-DscResourceManifest
            $result.AdaptedResources | Should -HaveCount 2
        }

        It 'Accepts FileInfo objects from the pipeline' {
            $jsonPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $result = Get-Item $jsonPath | Import-DscResourceManifest
            $result.AdaptedResources | Should -HaveCount 2
        }
    }

    Context 'Round-trip fidelity' {

        It 'Re-exports JSON that preserves adapted resource types' {
            $jsonPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $imported = Import-DscResourceManifest -Path $jsonPath
            $reExported = $imported.ToJson() | ConvertFrom-Json

            $reExported.adaptedResources | Should -HaveCount 2
            $reExported.adaptedResources[0].type | Should -BeExactly 'TestModule/ResourceOne'
            $reExported.adaptedResources[1].type | Should -BeExactly 'TestModule/ResourceTwo'
        }

        It 'Re-exports JSON that preserves resource types' {
            $jsonPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $imported = Import-DscResourceManifest -Path $jsonPath
            $reExported = $imported.ToJson() | ConvertFrom-Json

            $reExported.resources | Should -HaveCount 1
            $reExported.resources[0].type | Should -BeExactly 'Test/CommandResource'
        }

        It 'Re-exports JSON that preserves extension types' {
            $jsonPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $imported = Import-DscResourceManifest -Path $jsonPath
            $reExported = $imported.ToJson() | ConvertFrom-Json

            $reExported.extensions | Should -HaveCount 1
            $reExported.extensions[0].type | Should -BeExactly 'Test/Extension'
        }
    }

    Context 'Round-trip fidelity of arrays and null values' {

        BeforeDiscovery {
            $cases = @(
                @{ Name = 'an array with one item'; Keyword = 'x-dsc-getRequired'; Json = '["name"]' }
                @{ Name = 'an array with one item in an object'; Keyword = 'x-dsc-outputSchema'; Json = '{"required":["name"]}' }
                @{ Name = 'an empty array'; Keyword = 'required'; Json = '[]' }
                @{ Name = 'an array with one object'; Keyword = 'allOf'; Json = '[{"required":["name"]}]' }
                @{ Name = 'nested arrays'; Keyword = 'examples'; Json = '[["a","b"],["c"],[],[["d"]]]' }
                @{ Name = 'null in an array'; Keyword = 'enum'; Json = '["a",null]' }
                @{ Name = 'a null value'; Keyword = 'properties'; Json = '{"name":{"default":null}}' }
            )
        }

        BeforeAll {
            $json = @'
{
    "adaptedResources": [
        {
            "$schema": "https://aka.ms/dsc/schemas/v3/bundled/resource/adapted/manifest.json",
            "type": "TestModule/ArrayResource",
            "kind": "resource",
            "version": "1.0.0",
            "capabilities": ["get"],
            "requireAdapter": "Microsoft.Adapter/PowerShell",
            "schema": {
                "type": "object",
                "x-dsc-getRequired": ["name"],
                "x-dsc-outputSchema": {"required": ["name"]},
                "required": [],
                "allOf": [{"required": ["name"]}],
                "examples": [["a", "b"], ["c"], [], [["d"]]],
                "enum": ["a", null],
                "properties": {"name": {"default": null}}
            }
        }
    ],
    "resources": [
        {
            "type": "Test/CommandResource",
            "version": "0.1.0",
            "get": {"executable": "testcmd", "args": ["get"]},
            "set": {"executable": "testcmd", "args": []}
        }
    ],
    "extensions": [
        {
            "type": "Test/Extension",
            "version": "0.1.0",
            "discover": {"executable": "testcmd", "args": [["discover"], []]}
        }
    ]
}
'@

            $tempFile = Join-Path $TestDrive 'arrays.dsc.manifests.json'
            $json | Set-Content -LiteralPath $tempFile -Encoding utf8
            $reExported = (Import-DscResourceManifest -Path $tempFile).ToJson() | ConvertFrom-Json
        }

        It 'Preserves <Name> in the schema of an adapted resource' -ForEach $cases {
            ConvertTo-Json -InputObject $reExported.adaptedResources[0].schema.$Keyword -Depth 10 -Compress |
                Should -BeExactly $Json
        }

        It 'Preserves an array with one capability in an adapted resource' {
            ConvertTo-Json -InputObject $reExported.adaptedResources[0].capabilities -Compress |
                Should -BeExactly '["get"]'
        }

        It 'Preserves an array with one item and an empty array in a resource' {
            ConvertTo-Json -InputObject $reExported.resources[0].get.args -Compress | Should -BeExactly '["get"]'
            ConvertTo-Json -InputObject $reExported.resources[0].set.args -Compress | Should -BeExactly '[]'
        }

        It 'Preserves nested arrays in an extension' {
            ConvertTo-Json -InputObject $reExported.extensions[0].discover.args -Compress |
                Should -BeExactly '[["discover"],[]]'
        }
    }

    Context 'Error handling' {

        It 'Throws when the path does not exist' {
            { Import-DscResourceManifest -Path 'nonexistent.json' } | Should -Throw '*does not exist*'
        }
    }

    Context 'Integration with Import-DscAdaptedResourceManifest' {

        It 'Imported adapted manifests can be added to an imported manifest list' {
            $manifestPath = Join-Path $fixturesPath 'TestModule.dsc.manifests.json'
            $adaptedPath = Join-Path $fixturesPath 'SimpleResource.dsc.adaptedResource.json'

            $list = Import-DscResourceManifest -Path $manifestPath
            $adapted = Import-DscAdaptedResourceManifest -Path $adaptedPath
            $list.AddAdaptedResource($adapted)

            $list.AdaptedResources | Should -HaveCount 3
            $list.AdaptedResources[2]['type'] | Should -BeExactly 'SimpleResource/SimpleResource'
        }
    }
}
