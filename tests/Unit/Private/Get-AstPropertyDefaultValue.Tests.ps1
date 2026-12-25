BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Get-AstPropertyDefaultValue' {

    BeforeAll {
        InModuleScope 'DscResource.Authoring' {
            # Parses a class with one property and returns that property and every type in the script.
            function script:Get-TestProperty
            {
                param
                (
                    [string] $Property
                )

                $ast = [System.Management.Automation.Language.Parser]::ParseInput(
                    "enum Ensure { Present; Absent }`nclass Limits { static [int] `$Maximum = 5 }`nclass Sample { $Property }", [ref] $null, [ref] $null)
                $types = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $true)
                $sample = $types | Where-Object { $_.Name -eq 'Sample' }

                return @{
                    Property = $sample.Members[0]
                    Types    = [System.Management.Automation.Language.TypeDefinitionAst[]] @($types)
                }
            }
        }
    }

    Context 'Constant initial values' {

        It 'Returns a string' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty "[string] `$Ensure = 'Present'"

                Get-AstPropertyDefaultValue -PropertyAst $test.Property | Should -BeExactly 'Present'
            }
        }

        It 'Returns an integer' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty '[int] $Retries = 3'
                $result = Get-AstPropertyDefaultValue -PropertyAst $test.Property

                $result | Should -Be 3
                $result | Should -BeOfType [int]
            }
        }

        It 'Returns a floating point number' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty '[double] $Factor = 1.5'

                Get-AstPropertyDefaultValue -PropertyAst $test.Property | Should -Be 1.5
            }
        }

        It 'Returns <Text> as a boolean' -ForEach @(
            @{ Text = '$true'; Expected = $true }
            @{ Text = '$false'; Expected = $false }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Text = $Text; Expected = $Expected } {
                $test = Get-TestProperty "[bool] `$Enabled = $Text"
                $result = Get-AstPropertyDefaultValue -PropertyAst $test.Property

                $result | Should -BeOfType [bool]
                $result | Should -Be $Expected
            }
        }

        It 'Returns an array as one object' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty "[string[]] `$Scopes = @('user', 'machine')"
                $result = Get-AstPropertyDefaultValue -PropertyAst $test.Property

                , $result | Should -BeOfType [array]
                $result | Should -Be @('user', 'machine')
            }
        }

        It 'Returns the value of a MaxValue member' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty '[int] $Limit = [int]::MaxValue'

                Get-AstPropertyDefaultValue -PropertyAst $test.Property | Should -Be 2147483647
            }
        }
    }

    Context 'Enumeration members' {

        It 'Returns the member name of an enum defined in the file' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty '[Ensure] $Ensure = [Ensure]::Absent'

                Get-AstPropertyDefaultValue -PropertyAst $test.Property -AllTypeDefinitions $test.Types | Should -BeExactly 'Absent'
            }
        }

        It 'Returns the member name of a .NET enum' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty '[System.DayOfWeek] $Day = [System.DayOfWeek]::Monday'

                Get-AstPropertyDefaultValue -PropertyAst $test.Property | Should -BeExactly 'Monday'
            }
        }

        It 'Returns nothing for a static member of a class defined in the file' {
            InModuleScope 'DscResource.Authoring' {
                $test = Get-TestProperty '[int] $Limit = [Limits]::Maximum'

                Get-AstPropertyDefaultValue -PropertyAst $test.Property -AllTypeDefinitions $test.Types | Should -BeNullOrEmpty
            }
        }
    }

    Context 'No constant value' {

        It 'Returns nothing for <Property>' -ForEach @(
            @{ Property = '[string] $Name' }
            @{ Property = '[string] $Name = $null' }
            @{ Property = '[string] $Stamp = (Get-Date).ToString()' }
            @{ Property = '[guid] $Id = [guid]::NewGuid()' }
            @{ Property = '[string] $Path = "$env:TEMP\file.txt"' }
            @{ Property = '[string] $Empty = [string]::Empty' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Property = $Property } {
                $test = Get-TestProperty $Property

                Get-AstPropertyDefaultValue -PropertyAst $test.Property -AllTypeDefinitions $test.Types | Should -BeNullOrEmpty
            }
        }
    }
}
