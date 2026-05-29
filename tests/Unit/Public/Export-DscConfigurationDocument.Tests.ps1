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
        $configuration = New-DscConfigurationDocument `
            -Resource $resource `
            -Variable @{
                myOutput = "[concat('Hello ', parameters('myParameter'))]"
                myObject = @{ test = 'baz' }
            }
        $json = $configuration | Export-DscConfigurationDocument
        $parsed = $json | ConvertFrom-Json

        $parsed.'$schema' | Should -BeExactly 'https://aka.ms/dsc/schemas/v3/bundled/config/document.json'
        $parsed.variables.myOutput | Should -BeExactly "[concat('Hello ', parameters('myParameter'))]"
        $parsed.variables.myObject.test | Should -BeExactly 'baz'
        $parsed.resources[0].type | Should -BeExactly 'Test.Company/Tool'
        $parsed.resources[0].properties.name | Should -BeExactly 'example'
    }

    It 'Exports the document schema as the first property' {
        $resource = Test.Company.Tool -name 'example'
        $json = $resource | New-DscConfigurationDocument | Export-DscConfigurationDocument
        $firstPropertyLine = $json -split "\r?\n" |
            Where-Object -FilterScript { -not [System.String]::IsNullOrWhiteSpace($_) -and $_.Trim() -ne '{' } |
            Select-Object -First 1

        $firstPropertyLine.TrimStart() | Should -BeLike '"$schema":*'
    }

    It 'Exports resource instances directly by wrapping them in a configuration document' {
        $resource = Test.Company.Tool -name 'example'
        $json = $resource | Export-DscConfigurationDocument
        $parsed = $json | ConvertFrom-Json

        $parsed.resources[0].type | Should -BeExactly 'Test.Company/Tool'
    }

    It 'Creates parent directories when exporting to a file' {
        $resource = Test.Company.Tool -name 'example'
        $path = Join-Path -Path $TestDrive -ChildPath 'nested\example.dsc.config.json'

        $resource | Export-DscConfigurationDocument -Path $path

        Test-Path -LiteralPath $path | Should -BeTrue
        $parsed = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
        $parsed.resources[0].properties.name | Should -BeExactly 'example'
    }

    It 'Does not write the export file when WhatIf is specified' {
        $resource = Test.Company.Tool -name 'example'
        $path = Join-Path -Path $TestDrive -ChildPath 'whatif\example.dsc.config.json'

        $resource | Export-DscConfigurationDocument -Path $path -WhatIf

        Test-Path -LiteralPath $path | Should -BeFalse
    }
}