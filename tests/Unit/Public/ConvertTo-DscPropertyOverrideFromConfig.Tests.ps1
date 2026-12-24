BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-DscPropertyOverrideFromConfig' {

    Context 'With complete entries' {

        BeforeAll {
            $config = @(
                @{
                    Name        = 'Count'
                    Description = 'The number of items.'
                    Title       = 'Item count'
                    JsonSchema  = @{ minimum = 0; maximum = 100 }
                    RemoveKeys  = @('type')
                    Required    = $true
                }
                @{
                    Name = 'Name'
                }
            )

            $result = ConvertTo-DscPropertyOverrideFromConfig -OverrideConfig $config
        }

        It 'Returns one override per entry' {
            $result | Should -HaveCount 2
        }

        It 'Returns DscPropertyOverride objects' {
            $result[0].GetType().Name | Should -BeExactly 'DscPropertyOverride'
            $result[1].GetType().Name | Should -BeExactly 'DscPropertyOverride'
        }

        It 'Maps every supported key' {
            $result[0].Name | Should -BeExactly 'Count'
            $result[0].Description | Should -BeExactly 'The number of items.'
            $result[0].Title | Should -BeExactly 'Item count'
            $result[0].JsonSchema['minimum'] | Should -Be 0
            $result[0].JsonSchema['maximum'] | Should -Be 100
            $result[0].RemoveKeys | Should -Be @('type')
            $result[0].Required | Should -BeTrue
        }

        It 'Leaves optional fields empty when the entry omits them' {
            $result[1].Name | Should -BeExactly 'Name'
            $result[1].Description | Should -BeNullOrEmpty
            $result[1].Title | Should -BeNullOrEmpty
            $result[1].RemoveKeys | Should -BeNullOrEmpty
            $result[1].Required | Should -BeNullOrEmpty
        }
    }

    Context 'With an entry that has no Name' {

        It 'Skips the entry and writes a warning' {
            $config = @(
                @{ Description = 'No name here.' }
                @{ Name = 'Kept' }
            )

            $result = ConvertTo-DscPropertyOverrideFromConfig -OverrideConfig $config -WarningVariable warnings -WarningAction SilentlyContinue

            $result | Should -HaveCount 1
            $result[0].Name | Should -BeExactly 'Kept'
            $warnings | Should -Not -BeNullOrEmpty
            $warnings[0] | Should -BeLike '*missing or empty Name*'
        }
    }

    Context 'Return shape' {

        It 'Returns an array for a single entry' {
            $result = ConvertTo-DscPropertyOverrideFromConfig -OverrideConfig @(@{ Name = 'Only' })

            $result -is [System.Array] | Should -BeTrue
            @($result).Count | Should -Be 1
        }

        It 'Accepts ordered dictionaries as JsonSchema' {
            $result = ConvertTo-DscPropertyOverrideFromConfig -OverrideConfig @(@{ Name = 'Count'; JsonSchema = [ordered]@{ minimum = 1 } })

            $result[0].JsonSchema['minimum'] | Should -Be 1
        }
    }
}
