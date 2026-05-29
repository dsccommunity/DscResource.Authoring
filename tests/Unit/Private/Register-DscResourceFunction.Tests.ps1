# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Remove-Item -Path 'Function:\global:Test.Private.RegisteredResource' -ErrorAction SilentlyContinue
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Register-DscResourceFunction' {

    It 'Registers a function that emits Microsoft.DSC.Resource instances' {
        InModuleScope 'DscResource.Authoring' {
            $propertyTypeName = 'DSC.Private.Tests.RegisteredResource'
            if (-not ($propertyTypeName -as [System.Type]))
            {
                Add-Type -TypeDefinition @'
namespace DSC.Private.Tests
{
    public sealed class RegisteredResource
    {
        public object name { get; set; }
        public object enabled { get; set; }
    }
}
'@ -Language CSharp
            }

            $metadata = [ordered]@{
                Type           = 'Test.Private/RegisteredResource'
                RequireAdapter = 'Microsoft.Adapter/PowerShell'
                Schema         = [ordered]@{
                    type       = 'object'
                    properties = [ordered]@{
                        name    = @{ type = 'string' }
                        enabled = @{ type = 'boolean' }
                    }
                }
            }

            $functionName = Register-DscResourceFunction -Metadata $metadata -PropertyTypeName $propertyTypeName
            $resource = Test.Private.RegisteredResource -InstanceName 'Example' -name 'example' -enabled $true

            $functionName | Should -BeExactly 'Test.Private.RegisteredResource'
            $resource | Should -BeOfType ([Microsoft.DSC.Resource])
            $resource.Name | Should -BeExactly 'Example'
            $resource.Type | Should -BeExactly 'Test.Private/RegisteredResource'
            $resource.Directives.RequireAdapter | Should -BeExactly 'Microsoft.Adapter/PowerShell'
            $resource.ToHashtable()['properties']['name'] | Should -BeExactly 'example'
            $resource.ToHashtable()['properties']['enabled'] | Should -BeTrue
        }
    }
}