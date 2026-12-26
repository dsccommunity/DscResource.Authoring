BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Add-JsonSchemaDefinition' {

    BeforeAll {
        InModuleScope 'DscResource.Authoring' {
            $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
            $path = Join-Path (Join-Path $fixturesPath 'TypedResource') 'TypedResource.psm1'
            [System.Management.Automation.Language.Token[]] $tokens = $null
            [System.Management.Automation.Language.ParseError[]] $errors = $null
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
            $script:definitionAllTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
        }
    }

    Context 'Class with DscProperty members' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $script:definitions = [ordered]@{}
                Add-JsonSchemaDefinition -Name 'Segment' -AllTypeDefinitions $script:definitionAllTypes -Definitions $script:definitions
            }
        }

        It 'Adds an object definition with the DscProperty members' {
            InModuleScope 'DscResource.Authoring' {
                $segment = $script:definitions['Segment']
                $segment['type'] | Should -BeExactly 'object'
                $segment['additionalProperties'] | Should -BeFalse
                @($segment['properties'].Keys) | Should -Be @('Name', 'Cors', 'Children')
                $segment['properties']['Name']['type'] | Should -BeExactly 'string'
                $segment['properties']['Name']['description'] | Should -BeExactly 'The segment name.'
            }
        }

        It 'Adds nested definitions recursively' {
            InModuleScope 'DscResource.Authoring' {
                $script:definitions['Segment']['properties']['Cors']['$ref'] | Should -BeExactly '#/$defs/Cors'
                $script:definitions['Cors']['properties']['AllowCredentials']['type'] | Should -BeExactly 'boolean'
                $script:definitions['Cors']['properties']['AllowedOrigins']['type'] | Should -BeExactly 'array'
            }
        }

        It 'Guards against self-referencing classes' {
            InModuleScope 'DscResource.Authoring' {
                $script:definitions['Segment']['properties']['Children']['type'] | Should -BeExactly 'array'
                $script:definitions['Segment']['properties']['Children']['items']['$ref'] | Should -BeExactly '#/$defs/Segment'
                $script:definitions.Count | Should -Be 2
            }
        }

        It 'Omits the required list' {
            InModuleScope 'DscResource.Authoring' {
                $script:definitions['Segment'].Contains('required') | Should -BeFalse
            }
        }

        It 'Does not add a definition twice' {
            InModuleScope 'DscResource.Authoring' {
                $before = $script:definitions['Segment']
                Add-JsonSchemaDefinition -Name 'Segment' -AllTypeDefinitions $script:definitionAllTypes -Definitions $script:definitions

                $script:definitions.Count | Should -Be 2
                [object]::ReferenceEquals($before, $script:definitions['Segment']) | Should -BeTrue
            }
        }
    }

    Context 'Class without DscProperty members' {

        It 'Uses the public instance properties' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                Add-JsonSchemaDefinition -Name 'PlainSettings' -AllTypeDefinitions $script:definitionAllTypes -Definitions $definitions

                @($definitions['PlainSettings']['properties'].Keys) | Should -Be @('Region', 'Retries')
                $definitions['PlainSettings']['properties']['Retries']['type'] | Should -BeExactly 'integer'
            }
        }
    }

    Context 'Unknown class name' {

        It 'Adds nothing' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                Add-JsonSchemaDefinition -Name 'DoesNotExist' -AllTypeDefinitions $script:definitionAllTypes -Definitions $definitions

                $definitions.Count | Should -Be 0
            }
        }
    }

    Context 'A resource that can export' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'ValidationResource') 'ValidationResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $script:exportAllTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
            }
        }

        It 'Describes the class as declared without AcceptUnsetValue' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                Add-JsonSchemaDefinition -Name 'Endpoint' -AllTypeDefinitions $script:exportAllTypes -Definitions $definitions
                $properties = $definitions['Endpoint']['properties']

                $properties['HostName']['type'] | Should -BeExactly 'string'
                $properties['Port']['minimum'] | Should -Be 1
                $properties['Protocol']['type'] | Should -BeExactly 'string'
                $properties['Fallback']['$ref'] | Should -BeExactly '#/$defs/Endpoint'
            }
        }

        It 'Accepts the object the adapter returns with AcceptUnsetValue' {
            InModuleScope 'DscResource.Authoring' {
                $definitions = [ordered]@{}
                Add-JsonSchemaDefinition -Name 'Endpoint' -AllTypeDefinitions $script:exportAllTypes -Definitions $definitions -AcceptUnsetValue
                $properties = $definitions['Endpoint']['properties']

                $properties['HostName']['type'] | Should -Be @('string', 'null')
                $properties['Port']['type'] | Should -Be @('integer', 'null')
                $properties['Port']['minimum'] | Should -Be 0
                $properties['Protocol']['type'] | Should -Be @('string', 'integer', 'null')
                $properties['Rights']['type'] | Should -Be @('string', 'integer', 'null')
                $properties['Aliases']['type'] | Should -Be @('array', 'null')
                $properties['Fallback']['anyOf'][0]['$ref'] | Should -BeExactly '#/$defs/Endpoint'
                $properties['Fallback']['anyOf'][1]['type'] | Should -BeExactly 'null'
            }
        }
    }
}
