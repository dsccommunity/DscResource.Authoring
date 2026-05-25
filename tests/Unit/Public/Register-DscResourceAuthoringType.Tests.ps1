# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Register-DscResourceAuthoringType' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..') -ChildPath 'Fixtures'
        $commandResourcePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'CommandResource') -ChildPath 'simple-tool.dsc.resource.json'
        $metadata = Import-DscResourceAuthoringMetadata -Path $commandResourcePath
        $registration = $metadata | Register-DscResourceAuthoringType
    }

    AfterAll {
        Remove-Item -Path 'Function:\global:Test.Company.Tool' -ErrorAction SilentlyContinue
        Remove-Item -Path 'Function:\global:Test.Company.CompletionTool' -ErrorAction SilentlyContinue
    }

    It 'Registers a .NET authoring type in the DSC namespace' {
        $registration.TypeName | Should -BeExactly 'DSC.Test.Company.Tool'
        $registration.TypeName -as [System.Type] | Should -Not -BeNullOrEmpty
    }

    It 'Registers a resource function named from the DSC resource type' {
        $registration.FunctionName | Should -BeExactly 'Test.Company.Tool'
        Get-Command -Name 'Test.Company.Tool' -CommandType Function | Should -Not -BeNullOrEmpty
    }

    It 'Emits Microsoft.DSC.Resource instances from generated functions' {
        $resource = Test.Company.Tool -InstanceName 'Example tool' -name 'example' -enabled $true
        $resource | Should -BeOfType ([Microsoft.DSC.Resource])
        $resource.Type | Should -BeExactly 'Test.Company/Tool'
        $resource.Name | Should -BeExactly 'Example tool'
    }

    It 'Serializes generated property objects into DSC resource properties' {
        $resource = Test.Company.Tool -name 'example' -enabled $true
        $hashtable = $resource.ToHashtable()

        $hashtable['properties']['name'] | Should -BeExactly 'example'
        $hashtable['properties']['enabled'] | Should -BeTrue
    }

    It 'Exposes schema properties as generated function parameters' {
        $metadata = [PSCustomObject]@{
            Type           = 'Test.Company/CompletionTool'
            Kind           = 'resource'
            Version        = '1.0.0'
            Description    = 'Completion fixture.'
            RequireAdapter = $null
            Capabilities   = @('get')
            Schema         = [ordered]@{
                type       = 'object'
                properties = [ordered]@{
                    keyPath   = [ordered]@{ type = 'string' }
                    valueName = [ordered]@{ type = 'string' }
                }
            }
            SourcePath     = $null
            Manifest       = $null
        }

        $metadata | Register-DscResourceAuthoringType | Out-Null
        $parameters = (Get-Command -Name 'Test.Company.CompletionTool' -CommandType Function).Parameters

        $parameters.Keys | Should -Contain 'keyPath'
        $parameters.Keys | Should -Contain 'valueName'
    }
}