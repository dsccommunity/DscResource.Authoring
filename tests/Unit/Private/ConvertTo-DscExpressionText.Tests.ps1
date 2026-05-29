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

    It 'Flattens nested concat expressions' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { 'a' + ('b' + 'c') }
            $result = ConvertTo-DscExpressionText -Ast $scriptBlock.Ast

            $result | Should -BeExactly "concat('a', 'b', 'c')"
        }
    }

    It 'Converts constants using DSC expression formatting' {
        InModuleScope 'DscResource.Authoring' {
            ConvertTo-DscExpressionText -Ast ({ 12.5 }).Ast | Should -BeExactly '12.5'
        }
    }

    It 'Converts variables to parameter references' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { $installRoot }
            $result = ConvertTo-DscExpressionText -Ast $scriptBlock.Ast

            $result | Should -BeExactly "parameters('installRoot')"
        }
    }

    It 'Converts type-constrained variables to parameter references' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { [string] $installRoot }
            $result = ConvertTo-DscExpressionText -Ast $scriptBlock.Ast

            $result | Should -BeExactly "parameters('installRoot')"
        }
    }

    It 'Converts Invoke-DscFunction arguments' {
        InModuleScope 'DscResource.Authoring' {
            $singleArgument = { Invoke-DscFunction -Name base64 -Argument $value }
            $arrayArgument = { Invoke-DscFunction -Name concat -Argument 'prefix', $name, 3 }

            ConvertTo-DscExpressionText -Ast $singleArgument.Ast |
                Should -BeExactly "base64(parameters('value'))"

            ConvertTo-DscExpressionText -Ast $arrayArgument.Ast |
                Should -BeExactly "concat('prefix', parameters('name'), 3)"
        }
    }

    It 'Throws when script blocks contain multiple statements' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { $first; $second }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } |
                Should -Throw '*exactly one statement*'
        }
    }

    It 'Throws for pipeline expressions' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { 'value' | Write-Output }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } |
                Should -Throw '*Pipeline expressions are not supported*'
        }
    }

    It 'Throws for unsupported binary operators' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { 10 - 1 }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } |
                Should -Throw '*operator is not supported*'
        }
    }

    It 'Throws for unsupported commands' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { Get-ChildItem }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } | Should -Throw
        }
    }

    It 'Throws when Invoke-DscFunction is missing the Name parameter' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { Invoke-DscFunction -Argument 'value' }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } |
                Should -Throw '*requires the -Name parameter*'
        }
    }

    It 'Throws for unsupported expression syntax' {
        InModuleScope 'DscResource.Authoring' {
            $scriptBlock = { @('value') }

            { ConvertTo-DscExpressionText -Ast $scriptBlock.Ast } |
                Should -Throw '*is not supported*'
        }
    }
}