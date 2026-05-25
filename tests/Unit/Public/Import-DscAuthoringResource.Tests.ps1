# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Import-DscAuthoringResource' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..') -ChildPath 'Fixtures'
        $commandResourcePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'CommandResource') -ChildPath 'simple-tool.dsc.resource.json'
    }

    AfterAll {
        Remove-Item -Path 'Function:\global:Test.Company.Tool' -ErrorAction SilentlyContinue
    }

    Context 'When importing command resource manifests' {

        BeforeAll {
            $registration = Import-DscAuthoringResource -Path $commandResourcePath -PassThru
        }

        It 'Returns registration information when PassThru is specified' {
            $registration.Type | Should -BeExactly 'Test.Company/Tool'
            $registration.TypeName | Should -BeExactly 'DSC.Test.Company.Tool'
            $registration.FunctionName | Should -BeExactly 'Test.Company.Tool'
        }

        It 'Registers a generated resource function' {
            Get-Command -Name 'Test.Company.Tool' -CommandType Function | Should -Not -BeNullOrEmpty
        }

        It 'Creates resource instances from the generated function' {
            $resource = Test.Company.Tool -InstanceName 'Example tool' -name 'example' -enabled $true

            $resource | Should -BeOfType ([Microsoft.DSC.Resource])
            $resource.Type | Should -BeExactly 'Test.Company/Tool'
            $resource.Name | Should -BeExactly 'Example tool'
            $resource.ToHashtable()['properties']['name'] | Should -BeExactly 'example'
            $resource.ToHashtable()['properties']['enabled'] | Should -BeTrue
        }
    }

    Context 'When importing preloaded metadata' {

        BeforeAll {
            Remove-Item -Path 'Function:\global:Test.Company.Tool' -ErrorAction SilentlyContinue
            $metadata = Import-DscResourceAuthoringMetadata -Path $commandResourcePath
            $registration = $metadata | Import-DscAuthoringResource -PassThru
        }

        It 'Accepts metadata from the pipeline' {
            $registration.Type | Should -BeExactly 'Test.Company/Tool'
            Get-Command -Name 'Test.Company.Tool' -CommandType Function | Should -Not -BeNullOrEmpty
        }
    }
}