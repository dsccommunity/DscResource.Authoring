BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force

    $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
    $script:simplePsm1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
    $script:multiPsm1 = Join-Path (Join-Path $fixturesPath 'MultiResource') 'MultiResource.psm1'
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Get-DscResourceCapability' {

    Context 'Class with Get, Test and Set methods' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'SimpleResource' }
                $script:capabilities = Get-DscResourceCapability -MemberAst $typeAst.Members
            }
        }

        It 'Returns get capability' {
            InModuleScope 'DscResource.Authoring' {
                $script:capabilities | Should -Contain 'get'
            }
        }

        It 'Returns set capability' {
            InModuleScope 'DscResource.Authoring' {
                $script:capabilities | Should -Contain 'set'
            }
        }

        It 'Returns test capability' {
            InModuleScope 'DscResource.Authoring' {
                $script:capabilities | Should -Contain 'test'
            }
        }

        It 'Does not return delete or export capabilities' {
            InModuleScope 'DscResource.Authoring' {
                $script:capabilities | Should -Not -Contain 'delete'
                $script:capabilities | Should -Not -Contain 'export'
            }
        }

        It 'Returns unique capability values only' {
            InModuleScope 'DscResource.Authoring' {
                $script:capabilities.Count | Should -Be ($script:capabilities | Select-Object -Unique).Count
            }
        }
    }

    Context 'Class with all supported DSC methods' {

        It 'Returns capability values for every supported method' {
            InModuleScope 'DscResource.Authoring' {
                $path = Join-Path -Path $TestDrive -ChildPath 'AllCapabilities.psm1'
                @'
[DscResource()]
class AllCapabilities {
    [AllCapabilities] Get() { return $this }
    [void] Set() { }
    [bool] Test() { return $true }
    [void] WhatIf() { }
    [bool] SetHandlesExist() { return $true }
    [void] Delete() { }
    [AllCapabilities[]] Export() { return @($this) }
}
'@ | Set-Content -Path $path

                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref] $tokens, [ref] $errors)
                $typeAst = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false) |
                    Where-Object -FilterScript { $_.Name -eq 'AllCapabilities' }

                $capabilities = Get-DscResourceCapability -MemberAst $typeAst.Members

                $capabilities | Should -Contain 'get'
                $capabilities | Should -Contain 'set'
                $capabilities | Should -Contain 'test'
                $capabilities | Should -Contain 'whatIf'
                $capabilities | Should -Contain 'setHandlesExist'
                $capabilities | Should -Contain 'delete'
                $capabilities | Should -Contain 'export'
            }
        }
    }
}
