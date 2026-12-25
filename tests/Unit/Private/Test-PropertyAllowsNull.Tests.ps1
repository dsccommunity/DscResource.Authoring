BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Test-PropertyAllowsNull' {

    Context 'Properties that declare null' {

        It 'Rejects null for a property without AllowNull' {
            InModuleScope 'DscResource.Authoring' {
                Test-PropertyAllowsNull -Property @{ Name = 'Comment'; TypeName = 'string' } | Should -BeFalse
            }
        }

        It 'Accepts null for a property with AllowNull' {
            InModuleScope 'DscResource.Authoring' {
                Test-PropertyAllowsNull -Property @{ Name = 'Comment'; TypeName = 'string'; AllowNull = $true } | Should -BeTrue
            }
        }

        It 'Accepts null for a mandatory property of the type <TypeName>' -ForEach @(
            @{ TypeName = 'Nullable[int]' }
            @{ TypeName = 'System.Nullable[System.Int32]' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                Test-PropertyAllowsNull -Property @{ Name = 'Limit'; TypeName = $TypeName; IsMandatory = $true } | Should -BeTrue
            }
        }

        It 'Rejects null for an optional nullable property' {
            InModuleScope 'DscResource.Authoring' {
                Test-PropertyAllowsNull -Property @{ Name = 'Limit'; TypeName = 'Nullable[int]' } | Should -BeFalse
            }
        }

        It 'Rejects null for a mandatory array of a nullable type' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Limits'; TypeName = 'Nullable[int][]'; IsArray = $true; IsMandatory = $true }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
            }
        }

        It 'Accepts null for an array with AllowNull' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Owners'; TypeName = 'string[]'; IsArray = $true; AllowNull = $true }

                Test-PropertyAllowsNull -Property $property | Should -BeTrue
            }
        }
    }

    Context 'Enumerations' {

        It 'Rejects null for an enum, which PowerShell cannot convert null to' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Ensure'; TypeName = 'Ensure'; IsEnum = $true; EnumValues = @('Present', 'Absent'); AllowNull = $true }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
                Test-PropertyAllowsNull -Property $property -SkipConstraint | Should -BeFalse
            }
        }

        It 'Accepts null for a mandatory nullable enum' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Ensure'; TypeName = 'Nullable[Ensure]'; IsEnum = $true; EnumValues = @('Present', 'Absent'); IsMandatory = $true }

                Test-PropertyAllowsNull -Property $property | Should -BeTrue
            }
        }
    }

    Context 'ValidateSet' {

        It 'Accepts null when the set lists the empty string' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Schedule'; TypeName = 'string'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('', 'Daily') }

                Test-PropertyAllowsNull -Property $property | Should -BeTrue
            }
        }

        It 'Rejects null when the set does not list the empty string' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Schedule'; TypeName = 'string'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('Daily', 'Weekly') }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
            }
        }

        It 'Accepts null for a number when the set lists zero' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Tier'; TypeName = 'int'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('0', '1') }

                Test-PropertyAllowsNull -Property $property | Should -BeTrue
            }
        }

        It 'Rejects null for a nullable property with a set' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Tier'; TypeName = 'Nullable[int]'; IsMandatory = $true; HasValidateSet = $true; EnumValues = @('0', '1') }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
            }
        }

        It 'Rejects null for a type it cannot resolve' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{ Name = 'Value'; TypeName = 'NoSuchType'; AllowNull = $true; HasValidateSet = $true; EnumValues = @('a') }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
            }
        }
    }

    Context 'Validation attributes' {

        It '<Result> null for an int with ValidateRange(<Minimum>, <Maximum>)' -ForEach @(
            @{ Minimum = '0'; Maximum = '10'; Expected = $true; Result = 'Accepts' }
            @{ Minimum = '-5'; Maximum = '5'; Expected = $true; Result = 'Accepts' }
            @{ Minimum = '1'; Maximum = '10'; Expected = $false; Result = 'Rejects' }
            @{ Minimum = '-10'; Maximum = '-1'; Expected = $false; Result = 'Rejects' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Minimum = $Minimum; Maximum = $Maximum; Expected = $Expected } {
                $property = @{
                    Name       = 'Retries'
                    TypeName   = 'int'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Range'; Arguments = @($Minimum, $Maximum); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property | Should -Be $Expected
            }
        }

        It '<Result> null for an int with the range kind <Kind>' -ForEach @(
            @{ Kind = 'Positive'; Expected = $false; Result = 'Rejects' }
            @{ Kind = 'Negative'; Expected = $false; Result = 'Rejects' }
            @{ Kind = 'NonNegative'; Expected = $true; Result = 'Accepts' }
            @{ Kind = 'NonPositive'; Expected = $true; Result = 'Accepts' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Kind = $Kind; Expected = $Expected } {
                $property = @{
                    Name       = 'Retries'
                    TypeName   = 'int'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Range'; Arguments = @($Kind); ArgumentTypes = @('String') })
                }

                Test-PropertyAllowsNull -Property $property | Should -Be $Expected
            }
        }

        It '<Result> null for a string with ValidateLength(<Minimum>, 10)' -ForEach @(
            @{ Minimum = '0'; Expected = $true; Result = 'Accepts' }
            @{ Minimum = '1'; Expected = $false; Result = 'Rejects' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Minimum = $Minimum; Expected = $Expected } {
                $property = @{
                    Name       = 'Code'
                    TypeName   = 'string'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Length'; Arguments = @($Minimum, '10'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property | Should -Be $Expected
            }
        }

        It '<Result> null for a string with the pattern <Pattern>' -ForEach @(
            @{ Pattern = '^[a-z]*$'; Expected = $true; Result = 'Accepts' }
            @{ Pattern = '^[a-z]+$'; Expected = $false; Result = 'Rejects' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Pattern = $Pattern; Expected = $Expected } {
                $property = @{
                    Name       = 'Code'
                    TypeName   = 'string'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Pattern'; Arguments = @($Pattern); ArgumentTypes = @('String'); Options = $null })
                }

                Test-PropertyAllowsNull -Property $property | Should -Be $Expected
            }
        }

        It 'Rejects null for a nullable value with a validation attribute' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name        = 'Limit'
                    TypeName    = 'Nullable[int]'
                    IsMandatory = $true
                    Validation  = @(@{ Kind = 'Range'; Arguments = @('0', '10'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
            }
        }

        It '<Result> a null array with ValidateCount(<Minimum>, 5)' -ForEach @(
            @{ Minimum = '0'; Expected = $true; Result = 'Accepts' }
            @{ Minimum = '1'; Expected = $false; Result = 'Rejects' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Minimum = $Minimum; Expected = $Expected } {
                $property = @{
                    Name       = 'Tags'
                    TypeName   = 'string[]'
                    IsArray    = $true
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Count'; Arguments = @($Minimum, '5'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property | Should -Be $Expected
            }
        }

        It 'Rejects a null array with an attribute that applies to its items' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Tags'
                    TypeName   = 'string[]'
                    IsArray    = $true
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Length'; Arguments = @('0', '5'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
            }
        }
    }

    Context 'Items of an array' {

        It 'Accepts null for the items of <TypeName>' -ForEach @(
            @{ TypeName = 'Nullable[int][]' }
            @{ TypeName = 'System.Collections.Generic.List[Nullable[int]]' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                Test-PropertyAllowsNull -Property @{ Name = 'Limits'; TypeName = $TypeName; IsArray = $true } -Item | Should -BeTrue
            }
        }

        It 'Rejects null for the items of <TypeName>' -ForEach @(
            @{ TypeName = 'int[]' }
            @{ TypeName = 'string[]' }
            @{ TypeName = 'Nullable[int]' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                Test-PropertyAllowsNull -Property @{ Name = 'Limits'; TypeName = $TypeName; AllowNull = $true } -Item | Should -BeFalse
            }
        }

        It 'Rejects null for nullable items with an attribute that applies to them' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Limits'
                    TypeName   = 'Nullable[int][]'
                    IsArray    = $true
                    Validation = @(@{ Kind = 'Range'; Arguments = @('0', '10'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property -Item | Should -BeFalse
            }
        }

        It 'Ignores ValidateCount for the items' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Limits'
                    TypeName   = 'Nullable[int][]'
                    IsArray    = $true
                    Validation = @(@{ Kind = 'Count'; Arguments = @('1', '5'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property -Item | Should -BeTrue
            }
        }
    }

    Context 'SkipConstraint' {

        It 'Accepts null for a property that declares it, whatever its attributes' {
            InModuleScope 'DscResource.Authoring' {
                $property = @{
                    Name       = 'Code'
                    TypeName   = 'string'
                    AllowNull  = $true
                    Validation = @(@{ Kind = 'Length'; Arguments = @('1', '10'); ArgumentTypes = @('Int32', 'Int32') })
                }

                Test-PropertyAllowsNull -Property $property | Should -BeFalse
                Test-PropertyAllowsNull -Property $property -SkipConstraint | Should -BeTrue
            }
        }

        It 'Still rejects null for a property that does not declare it' {
            InModuleScope 'DscResource.Authoring' {
                Test-PropertyAllowsNull -Property @{ Name = 'Code'; TypeName = 'string' } -SkipConstraint | Should -BeFalse
            }
        }
    }
}
