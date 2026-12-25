BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Add-JsonSchemaValidationKeyword' {

    Context 'Integer type bounds' {

        It 'Adds the bounds of <TypeName>' -ForEach @(
            @{ TypeName = 'byte'; Minimum = 0; Maximum = 255 }
            @{ TypeName = 'sbyte'; Minimum = -128; Maximum = 127 }
            @{ TypeName = 'int16'; Minimum = -32768; Maximum = 32767 }
            @{ TypeName = 'ushort'; Minimum = 0; Maximum = 65535 }
            @{ TypeName = 'int'; Minimum = -2147483648; Maximum = 2147483647 }
            @{ TypeName = 'System.Int32'; Minimum = -2147483648; Maximum = 2147483647 }
            @{ TypeName = 'uint32'; Minimum = 0; Maximum = 4294967295 }
            @{ TypeName = 'long'; Minimum = [long]::MinValue; Maximum = [long]::MaxValue }
            @{ TypeName = 'System.UInt64'; Minimum = 0; Maximum = [uint64]::MaxValue }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName; Minimum = $Minimum; Maximum = $Maximum } {
                $schema = [ordered]@{ type = 'integer' }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName $TypeName

                $schema['minimum'] | Should -Be $Minimum
                $schema['maximum'] | Should -Be $Maximum
            }
        }

        It 'Writes the bounds as whole numbers' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'uint64'

                $schema | ConvertTo-Json -Compress | Should -BeExactly '{"type":"integer","minimum":0,"maximum":18446744073709551615}'
            }
        }

        It 'Adds no bounds to <TypeName>' -ForEach @(
            @{ TypeName = 'string' }
            @{ TypeName = 'double' }
            @{ TypeName = 'decimal' }
            @{ TypeName = 'bool' }
            @{ TypeName = 'MyType' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                $schema = [ordered]@{}
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName $TypeName

                $schema.Count | Should -Be 0
            }
        }
    }

    Context 'ValidateRange on an integer' {

        It 'Narrows the bounds of the type' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation

                $schema['minimum'] | Should -Be 1
                $schema['maximum'] | Should -Be 65535
            }
        }

        It 'Keeps the bounds of the type when the range is wider' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('-5', '1000'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'byte' -Validation $validation

                $schema['minimum'] | Should -Be 0
                $schema['maximum'] | Should -Be 255
            }
        }

        It 'Rounds floating point bounds inwards' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('0.5', '9.5'); ArgumentTypes = @('Double', 'Double') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation

                $schema['minimum'] | Should -Be 1
                $schema['maximum'] | Should -Be 9
            }
        }

        It 'Maps the range kind <Kind>' -ForEach @(
            @{ Kind = 'Positive'; Minimum = 1; Maximum = 2147483647 }
            @{ Kind = 'NonNegative'; Minimum = 0; Maximum = 2147483647 }
            @{ Kind = 'Negative'; Minimum = -2147483648; Maximum = -1 }
            @{ Kind = 'NonPositive'; Minimum = -2147483648; Maximum = 0 }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Kind = $Kind; Minimum = $Minimum; Maximum = $Maximum } {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @($Kind); ArgumentTypes = @('String') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation

                $schema['minimum'] | Should -Be $Minimum
                $schema['maximum'] | Should -Be $Maximum
            }
        }

        It 'Ignores bounds that are not numbers' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('a', 'z'); ArgumentTypes = @('String', 'String') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation

                $schema['minimum'] | Should -Be -2147483648
                $schema['maximum'] | Should -Be 2147483647
            }
        }
    }

    Context 'ValidateRange on a floating point number' {

        It 'Uses floating point bounds as they are for a double' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Range'; Arguments = @('0.5', '1.5'); ArgumentTypes = @('Double', 'Double') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'double' -Validation $validation

                $schema['minimum'] | Should -Be 0.5
                $schema['maximum'] | Should -Be 1.5
            }
        }

        It 'Widens integer bounds by a half for a double' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Range'; Arguments = @('1', '10'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'double' -Validation $validation

                $schema['minimum'] | Should -Be 0.5
                $schema['maximum'] | Should -Be 10.5
            }
        }

        It 'Maps the range kind Positive to an exclusive minimum' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Range'; Arguments = @('Positive'); ArgumentTypes = @('String') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'double' -Validation $validation

                $schema['exclusiveMinimum'] | Should -Be 0
                $schema.Contains('minimum') | Should -BeFalse
            }
        }

        It 'Adds no bounds to <TypeName>' -ForEach @(
            @{ TypeName = 'single' }
            @{ TypeName = 'float' }
            @{ TypeName = 'decimal' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ TypeName = $TypeName } {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Range'; Arguments = @('1', '10'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName $TypeName -Validation $validation

                $schema.Keys | Should -Be @('type')
            }
        }
    }

    Context 'IncludeZero' {

        It 'Widens an integer range that starts above zero' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation -IncludeZero

                $schema['minimum'] | Should -Be 0
                $schema['maximum'] | Should -Be 65535
            }
        }

        It 'Widens an integer range that ends below zero' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('-10', '-1'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation -IncludeZero

                $schema['minimum'] | Should -Be -10
                $schema['maximum'] | Should -Be 0
            }
        }

        It 'Leaves a range that includes zero as it is' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'integer' }
                $validation = @{ Kind = 'Range'; Arguments = @('-5', '5'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'int' -Validation $validation -IncludeZero

                $schema['minimum'] | Should -Be -5
                $schema['maximum'] | Should -Be 5
            }
        }

        It 'Widens a double range to zero' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Range'; Arguments = @('0.5', '1.5'); ArgumentTypes = @('Double', 'Double') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'double' -Validation $validation -IncludeZero

                $schema['minimum'] | Should -Be 0
                $schema['maximum'] | Should -Be 1.5
            }
        }

        It 'Maps the range kind Positive of a double to a minimum of zero' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Range'; Arguments = @('Positive'); ArgumentTypes = @('String') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'double' -Validation $validation -IncludeZero

                $schema['minimum'] | Should -Be 0
                $schema.Contains('exclusiveMinimum') | Should -BeFalse
            }
        }
    }

    Context 'Strings' {

        It 'Describes a char as a string of one character' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'string' }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'char'

                $schema['minLength'] | Should -Be 1
                $schema['maxLength'] | Should -Be 1
            }
        }

        It 'Maps a ValidateLength that starts at one' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'string' }
                $validation = @{ Kind = 'Length'; Arguments = @('1', '64'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'string' -Validation $validation

                $schema['minLength'] | Should -Be 1
                $schema['maxLength'] | Should -Be 64
            }
        }

        It 'Adds no minimum length for a ValidateLength that starts at zero' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'string' }
                $validation = @{ Kind = 'Length'; Arguments = @('0', '64'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'string' -Validation $validation

                $schema.Contains('minLength') | Should -BeFalse
                $schema['maxLength'] | Should -Be 64
            }
        }

        It 'Lets a string with wide characters pass a longer minimum length' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'string' }
                $validation = @{ Kind = 'Length'; Arguments = @('3', '10'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'string' -Validation $validation

                $schema.Contains('minLength') | Should -BeFalse
                $schema['anyOf'] | Should -HaveCount 2
                $schema['anyOf'][0]['minLength'] | Should -Be 3
                $schema['anyOf'][1]['pattern'] | Should -BeExactly '[^\x00-\uFFFF]'
                $schema['maxLength'] | Should -Be 10
            }
        }

        It 'Ignores a ValidateLength on a type that is not a string' {
            InModuleScope 'DscResource.Authoring' {
                $schema = [ordered]@{ type = 'number' }
                $validation = @{ Kind = 'Length'; Arguments = @('1', '64'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'double' -Validation $validation

                $schema.Keys | Should -Be @('type')
            }
        }
    }

    Context 'Attributes that are handled elsewhere' {

        It 'Ignores <Kind>' -ForEach @(
            @{ Kind = 'Count' }
            @{ Kind = 'Pattern' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Kind = $Kind } {
                $schema = [ordered]@{ type = 'string' }
                $validation = @{ Kind = $Kind; Arguments = @('1', '5'); ArgumentTypes = @('Int32', 'Int32') }
                Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'string' -Validation $validation

                $schema.Keys | Should -Be @('type')
            }
        }
    }
}
