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
        Remove-Item -Path 'Function:\global:Test.Company.SanitizedTool' -ErrorAction SilentlyContinue
        Remove-Item -Path 'Function:\global:Test.Company.EmptyTool' -ErrorAction SilentlyContinue
        Remove-Item -Path 'Function:\global:Test.Company.DefaultTool' -ErrorAction SilentlyContinue
        Remove-Item -Path 'Function:\global:Test.Company.UnsetEnumTool' -ErrorAction SilentlyContinue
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

    It 'Prefixes generated parameters that start with a number' {
        $metadata = [PSCustomObject]@{
            Type           = 'Test.Company/SanitizedTool'
            Kind           = 'resource'
            Version        = '1.0.0'
            Description    = 'Sanitized fixture.'
            RequireAdapter = $null
            Capabilities   = @('get')
            Schema         = [ordered]@{
                type       = 'object'
                properties = [ordered]@{
                    '9lives' = [ordered]@{ type = 'string' }
                }
            }
            SourcePath     = $null
            Manifest       = $null
        }

        $metadata | Register-DscResourceAuthoringType | Out-Null
        $parameters = (Get-Command -Name 'Test.Company.SanitizedTool' -CommandType Function).Parameters

        $parameters.Keys | Should -Contain '_9lives'
    }

    It 'Registers functions when metadata has no schema properties' {
        $metadata = [PSCustomObject]@{
            Type           = 'Test.Company/EmptyTool'
            Kind           = 'resource'
            Version        = '1.0.0'
            Description    = 'Empty fixture.'
            RequireAdapter = $null
            Capabilities   = @('get')
            Schema         = [ordered]@{
                type = 'object'
            }
            SourcePath     = $null
            Manifest       = $null
        }

        $metadata | Register-DscResourceAuthoringType | Out-Null
        $parameters = (Get-Command -Name 'Test.Company.EmptyTool' -CommandType Function).Parameters

        $parameters.Keys | Should -Contain 'InstanceName'
    }

    It 'Initializes generated properties from JSON schema defaults' {
        $metadata = [PSCustomObject]@{
            Type           = 'Test.Company/DefaultTool'
            Kind           = 'resource'
            Version        = '1.0.0'
            Description    = 'Default fixture.'
            RequireAdapter = $null
            Capabilities   = @('get')
            Schema         = [ordered]@{
                type       = 'object'
                properties = [ordered]@{
                    _exist = [ordered]@{ type = 'boolean'; default = $false }
                    status = [ordered]@{ type = 'string'; enum = @('Running', 'Stopped', 'Paused'); default = 'Stopped' }
                }
            }
            SourcePath     = $null
            Manifest       = $null
        }

        $metadata | Register-DscResourceAuthoringType | Out-Null
        $resource = Test.Company.DefaultTool
        $hashtable = $resource.ToHashtable()

        $hashtable['properties']['_exist'] | Should -BeFalse
        $hashtable['properties']['status'] | Should -BeExactly 'Stopped'
    }

    It 'Validates generated function enum parameters' {
        $parameters = (Get-Command -Name 'Test.Company.DefaultTool' -CommandType Function).Parameters
        $validateSet = $parameters['status'].Attributes | Where-Object -FilterScript { $_ -is [System.Management.Automation.ValidateSetAttribute] }

        $validateSet.ValidValues | Should -Contain 'Running'
        $validateSet.ValidValues | Should -Contain 'Stopped'
        { Test.Company.DefaultTool -status 'Invalid' } | Should -Throw
    }

    It 'Validates generated class enum properties' {
        $type = 'DSC.Test.Company.DefaultTool' -as [System.Type]
        $properties = [System.Activator]::CreateInstance($type)

        $properties._exist | Should -BeFalse
        $properties.status.ToString() | Should -BeExactly 'Stopped'
        { $properties.status = 'Invalid' } | Should -Throw
    }

    It 'Does not serialize unset enum properties' {
        $metadata = [PSCustomObject]@{
            Type           = 'Test.Company/UnsetEnumTool'
            Kind           = 'resource'
            Version        = '1.0.0'
            Description    = 'Unset enum fixture.'
            RequireAdapter = $null
            Capabilities   = @('get')
            Schema         = [ordered]@{
                type       = 'object'
                properties = [ordered]@{
                    startType = [ordered]@{ type = 'string'; enum = @('Automatic', 'Manual') }
                }
            }
            SourcePath     = $null
            Manifest       = $null
        }

        $metadata | Register-DscResourceAuthoringType | Out-Null
        $resource = Test.Company.UnsetEnumTool
        $hashtable = $resource.ToHashtable()

        $hashtable['properties'].ContainsKey('startType') | Should -BeFalse
    }
}