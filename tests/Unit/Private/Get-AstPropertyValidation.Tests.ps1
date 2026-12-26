BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Get-AstPropertyValidation' {

    BeforeAll {
        InModuleScope 'DscResource.Authoring' {
            # Returns the attribute AST of the only property of a class with the given attribute text.
            function script:Get-TestAttribute
            {
                param
                (
                    [string] $Attribute,

                    [string] $Type = 'int'
                )

                $ast = [System.Management.Automation.Language.Parser]::ParseInput(
                    "class Sample { $Attribute [$Type] `$Value }", [ref] $null, [ref] $null)
                $property = $ast.Find({ $args[0] -is [System.Management.Automation.Language.PropertyMemberAst] }, $true)

                return $property.Attributes[0]
            }
        }
    }

    Context 'Attributes that are read' {

        It 'Reads a ValidateRange with integer bounds' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateRange(1, 65535)]')

                $result.Kind | Should -BeExactly 'Range'
                $result.Arguments | Should -Be @('1', '65535')
                $result.ArgumentTypes | Should -Be @('Int32', 'Int32')
            }
        }

        It 'Reads a floating point bound in the invariant culture' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateRange(0.5, 1.5)]' -Type 'double')

                $result.Arguments | Should -Be @('0.5', '1.5')
                $result.ArgumentTypes | Should -Be @('Double', 'Double')
            }
        }

        It 'Reads a MaxValue member as a constant' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateRange(0, [int]::MaxValue)]')

                $result.Arguments | Should -Be @('0', '2147483647')
            }
        }

        It 'Reads a range kind given as a string' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute "[ValidateRange('Positive')]")

                $result.Arguments | Should -Be @('Positive')
                $result.ArgumentTypes | Should -Be @('String')
            }
        }

        It 'Reads a range kind given as an enumeration member' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateRange([ValidateRangeKind]::NonNegative)]')

                $result.Arguments | Should -Be @('NonNegative')
            }
        }

        It 'Reads a ValidateLength' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateLength(1, 64)]' -Type 'string')

                $result.Kind | Should -BeExactly 'Length'
                $result.Arguments | Should -Be @('1', '64')
            }
        }

        It 'Reads a ValidateCount' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateCount(1, 5)]' -Type 'string[]')

                $result.Kind | Should -BeExactly 'Count'
                $result.Arguments | Should -Be @('1', '5')
            }
        }

        It 'Reads a ValidatePattern with its options' {
            InModuleScope 'DscResource.Authoring' {
                $attribute = Get-TestAttribute "[ValidatePattern('^[a-z]+$', Options = 'None')]" -Type 'string'
                $result = Get-AstPropertyValidation -Attribute $attribute

                $result.Kind | Should -BeExactly 'Pattern'
                $result.Arguments | Should -Be @('^[a-z]+$')
                $result.Options | Should -BeExactly 'None'
            }
        }

        It 'Leaves the options empty when none are given' {
            InModuleScope 'DscResource.Authoring' {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute '[ValidateLength(1, 64)]' -Type 'string')

                $result.Options | Should -BeNullOrEmpty
            }
        }
    }

    Context 'Attribute names' {

        It 'Reads the attribute written as <Name>' -ForEach @(
            @{ Name = 'ValidateRange' }
            @{ Name = 'ValidateRangeAttribute' }
            @{ Name = 'System.Management.Automation.ValidateRange' }
            @{ Name = 'System.Management.Automation.ValidateRangeAttribute' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name } {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute "[$Name(1, 10)]")

                $result.Kind | Should -BeExactly 'Range'
            }
        }

        It 'Returns nothing for the attribute <Name>' -ForEach @(
            @{ Name = 'DscProperty()' }
            @{ Name = "ValidateSet('a', 'b')" }
            @{ Name = 'ValidateNotNullOrEmpty()' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name } {
                $result = Get-AstPropertyValidation -Attribute (Get-TestAttribute "[$Name]" -Type 'string')

                $result | Should -BeNullOrEmpty
            }
        }
    }

    Context 'Arguments that are not constant' {

        It 'Warns and returns nothing' {
            InModuleScope 'DscResource.Authoring' {
                $attribute = Get-TestAttribute '[ValidateRange(1, [Sample]::Limit)]'
                $result = Get-AstPropertyValidation -Attribute $attribute -PropertyPath 'Sample.Value' -WarningVariable warnings -WarningAction SilentlyContinue

                $result | Should -BeNullOrEmpty
                $warnings | Should -HaveCount 1
                $warnings[0] | Should -Match "Cannot resolve ValidateRange for 'Sample.Value'"
            }
        }
    }
}
