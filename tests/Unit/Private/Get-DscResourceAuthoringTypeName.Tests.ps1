# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Get-DscResourceAuthoringTypeName' {

    It 'Converts slashes and dots to DSC namespace segments' {
        InModuleScope 'DscResource.Authoring' {
            $result = Get-DscResourceAuthoringTypeName -ResourceType 'Microsoft.Windows/Service'

            $result | Should -BeExactly 'DSC.Microsoft.Windows.Service'
        }
    }

    It 'Sanitizes invalid C# identifier characters' {
        InModuleScope 'DscResource.Authoring' {
            $result = Get-DscResourceAuthoringTypeName -ResourceType 'Vendor/123-Resource'

            $result | Should -BeExactly 'DSC.Vendor._123_Resource'
        }
    }
}