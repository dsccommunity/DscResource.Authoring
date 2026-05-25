# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Get-DscAdapterCachePath' {

    It 'Returns the PowerShell adapter cache path' {
        InModuleScope 'DscResource.Authoring' {
            $result = Get-DscAdapterCachePath -Adapter PowerShell

            $result | Should -Not -BeNullOrEmpty
            Split-Path -Path $result -Leaf | Should -BeExactly 'PSAdapterCache.json'
        }
    }

    It 'Returns the Windows PowerShell adapter cache path when LOCALAPPDATA is available' -Skip:([System.String]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        InModuleScope 'DscResource.Authoring' {
            $result = Get-DscAdapterCachePath -Adapter WindowsPowerShell

            $result | Should -Not -BeNullOrEmpty
            Split-Path -Path $result -Leaf | Should -BeExactly 'WindowsPSAdapterCache.json'
        }
    }

    It 'Returns unique paths for all known adapter caches' {
        InModuleScope 'DscResource.Authoring' {
            $result = @(Get-DscAdapterCachePath -Adapter All)

            $result.Count | Should -Be ($result | Select-Object -Unique).Count
        }
    }
}