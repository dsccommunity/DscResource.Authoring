# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'New-DscExpression' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force
    }

    It 'Converts Invoke-DscFunction calls and string concatenation' {
        $expression = New-DscExpression -ScriptBlock { (Invoke-DscFunction -Name systemRoot) + '\Windows\System32' }

        $expression | Should -BeOfType ([Microsoft.DSC.Expression])
        $expression.Value | Should -BeExactly "[concat(systemRoot(), '\Windows\System32')]"
    }

    It 'Converts variables to parameter references' {
        $expression = New-DscExpression -ScriptBlock { $installRoot }

        $expression.Value | Should -BeExactly "[parameters('installRoot')]"
    }
}