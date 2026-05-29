# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Import-DscAuthoringResource' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..') -ChildPath 'Fixtures'
        $commandResourcePath = Join-Path -Path (Join-Path -Path $fixturesPath -ChildPath 'CommandResource') -ChildPath 'simple-tool.dsc.resource.json'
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

    AfterAll {
        Remove-Item -Path 'Function:\global:Test.Company.Tool' -ErrorAction SilentlyContinue
        Remove-Item -Path 'Function:\global:Dsc.Executable.Tool' -ErrorAction SilentlyContinue
        Remove-Item -Path 'Function:\global:Adapted.Tool' -ErrorAction SilentlyContinue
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

    Context 'When importing from dsc.exe discovery' {

        BeforeAll {
            $registration = @(Import-DscAuthoringResource -UseDscExecutable -DscExecutablePath $fakeDscPath -PassThru)
        }

        It 'Returns registration information for discovered resources' {
            $registration.Type | Should -Contain 'Dsc.Executable/Tool'
            $registration.Type | Should -Contain 'Adapted/Tool'
        }

        It 'Registers generated functions for discovered resources' {
            Get-Command -Name 'Dsc.Executable.Tool' -CommandType Function | Should -Not -BeNullOrEmpty
            Get-Command -Name 'Adapted.Tool' -CommandType Function | Should -Not -BeNullOrEmpty
        }

        It 'Creates resource instances from dsc.exe metadata' {
            $resource = Dsc.Executable.Tool -InstanceName 'Executable tool' -name 'example'

            $resource | Should -BeOfType ([Microsoft.DSC.Resource])
            $resource.Type | Should -BeExactly 'Dsc.Executable/Tool'
            $resource.ToHashtable()['properties']['name'] | Should -BeExactly 'example'
        }
    }
}