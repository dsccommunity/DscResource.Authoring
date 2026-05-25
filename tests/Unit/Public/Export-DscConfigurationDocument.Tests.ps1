# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Export-DscConfigurationDocument' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..') -ChildPath 'Fixtures'
        $commandResourcePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'CommandResource') -ChildPath 'simple-tool.dsc.resource.json'
        Import-DscAuthoringResource -Path $commandResourcePath
    }

    AfterAll {
        Remove-Item -Path 'Function:\global:Test.Company.Tool' -ErrorAction SilentlyContinue
    }

    It 'Exports a configuration document to JSON text' {
        $resource = Test.Company.Tool -InstanceName 'Example tool' -name 'example'
        $configuration = New-DscConfigurationDocument -Resource $resource
        $json = $configuration | Export-DscConfigurationDocument
        $parsed = $json | ConvertFrom-Json

        $parsed.'$schema' | Should -BeExactly 'https://aka.ms/dsc/schemas/v3/bundled/config/document.json'
        $parsed.resources[0].type | Should -BeExactly 'Test.Company/Tool'
        $parsed.resources[0].properties.name | Should -BeExactly 'example'
    }

    It 'Exports resource instances directly by wrapping them in a configuration document' {
        $resource = Test.Company.Tool -name 'example'
        $json = $resource | Export-DscConfigurationDocument
        $parsed = $json | ConvertFrom-Json

        $parsed.resources[0].type | Should -BeExactly 'Test.Company/Tool'
    }
}