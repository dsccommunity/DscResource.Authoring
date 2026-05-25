# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-DscExpressionText' {

    It 'Converts Invoke-DscFunction calls and string concatenation to concat syntax' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { (Invoke-DscFunction -Name systemRoot) + '\Windows\System32' }
            $result = ConvertTo-DscExpressionText -Ast $scriptBlock.Ast

            $result | Should -BeExactly "concat(systemRoot(), '\Windows\System32')"
        }
    }

    It 'Converts variables to parameter references' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { $installRoot }
            $result = ConvertTo-DscExpressionText -Ast $scriptBlock.Ast

            $result | Should -BeExactly "parameters('installRoot')"
        }
    }

    It 'Throws for unsupported commands' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { Get-ChildItem }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } | Should -Throw
        }
    }
}