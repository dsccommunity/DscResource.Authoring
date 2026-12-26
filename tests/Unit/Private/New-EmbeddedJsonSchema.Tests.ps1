BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'New-EmbeddedJsonSchema' {

    Context 'Schema structure with minimal properties' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'Name'
                    TypeName          = 'String'
                    IsMandatory       = $true
                    IsNotConfigurable = $false
                    EnumValues        = $null
                })
                $properties.Add(@{
                    Name              = 'Enabled'
                    TypeName          = 'Boolean'
                    IsMandatory       = $false
                    IsNotConfigurable = $false
                    EnumValues        = $null
                })
                $script:result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties
            }
        }

        It 'Includes the $schema key' {
            InModuleScope 'DscResource.Authoring' {
                $script:result.Contains('$schema') | Should -BeTrue
            }
        }

        It 'Sets title to the resource name' {
            InModuleScope 'DscResource.Authoring' {
                $script:result['title'] | Should -BeExactly 'TestModule/TestResource'
            }
        }

        It 'Sets type to object' {
            InModuleScope 'DscResource.Authoring' {
                $script:result['type'] | Should -BeExactly 'object'
            }
        }

        It 'Includes the required array' {
            InModuleScope 'DscResource.Authoring' {
                $script:result.Contains('required') | Should -BeTrue
            }
        }

        It 'Sets additionalProperties to false' {
            InModuleScope 'DscResource.Authoring' {
                $script:result['additionalProperties'] | Should -BeFalse
            }
        }

        It 'Includes a properties map' {
            InModuleScope 'DscResource.Authoring' {
                $script:result.Contains('properties') | Should -BeTrue
                $script:result['properties'].Contains('Name') | Should -BeTrue
                $script:result['properties'].Contains('Enabled') | Should -BeTrue
            }
        }

        It 'Adds mandatory properties to the required list' {
            InModuleScope 'DscResource.Authoring' {
                $script:result['required'] | Should -Contain 'Name'
            }
        }

        It 'Does not add non-mandatory properties to the required list' {
            InModuleScope 'DscResource.Authoring' {
                $script:result['required'] | Should -Not -Contain 'Enabled'
            }
        }

        It 'Maps Boolean type to JSON schema type' {
            InModuleScope 'DscResource.Authoring' {
                $enabledProp = $script:result['properties']['Enabled']
                $enabledProp.Contains('type') | Should -BeTrue
                $enabledProp['type'] | Should -BeExactly 'boolean'
            }
        }
    }

    Context 'Schema with enum values' {

        It 'Adds enum and type string for enum properties' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Ensure'
                    TypeName    = 'String'
                    IsMandatory = $false
                    EnumValues  = @('Present', 'Absent')
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties
                $ensureProp = $result['properties']['ensure']
                $ensureProp['type'] | Should -BeExactly 'string'
                $ensureProp['anyOf'][0]['enum'] | Should -Be @('Present', 'Absent')
                $ensureProp['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Present|Absent)$'
            }
        }
    }

    Context 'Schema with Description parameter' {

        It 'Includes description in the schema when provided' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties -Description 'Manages a test resource.'
                $result.Contains('description') | Should -BeTrue
                $result['description'] | Should -BeExactly 'Manages a test resource.'
            }
        }

        It 'Does not include description key when omitted' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties
                $result.Contains('description') | Should -BeFalse
            }
        }
    }

    Context 'Schema with ClassHelp parameter descriptions' {

        It 'Uses ClassHelp parameter description when available' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Name'
                    TypeName    = 'String'
                    IsMandatory = $true
                    EnumValues  = $null
                })
                $classHelp = @{
                    Synopsis    = 'A resource.'
                    Description = 'Does stuff.'
                    Parameters  = @{ Name = 'The unique name of the resource.' }
                }
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties -ClassHelp $classHelp
                $result['properties']['Name']['description'] | Should -BeExactly 'The unique name of the resource.'
            }
        }

        It 'Falls back to default description when ClassHelp has no entry for a property' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Value'
                    TypeName    = 'String'
                    IsMandatory = $false
                    EnumValues  = $null
                })
                $classHelp = @{
                    Synopsis    = 'A resource.'
                    Description = 'Does stuff.'
                    Parameters  = @{}
                }
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties -ClassHelp $classHelp
                $result['properties']['Value']['description'] | Should -BeExactly 'The Value property.'
            }
        }
    }

    Context 'Schema with NotConfigurable property' {

        It 'Sets readOnly to true for a NotConfigurable property' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'ComputedStatus'
                    TypeName          = 'String'
                    IsMandatory       = $false
                    IsNotConfigurable = $true
                    EnumValues        = $null
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties
                $result['properties']['ComputedStatus']['readOnly'] | Should -BeTrue
            }
        }

        It 'Does not set readOnly for a normal property' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'Name'
                    TypeName          = 'String'
                    IsMandatory       = $true
                    IsNotConfigurable = $false
                    EnumValues        = $null
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties
                $result['properties']['Name'].Contains('readOnly') | Should -BeFalse
            }
        }

        It 'Does not add a NotConfigurable property to the required list' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'ComputedStatus'
                    TypeName          = 'String'
                    IsMandatory       = $false
                    IsNotConfigurable = $true
                    EnumValues        = $null
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' `
                    -Properties $properties
                $result['required'] | Should -Not -Contain 'ComputedStatus'
            }
        }
    }

    Context 'ValidatePattern handling' {

        It 'Emits pattern keyword for an ECMA-compatible pattern' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'AuditGuid'
                    TypeName          = 'String'
                    IsMandatory       = $false
                    IsNotConfigurable = $false
                    EnumValues        = $null
                    PatternValue      = '^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$'
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties
                $result['properties']['AuditGuid']['pattern'] | Should -Be '^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$'
            }
        }

        It 'Suppresses pattern and writes a warning for a .NET-specific pattern' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'Value'
                    TypeName          = 'String'
                    IsMandatory       = $false
                    IsNotConfigurable = $false
                    EnumValues        = $null
                    PatternValue      = '\Afoo\Z'
                })
                $result = $null
                { $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties -WarningAction Stop } |
                    Should -Throw
            }
        }

        It 'Emits pattern for a .NET-specific pattern when -AllowNonEcmaPattern is set' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'Value'
                    TypeName          = 'String'
                    IsMandatory       = $false
                    IsNotConfigurable = $false
                    EnumValues        = $null
                    PatternValue      = '\Afoo\Z'
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties -AllowNonEcmaPattern
                $result['properties']['Value']['pattern'] | Should -Be '\Afoo\Z'
            }
        }

        It 'Does not emit pattern when EnumValues is also set' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name              = 'Ensure'
                    TypeName          = 'String'
                    IsMandatory       = $false
                    IsNotConfigurable = $false
                    EnumValues        = @('Present', 'Absent')
                    PatternValue      = '^(Present|Absent)$'
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties
                $result['properties']['ensure'].Contains('pattern') | Should -BeFalse
                $result['properties']['ensure']['anyOf'][0]['enum'] | Should -Be @('Present', 'Absent')
            }
        }
    }

    Context 'Description attribute precedence' {

        It 'Uses the Description attribute when there is no comment-based help entry' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Name'
                    TypeName    = 'String'
                    IsMandatory = $true
                    EnumValues  = $null
                    Description = 'From the attribute.'
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties
                $result['properties']['Name']['description'] | Should -BeExactly 'From the attribute.'
            }
        }

        It 'Prefers the comment-based help entry over the Description attribute' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Name'
                    TypeName    = 'String'
                    IsMandatory = $true
                    EnumValues  = $null
                    Description = 'From the attribute.'
                })
                $classHelp = @{
                    Synopsis    = 'A resource.'
                    Description = 'Does stuff.'
                    Parameters  = @{ Name = 'From help.' }
                }
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties -ClassHelp $classHelp
                $result['properties']['Name']['description'] | Should -BeExactly 'From help.'
            }
        }
    }

    Context 'Array properties with enum values' {

        It 'Emits the enum under items for an array property' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Protocols'
                    TypeName    = 'System.String[]'
                    IsArray     = $true
                    IsMandatory = $false
                    EnumValues  = @('Http', 'Https')
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties
                $protocols = $result['properties']['Protocols']
                $protocols['type'] | Should -BeExactly 'array'
                $protocols.Contains('enum') | Should -BeFalse
                $protocols['items']['type'] | Should -BeExactly 'string'
                $protocols['items']['anyOf'][0]['enum'] | Should -Be @('Http', 'Https')
            }
        }

        It 'Does not emit $defs when no property needs a definition' {
            InModuleScope 'DscResource.Authoring' {
                $properties = [System.Collections.Generic.List[hashtable]]::new()
                $properties.Add(@{
                    Name        = 'Name'
                    TypeName    = 'String'
                    IsMandatory = $true
                    EnumValues  = $null
                })
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $properties
                $result.Contains('$defs') | Should -BeFalse
            }
        }
    }

    Context 'Complex and credential types' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'TypedResource') 'TypedResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'TypedResource' }
                $properties = Get-DscResourceProperty -AllTypeDefinitions $allTypes -TypeDefinitionAst $typeAst

                $script:typedSchema = New-EmbeddedJsonSchema -ResourceName 'TypedResource/TypedResource' `
                    -Properties $properties -AllTypeDefinitions $allTypes
            }
        }

        It 'Adds a $defs section' {
            InModuleScope 'DscResource.Authoring' {
                $script:typedSchema.Contains('$defs') | Should -BeTrue
            }
        }

        It 'References complex properties by $ref' {
            InModuleScope 'DscResource.Authoring' {
                $script:typedSchema['properties']['Primary']['$ref'] | Should -BeExactly '#/$defs/Segment'
                $script:typedSchema['$defs']['Segment']['properties']['Name']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Wraps arrays of complex types under items' {
            InModuleScope 'DscResource.Authoring' {
                $script:typedSchema['properties']['Segments']['type'] | Should -BeExactly 'array'
                $script:typedSchema['properties']['Segments']['items']['$ref'] | Should -BeExactly '#/$defs/Segment'
            }
        }

        It 'Adds nested definitions once' {
            InModuleScope 'DscResource.Authoring' {
                $script:typedSchema['$defs']['Segment']['properties']['Cors']['$ref'] | Should -BeExactly '#/$defs/Cors'
                $script:typedSchema['$defs']['Segment']['properties']['Children']['items']['$ref'] | Should -BeExactly '#/$defs/Segment'
                $script:typedSchema['$defs']['Cors']['properties']['AllowedOrigins']['type'] | Should -BeExactly 'array'
            }
        }

        It 'Adds a PSCredential definition' {
            InModuleScope 'DscResource.Authoring' {
                $script:typedSchema['properties']['Credential']['$ref'] | Should -BeExactly '#/$defs/PSCredential'
                $script:typedSchema['$defs']['PSCredential']['properties'].Keys | Should -Contain 'username'
                $script:typedSchema['$defs']['PSCredential']['properties'].Keys | Should -Contain 'password'
            }
        }

        It 'Does not emit required inside definitions' {
            InModuleScope 'DscResource.Authoring' {
                foreach ($name in $script:typedSchema['$defs'].Keys)
                {
                    $script:typedSchema['$defs'][$name].Contains('required') | Should -BeFalse
                }
            }
        }

        It 'Keeps the top-level required list' {
            InModuleScope 'DscResource.Authoring' {
                $script:typedSchema['required'] | Should -Be @('Name')
            }
        }

        It 'Sorts the definitions by name' {
            InModuleScope 'DscResource.Authoring' {
                @($script:typedSchema['$defs'].Keys) | Should -Be @($script:typedSchema['$defs'].Keys | Sort-Object)
            }
        }

        It 'Keeps the property names of a nested class as they are declared' {
            InModuleScope 'DscResource.Authoring' {
                # The adapter only renames the properties of the resource itself.
                @($script:typedSchema['$defs']['Cors']['properties'].Keys) -ccontains 'AllowedOrigins' | Should -BeTrue
            }
        }
    }

    Context 'Compatibility with the PowerShell adapter' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
                $path = Join-Path (Join-Path $fixturesPath 'CompatResource') 'CompatResource.psm1'
                [System.Management.Automation.Language.Token[]] $tokens = $null
                [System.Management.Automation.Language.ParseError[]] $errors = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
                $allTypes = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.TypeDefinitionAst] }, $false)
                $typeAst = $allTypes | Where-Object { $_.Name -eq 'CompatResource' }
                $properties = Get-DscResourceProperty -AllTypeDefinitions $allTypes -TypeDefinitionAst $typeAst

                $script:compatSchema = New-EmbeddedJsonSchema -ResourceName 'CompatResource/CompatResource' `
                    -Properties $properties -AllTypeDefinitions $allTypes
                $script:compatNames = @($script:compatSchema['properties'].Keys)
                $script:compatOutput = $script:compatSchema['x-dsc-outputSchema']
            }
        }

        It 'Uses the canonical name <Expected> for the property <Declared>' -ForEach @(
            @{ Declared = 'IPAddress'; Expected = 'ipAddress' }
            @{ Declared = 'URL'; Expected = 'url' }
            @{ Declared = 'Mode'; Expected = 'mode' }
            @{ Declared = 'MinimumVersion'; Expected = 'minimumVersion' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Declared = $Declared; Expected = $Expected } {
                $script:compatNames -ccontains $Expected | Should -BeTrue
                $script:compatNames -ccontains $Declared | Should -BeFalse
            }
        }

        It 'Keeps the declared name as the title' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatSchema['properties']['ipAddress']['title'] | Should -BeExactly 'IPAddress'
            }
        }

        It 'Uses canonical names in the required list' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatSchema['required'] | Should -HaveCount 2
                $script:compatSchema['required'][0] | Should -BeExactly 'ipAddress'
                $script:compatSchema['required'][1] | Should -BeExactly 'url'
            }
        }

        It 'Declares the adapter-owned _inDesiredState property' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatSchema['properties']['_inDesiredState']['type'] | Should -BeExactly 'boolean'
                $script:compatSchema['properties']['_inDesiredState']['readOnly'] | Should -BeTrue
                $script:compatSchema['required'] | Should -Not -Contain '_inDesiredState'
            }
        }

        It 'Lists only the key properties in x-dsc-getRequired' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatSchema['x-dsc-getRequired'] | Should -HaveCount 1
                $script:compatSchema['x-dsc-getRequired'][0] | Should -BeExactly 'ipAddress'
            }
        }

        It 'Describes every property in x-dsc-outputSchema' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatOutput['type'] | Should -BeExactly 'object'
                $script:compatOutput['additionalProperties'] | Should -BeFalse
                @($script:compatOutput['properties'].Keys) | Should -Be $script:compatNames
            }
        }

        It 'Requires only the key properties in the output' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatOutput['required'] | Should -HaveCount 1
                $script:compatOutput['required'][0] | Should -BeExactly 'ipAddress'
            }
        }

        It 'Does not let a key property return null' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatOutput['properties']['ipAddress']['type'] | Should -BeExactly 'string'
            }
        }

        It 'Lets a property that is not a key return null' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatOutput['properties']['url']['type'] | Should -Be @('string', 'null')
                $script:compatOutput['properties']['limit']['type'] | Should -Be @('integer', 'null')
            }
        }

        It 'Describes the output as types only' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatOutput['properties']['mode']['type'] | Should -Be @('string', 'null')
                $script:compatOutput['properties']['mode'].Contains('anyOf') | Should -BeFalse
                $script:compatOutput['properties']['size'].Contains('enum') | Should -BeFalse
                $script:compatOutput['properties']['modes']['type'] | Should -Be @('array', 'null')
                $script:compatOutput['properties']['modes']['items']['type'] | Should -BeExactly 'string'
                $script:compatOutput['properties']['secret']['type'] | Should -Be @('object', 'null')
                $script:compatOutput['properties']['credential']['type'] | Should -Be @('object', 'null')
                $script:compatOutput['properties']['timeout']['type'] | Should -Be @('string', 'object', 'null')
            }
        }

        It 'Marks a NotConfigurable property as readOnly in the output' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatOutput['properties']['status']['readOnly'] | Should -BeTrue
            }
        }

        It 'Does not reference definitions from the output schema' {
            InModuleScope 'DscResource.Authoring' {
                # DSC validates returned state against this keyword on its own, so it has to be self-contained.
                ($script:compatOutput | ConvertTo-Json -Depth 20) | Should -Not -Match '\$ref'
            }
        }

        It 'Accepts the members of an enum in any case' {
            InModuleScope 'DscResource.Authoring' {
                $mode = $script:compatSchema['properties']['mode']
                $mode['anyOf'][0]['enum'] | Should -Be @('Fast', 'Slow')
                $mode['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Fast|Slow)$'
            }
        }

        It 'Accepts the values of a ValidateSet in any case' {
            InModuleScope 'DscResource.Authoring' {
                $state = $script:compatSchema['properties']['state']
                $state['anyOf'][0]['enum'] | Should -Be @('Not Configured', 'Enabled')
                $state['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Not Configured|Enabled)$'
            }
        }

        It 'Keeps a ValidateSet with IgnoreCase set to false case-sensitive' {
            InModuleScope 'DscResource.Authoring' {
                $size = $script:compatSchema['properties']['size']
                $size['enum'] | Should -Be @('Small', 'Large')
                $size.Contains('anyOf') | Should -BeFalse
            }
        }

        It 'Does not list the members of a Flags enum defined in <Source>' -ForEach @(
            @{ Source = 'the file'; Name = 'access' }
            @{ Source = '.NET'; Name = 'attributes' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name } {
                $property = $script:compatSchema['properties'][$Name]
                $property['type'] | Should -BeExactly 'string'
                $property.Contains('enum') | Should -BeFalse
                $property.Contains('anyOf') | Should -BeFalse
            }
        }

        It 'Accepts any value for a type it does not know' {
            InModuleScope 'DscResource.Authoring' {
                $script:compatSchema['properties']['gateway'].Contains('type') | Should -BeFalse
            }
        }
    }

    Context 'A resource that can export' {

        BeforeAll {
            InModuleScope 'DscResource.Authoring' {
                $script:exportProperties = [System.Collections.Generic.List[hashtable]]::new()
                $script:exportProperties.Add(@{ Name = 'Name'; TypeName = 'string'; IsKey = $true; IsMandatory = $true })
                $script:exportProperties.Add(@{
                        Name       = 'Port'
                        TypeName   = 'int'
                        Validation = @(@{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32') })
                    })
            }
        }

        It 'Keeps the range exact without AcceptUnsetValue' {
            InModuleScope 'DscResource.Authoring' {
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $script:exportProperties

                $result['properties']['port']['minimum'] | Should -Be 1
            }
        }

        It 'Accepts the value of a property that was not set with AcceptUnsetValue' {
            InModuleScope 'DscResource.Authoring' {
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $script:exportProperties -AcceptUnsetValue

                $result['properties']['port']['minimum'] | Should -Be 0
                $result['properties']['port']['maximum'] | Should -Be 65535
            }
        }

        It 'Leaves the validation keywords out of the output schema' {
            InModuleScope 'DscResource.Authoring' {
                $result = New-EmbeddedJsonSchema -ResourceName 'TestModule/TestResource' -Properties $script:exportProperties

                $result['x-dsc-outputSchema']['properties']['port'].Contains('minimum') | Should -BeFalse
            }
        }
    }
}
