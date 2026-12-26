# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'New-DscAdaptedResourceManifest' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force

        $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
    }

    Context 'Simple module with a single DSC resource' {

        BeforeAll {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $result = New-DscAdaptedResourceManifest -Path $psd1
        }

        It 'Returns exactly one manifest object' {
            $result | Should -HaveCount 1
        }

        It 'Returns a DscAdaptedResourceManifest object' {
            $result.GetType().Name | Should -BeExactly 'DscAdaptedResourceManifest'
        }

        It 'Sets the correct resource type' {
            $result.Type | Should -BeExactly 'SimpleResource/SimpleResource'
        }

        It 'Sets the kind to resource' {
            $result.Kind | Should -BeExactly 'resource'
        }

        It 'Sets the version from the module manifest' {
            $result.Version | Should -BeExactly '1.0.0'
        }

        It 'Sets the description from the module manifest' {
            $result.Description | Should -BeExactly 'A simple DSC resource for testing.'
        }

        It 'Sets the author from the module manifest' {
            $result.Author | Should -BeExactly 'Microsoft'
        }

        It 'Sets the schema URI' {
            $result.Schema | Should -BeExactly 'https://aka.ms/dsc/schemas/v3/bundled/resource/adapted/manifest.json'
        }

        It 'Sets the require adapter to Microsoft.DSC/PowerShell' {
            $result.RequireAdapter | Should -BeExactly 'Microsoft.Adapter/PowerShell'
        }

        It 'Sets the path to the psd1 relative path' {
            $result.Path | Should -BeLike '*SimpleResource*'
        }

        It 'Detects get, set, and test capabilities' {
            $result.Capabilities | Should -Contain 'get'
            $result.Capabilities | Should -Contain 'set'
            $result.Capabilities | Should -Contain 'test'
        }

        It 'Does not include capabilities for methods that do not exist' {
            $result.Capabilities | Should -Not -Contain 'delete'
            $result.Capabilities | Should -Not -Contain 'export'
            $result.Capabilities | Should -Not -Contain 'whatIf'
        }

        It 'Includes an embedded JSON schema' {
            $result.ManifestSchema | Should -Not -BeNullOrEmpty
            $result.ManifestSchema.Embedded | Should -Not -BeNullOrEmpty
        }

        It 'Schema has correct $schema URI' {
            $result.ManifestSchema.Embedded['$schema'] | Should -BeExactly 'https://json-schema.org/draft/2020-12/schema'
        }

        It 'Schema has type set to object' {
            $result.ManifestSchema.Embedded['type'] | Should -BeExactly 'object'
        }

        It 'Schema includes Key property as required' {
            $result.ManifestSchema.Embedded['required'] | Should -Contain 'Name'
        }

        It 'Schema includes Mandatory property as required' {
            $result.ManifestSchema.Embedded['required'] | Should -Contain 'Value'
        }

        It 'Schema maps string properties correctly' {
            $result.ManifestSchema.Embedded['properties']['Name']['type'] | Should -BeExactly 'string'
            $result.ManifestSchema.Embedded['properties']['Value']['type'] | Should -BeExactly 'string'
        }

        It 'Schema maps bool properties correctly' {
            $result.ManifestSchema.Embedded['properties']['Enabled']['type'] | Should -BeExactly 'boolean'
        }
    }

    Context 'Module with multiple DSC resources, inheritance, and enums' {

        BeforeAll {
            $psd1 = Join-Path (Join-Path $fixturesPath 'MultiResource') 'MultiResource.psd1'
            $results = @(New-DscAdaptedResourceManifest -Path $psd1)
        }

        It 'Returns two manifest objects' {
            $results | Should -HaveCount 2
        }

        It 'Returns manifests for ResourceA and ResourceB' {
            $results.Type | Should -Contain 'MultiResource/ResourceA'
            $results.Type | Should -Contain 'MultiResource/ResourceB'
        }

        It 'All manifests share the same module version' {
            $results | ForEach-Object {
                $_.Version | Should -BeExactly '2.5.0'
            }
        }

        It 'All manifests share the same author' {
            $results | ForEach-Object {
                $_.Author | Should -BeExactly 'Microsoft'
            }
        }

        Context 'ResourceA - inheritance, enums, delete, export' {

            BeforeAll {
                $resourceA = $results | Where-Object { $_.Type -eq 'MultiResource/ResourceA' }
            }

            It 'Detects get, set, test, and export capabilities' {
                $resourceA.Capabilities | Should -Contain 'get'
                $resourceA.Capabilities | Should -Contain 'set'
                $resourceA.Capabilities | Should -Contain 'test'
                $resourceA.Capabilities | Should -Contain 'export'
            }

            It 'Does not advertise delete, which the PowerShell adapters cannot invoke' {
                $resourceA.Capabilities | Should -Not -Contain 'delete'
            }

            It 'Includes inherited BaseProperty from base class' {
                $resourceA.ManifestSchema.Embedded['properties'].Keys | Should -Contain 'BaseProperty'
            }

            It 'Includes own properties' {
                $props = $resourceA.ManifestSchema.Embedded['properties']
                $props.Keys | Should -Contain 'Name'
                $props.Keys | Should -Contain 'Ensure'
                $props.Keys | Should -Contain 'Count'
                $props.Keys | Should -Contain 'Tags'
            }

            It 'Maps the Ensure enum to string type with enum values' {
                $ensureProp = $resourceA.ManifestSchema.Embedded['properties']['Ensure']
                $ensureProp['type'] | Should -BeExactly 'string'
                $ensureProp['anyOf'][0]['enum'] | Should -Be @('Present', 'Absent')
                $ensureProp['anyOf'][1]['pattern'] | Should -BeExactly '^(?i:Present|Absent)$'
            }

            It 'Maps int property to integer type' {
                $resourceA.ManifestSchema.Embedded['properties']['Count']['type'] | Should -BeExactly 'integer'
            }

            It 'Maps string[] property to array type with string items' {
                $tagsProp = $resourceA.ManifestSchema.Embedded['properties']['Tags']
                $tagsProp['type'] | Should -BeExactly 'array'
                $tagsProp['items']['type'] | Should -BeExactly 'string'
            }

            It 'Has Key property Name as required' {
                $resourceA.ManifestSchema.Embedded['required'] | Should -Contain 'Name'
            }
        }

        Context 'ResourceB - setWhatIf capability and hashtable property' {

            BeforeAll {
                $resourceB = $results | Where-Object { $_.Type -eq 'MultiResource/ResourceB' }
            }

            It 'Detects get, set, test, and setWhatIf capabilities' {
                $resourceB.Capabilities | Should -Contain 'get'
                $resourceB.Capabilities | Should -Contain 'set'
                $resourceB.Capabilities | Should -Contain 'test'
                $resourceB.Capabilities | Should -Contain 'setWhatIf'
                $resourceB.Capabilities | Should -Not -Contain 'whatIf'
            }

            It 'Does not include delete or export capabilities' {
                $resourceB.Capabilities | Should -Not -Contain 'delete'
                $resourceB.Capabilities | Should -Not -Contain 'export'
            }

            It 'Maps hashtable property to object type' {
                $resourceB.ManifestSchema.Embedded['properties']['Settings']['type'] | Should -BeExactly 'object'
            }
        }
    }

    Context 'Standalone .ps1 file with a DSC resource' {

        BeforeAll {
            $ps1Path = Join-Path $fixturesPath 'StandaloneResource.ps1'
            $result = New-DscAdaptedResourceManifest -Path $ps1Path
        }

        It 'Returns a manifest object' {
            $result | Should -HaveCount 1
        }

        It 'Uses the file name as the module name' {
            $result.Type | Should -BeExactly 'StandaloneResource/StandaloneResource'
        }

        It 'Defaults version to 0.0.1 when no psd1 exists' {
            $result.Version | Should -BeExactly '0.0.1'
        }

        It 'Defaults author to empty string when no psd1 exists' {
            $result.Author | Should -BeExactly ''
        }

        It 'Sets path to the actual script file' {
            $result.Path | Should -BeExactly 'StandaloneResource.ps1'
        }
    }

    Context 'File with no DSC resources' {

        It 'Emits a warning and returns nothing' {
            $psm1Path = Join-Path $fixturesPath 'NoDscResource.psm1'
            $result = New-DscAdaptedResourceManifest -Path $psm1Path -WarningVariable warn -WarningAction SilentlyContinue
            $result | Should -BeNullOrEmpty
            $warn | Should -Not -BeNullOrEmpty
            $warn[0] | Should -BeLike '*No class-based DSC resources found*'
        }
    }

    Context 'ToJson serialization' {

        BeforeAll {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $manifest = New-DscAdaptedResourceManifest -Path $psd1
            $json = $manifest.ToJson()
            $parsed = $json | ConvertFrom-Json
        }

        It 'Produces valid JSON' {
            { $json | ConvertFrom-Json } | Should -Not -Throw
        }

        It 'Contains the $schema key' {
            $parsed.'$schema' | Should -BeExactly 'https://aka.ms/dsc/schemas/v3/bundled/resource/adapted/manifest.json'
        }

        It 'Contains the type key' {
            $parsed.type | Should -BeExactly 'SimpleResource/SimpleResource'
        }

        It 'Contains the kind key' {
            $parsed.kind | Should -BeExactly 'resource'
        }

        It 'Contains the version key' {
            $parsed.version | Should -BeExactly '1.0.0'
        }

        It 'Contains the requireAdapter key' {
            $parsed.requireAdapter | Should -BeExactly 'Microsoft.Adapter/PowerShell'
        }

        It 'Contains the JSON schema directly under schema' {
            $parsed.schema.PSObject.Properties.Name | Should -Not -Contain 'embedded'
            $parsed.schema.type | Should -BeExactly 'object'
            $parsed.schema.properties | Should -Not -BeNullOrEmpty
        }

        It 'Uses the canonical property names of the adapter' {
            $names = @($parsed.schema.properties.PSObject.Properties.Name)
            $names -ccontains 'name' | Should -BeTrue
            $names -ccontains 'Name' | Should -BeFalse
        }

        It 'Declares _inDesiredState and the output schema keywords' {
            $parsed.schema.properties._inDesiredState.type | Should -BeExactly 'boolean'
            $parsed.schema.'x-dsc-getRequired' | Should -Be @('name')
            $parsed.schema.'x-dsc-outputSchema'.properties.name.type | Should -BeExactly 'string'
        }
    }

    Context 'Pipeline input' {

        It 'Accepts Path from pipeline by value' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $result = $psd1 | New-DscAdaptedResourceManifest
            $result | Should -HaveCount 1
            $result.Type | Should -BeExactly 'SimpleResource/SimpleResource'
        }

        It 'Accepts multiple paths from pipeline' {
            $paths = @(
                (Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1')
                (Join-Path (Join-Path $fixturesPath 'MultiResource') 'MultiResource.psd1')
            )
            $results = $paths | New-DscAdaptedResourceManifest
            $results | Should -HaveCount 3  # 1 from Simple + 2 from Multi
        }

        It 'Accepts FileInfo objects from Get-ChildItem via pipeline' {
            $results = Get-ChildItem -Path $fixturesPath -Filter '*.psd1' -Recurse | New-DscAdaptedResourceManifest
            $results | Should -HaveCount 10
        }
    }

    Context 'Input via .psm1 path resolves co-located .psd1' {

        It 'Uses psd1 metadata when psm1 is provided and psd1 exists' {
            $psm1Path = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psm1'
            $result = New-DscAdaptedResourceManifest -Path $psm1Path
            $result.Version | Should -BeExactly '1.0.0'
            $result.Author | Should -BeExactly 'Microsoft'
        }
    }

    Context 'Parameter validation' {

        It 'Throws when path does not exist' {
            { New-DscAdaptedResourceManifest -Path 'C:\NonExistent\Fake.psd1' } | Should -Throw '*does not exist*'
        }

        It 'Throws when path has an unsupported extension' {
            $txtFile = Join-Path $TestDrive 'test.txt'
            Set-Content -Path $txtFile -Value 'not a ps file'
            { New-DscAdaptedResourceManifest -Path $txtFile } | Should -Throw '*must be a .ps1, .psm1, or .psd1 file*'
        }

        It 'Is a mandatory parameter' {
            (Get-Command New-DscAdaptedResourceManifest).Parameters['Path'].Attributes |
                Where-Object { $_ -is [System.Management.Automation.ParameterAttribute] } |
                ForEach-Object { $_.Mandatory | Should -BeTrue }
        }
    }

    Context 'Schema additionalProperties' {

        It 'Sets additionalProperties to false' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $result = New-DscAdaptedResourceManifest -Path $psd1
            $result.ManifestSchema.Embedded['additionalProperties'] | Should -BeFalse
        }
    }

    Context 'Version parameter' {

        It 'Overrides version from psd1 when -Version is specified' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $result = New-DscAdaptedResourceManifest -Path $psd1 -Version '3.0.0'
            $result.Version | Should -BeExactly '3.0.0'
        }

        It 'Overrides version for standalone ps1 when -Version is specified' {
            $ps1Path = Join-Path $fixturesPath 'StandaloneResource.ps1'
            $result = New-DscAdaptedResourceManifest -Path $ps1Path -Version '2.1.0'
            $result.Version | Should -BeExactly '2.1.0'
        }

        It 'Accepts a pre-release semantic version' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $result = New-DscAdaptedResourceManifest -Path $psd1 -Version '1.0.0-preview.1'
            $result.Version | Should -BeExactly '1.0.0-preview.1'
        }

        It 'Falls back to module version when -Version is not specified' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            $result = New-DscAdaptedResourceManifest -Path $psd1
            $result.Version | Should -BeExactly '1.0.0'
        }

        It 'Throws when -Version is not a valid semantic version' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            { New-DscAdaptedResourceManifest -Path $psd1 -Version 'not-a-version' } | Should -Throw '*not a valid semantic version*'
        }

        It 'Throws when -Version uses a date-style version' {
            $psd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
            { New-DscAdaptedResourceManifest -Path $psd1 -Version '2026.05.08' } | Should -Throw '*not a valid semantic version*'
        }
    }

    Context 'Module with fully qualified types, complex types and Description attributes' {

        BeforeAll {
            $psd1 = Join-Path (Join-Path $fixturesPath 'TypedResource') 'TypedResource.psd1'
            $result = New-DscAdaptedResourceManifest -Path $psd1 -WarningVariable typedWarnings -WarningAction SilentlyContinue
            $properties = $result.ManifestSchema.Embedded['properties']
            $definitions = $result.ManifestSchema.Embedded['$defs']
        }

        It 'Returns exactly one manifest object' {
            $result | Should -HaveCount 1
        }

        It 'Truncates a four-part module version to Major.Minor.Build' {
            $result.Version | Should -BeExactly '1.2.3'
        }

        It 'Maps System.Boolean to boolean' {
            $properties['Enabled']['type'] | Should -BeExactly 'boolean'
        }

        It 'Maps System.Int32 and System.UInt16 to integer' {
            $properties['Count']['type'] | Should -BeExactly 'integer'
            $properties['Port']['type'] | Should -BeExactly 'integer'
        }

        It 'Unwraps Nullable types' {
            $properties['Optional']['type'] | Should -BeExactly 'boolean'
            $properties['Limit']['type'] | Should -BeExactly 'integer'
        }

        It 'Maps System.Collections.Hashtable to object' {
            $properties['Settings']['type'] | Should -BeExactly 'object'
        }

        It 'Maps System.DateTime to a date-time string' {
            $properties['Expires']['type'] | Should -BeExactly 'string'
            $properties['Expires']['format'] | Should -BeExactly 'date-time'
        }

        It 'Maps a .NET enum to a string enum' {
            $properties['Day']['type'] | Should -BeExactly 'string'
            $properties['Day']['anyOf'][0]['enum'] | Should -Contain 'Monday'
            $properties['Day']['anyOf'][1]['pattern'] | Should -BeLike '^(?i:Sunday|Monday|*)$'
        }

        It 'Converts a ValidateSet on a numeric property to a typed enum' {
            $properties['KeySize']['type'] | Should -BeExactly 'integer'
            $properties['KeySize']['enum'] | Should -Be @(1024, 2048)
        }

        It 'Puts a ValidateSet on an array property under items' {
            $properties['Protocols']['type'] | Should -BeExactly 'array'
            $properties['Protocols'].Contains('enum') | Should -BeFalse
            $properties['Protocols']['items']['type'] | Should -BeExactly 'string'
            $properties['Protocols']['items']['anyOf'][0]['enum'] | Should -Be @('Http', 'Https')
        }

        It 'References a shared definition for a complex property' {
            $properties['Primary']['$ref'] | Should -BeExactly '#/$defs/Segment'
            $properties['Primary'].Contains('type') | Should -BeFalse
        }

        It 'References the definition under items for an array of a complex type' {
            $properties['Segments']['type'] | Should -BeExactly 'array'
            $properties['Segments']['items']['$ref'] | Should -BeExactly '#/$defs/Segment'
        }

        It 'Emits nested and self-referencing definitions once' {
            $definitions.Keys | Should -Contain 'Segment'
            $definitions.Keys | Should -Contain 'Cors'
            $definitions['Segment']['type'] | Should -BeExactly 'object'
            $definitions['Segment']['additionalProperties'] | Should -BeFalse
            $definitions['Segment']['properties']['Cors']['$ref'] | Should -BeExactly '#/$defs/Cors'
            $definitions['Segment']['properties']['Children']['items']['$ref'] | Should -BeExactly '#/$defs/Segment'
            $definitions['Cors']['properties']['AllowCredentials']['type'] | Should -BeExactly 'boolean'
        }

        It 'Describes a class without DscProperty members by its public instance properties' {
            $plain = $definitions['PlainSettings']['properties']
            $plain.Keys | Should -Contain 'Region'
            $plain.Keys | Should -Contain 'Retries'
            $plain.Keys | Should -Not -Contain 'Internal'
            $plain.Keys | Should -Not -Contain 'Shared'
            $plain['Retries']['type'] | Should -BeExactly 'integer'
        }

        It 'Emits definitions without a required list' {
            $definitions['Segment'].Contains('required') | Should -BeFalse
        }

        It 'Emits PSCredential as a shared definition' {
            $properties['Credential']['$ref'] | Should -BeExactly '#/$defs/PSCredential'
            $definitions['PSCredential']['type'] | Should -BeExactly 'object'
            $definitions['PSCredential']['properties']['username']['type'] | Should -BeExactly 'string'
            $definitions['PSCredential']['properties']['password']['type'] | Should -BeExactly 'string'
        }

        It 'Sorts the definitions by name' {
            @($definitions.Keys) | Should -Be @($definitions.Keys | Sort-Object)
        }

        It 'Uses Description attributes for property descriptions' {
            $properties['Name']['description'] | Should -BeExactly 'The unique name of the resource.'
        }

        It 'Uses Description attributes inside definitions' {
            $definitions['Segment']['properties']['Name']['description'] | Should -BeExactly 'The segment name.'
        }

        It 'Does not warn about missing comment-based help when Description attributes are present' {
            @($typedWarnings | Where-Object { $_ -like 'No comment-based help*' }) | Should -BeNullOrEmpty
        }

        It 'Does not advertise export for an instance Export() method' {
            $result.Capabilities | Should -Contain 'get'
            $result.Capabilities | Should -Contain 'set'
            $result.Capabilities | Should -Contain 'test'
            $result.Capabilities | Should -Not -Contain 'export'
        }

        It 'Marks a NotConfigurable property as readOnly' {
            $properties['State']['readOnly'] | Should -BeTrue
        }

        It 'Serializes the definitions to JSON' {
            $parsed = $result.ToJson() | ConvertFrom-Json
            $parsed.schema.'$defs'.Segment.properties.Children.items.'$ref' | Should -BeExactly '#/$defs/Segment'
        }
    }

    Context 'ModuleManifestPath parameter' {

        BeforeAll {
            $typedPsm1 = Join-Path (Join-Path $fixturesPath 'TypedResource') 'TypedResource.psm1'
            $simplePsd1 = Join-Path (Join-Path $fixturesPath 'SimpleResource') 'SimpleResource.psd1'
        }

        It 'Takes the module metadata from the given manifest while parsing the classes from Path' {
            $result = New-DscAdaptedResourceManifest -Path $typedPsm1 -ModuleManifestPath $simplePsd1
            $result.Type | Should -BeExactly 'SimpleResource/TypedResource'
            $result.Path | Should -BeExactly 'SimpleResource.psd1'
            $result.Version | Should -BeExactly '1.0.0'
            $result.Author | Should -BeExactly 'Microsoft'
            $result.Description | Should -BeExactly 'A simple DSC resource for testing.'
            $result.ManifestSchema.Embedded['title'] | Should -BeExactly 'SimpleResource/TypedResource'
        }

        It 'Applies the manifest to every file piped in' {
            $paths = @(
                $typedPsm1
                (Join-Path $fixturesPath 'StandaloneResource.ps1')
            )
            $results = @($paths | New-DscAdaptedResourceManifest -ModuleManifestPath $simplePsd1)
            $results | Should -HaveCount 2
            $results.Type | Should -Contain 'SimpleResource/TypedResource'
            $results.Type | Should -Contain 'SimpleResource/StandaloneResource'
            $results.Path | Should -Be @('SimpleResource.psd1', 'SimpleResource.psd1')
        }

        It 'Lets -Version override the manifest version' {
            $result = New-DscAdaptedResourceManifest -Path $typedPsm1 -ModuleManifestPath $simplePsd1 -Version '9.9.9'
            $result.Version | Should -BeExactly '9.9.9'
        }

        It 'Throws when the module manifest does not exist' {
            { New-DscAdaptedResourceManifest -Path $typedPsm1 -ModuleManifestPath 'C:\NonExistent\Fake.psd1' } | Should -Throw '*does not exist*'
        }

        It 'Throws when the module manifest is not a .psd1 file' {
            { New-DscAdaptedResourceManifest -Path $typedPsm1 -ModuleManifestPath $typedPsm1 } | Should -Throw '*must be a .psd1 file*'
        }
    }

    Context 'Module with validation attributes, secrets, default values and null' {

        BeforeAll {
            $psm1 = Join-Path (Join-Path $fixturesPath 'ValidationResource') 'ValidationResource.psm1'
            $manifests = @(New-DscAdaptedResourceManifest -Path $psm1 -WarningAction SilentlyContinue)
            $exporting = $manifests | Where-Object { $_.Type -like '*/ValidationResource' }
            $exact = $manifests | Where-Object { $_.Type -like '*/ExactResource' }
            $properties = $exporting.ManifestSchema.Embedded['properties']
            $definitions = $exporting.ManifestSchema.Embedded['$defs']
            $exactProperties = $exact.ManifestSchema.Embedded['properties']
            $exactDefinitions = $exact.ManifestSchema.Embedded['$defs']
        }

        It 'Returns a manifest for both resources' {
            $manifests | Should -HaveCount 2
            $exporting.Capabilities | Should -Contain 'export'
            $exact.Capabilities | Should -Not -Contain 'export'
        }

        It 'Emits the bounds of an integer type' {
            $properties['level']['minimum'] | Should -Be 0
            $properties['level']['maximum'] | Should -Be 255
            $properties['quota']['maximum'] | Should -Be ([uint64]::MaxValue)
        }

        It 'Emits a ValidateRange on a mandatory property as it is' {
            $properties['port']['minimum'] | Should -Be 1
            $properties['port']['maximum'] | Should -Be 65535
        }

        It 'Emits a ValidateLength' {
            $properties['name']['minLength'] | Should -Be 1
            $properties['name']['maxLength'] | Should -Be 64
            $properties['code']['maxLength'] | Should -Be 10
            $properties['code']['anyOf'][0]['minLength'] | Should -Be 3
        }

        It 'Emits a ValidateCount on the array and the other attributes on its items' {
            $properties['tags']['minItems'] | Should -Be 1
            $properties['tags']['maxItems'] | Should -Be 5
            $properties['tags']['items']['maxLength'] | Should -Be 20
            $properties['ports']['items']['minimum'] | Should -Be 1
            $properties['ports']['items']['maximum'] | Should -Be 100
        }

        It 'Emits a char as a string of one character' {
            $properties['drive']['minLength'] | Should -Be 1
            $properties['drive']['maxLength'] | Should -Be 1
        }

        It 'Emits no bounds for a decimal' {
            $properties['amount'].Contains('minimum') | Should -BeFalse
        }

        It 'Marks secrets as writeOnly in the schema and in the output schema' {
            $outputProperties = $exporting.ManifestSchema.Embedded['x-dsc-outputSchema']['properties']

            foreach ($name in 'secret', 'credential', 'credentials', 'token')
            {
                $properties[$name]['writeOnly'] | Should -BeTrue -Because $name
                $outputProperties[$name]['writeOnly'] | Should -BeTrue -Because $name
            }

            $properties['name'].Contains('writeOnly') | Should -BeFalse
        }

        It 'Emits the default value of <Name>' -ForEach @(
            @{ Name = 'ensure'; Expected = 'Present' }
            @{ Name = 'retries'; Expected = 3 }
            @{ Name = 'enabled'; Expected = $true }
            @{ Name = 'factor'; Expected = 1.5 }
            @{ Name = 'protocol'; Expected = 'Https' }
            @{ Name = 'scopes'; Expected = @('user', 'machine') }
        ) {
            $properties[$Name]['default'] | Should -Be $Expected
        }

        It 'Emits no default value for <Name>' -ForEach @(
            @{ Name = 'name' }
            @{ Name = 'stamp' }
            @{ Name = 'mismatch' }
            @{ Name = 'token' }
            @{ Name = 'status' }
        ) {
            $properties[$Name].Contains('default') | Should -BeFalse
        }

        It 'Accepts null for a property with AllowNull' {
            $properties['comment']['type'] | Should -Be @('string', 'null')
            $properties['owners']['type'] | Should -Be @('array', 'null')
            $properties['schedule']['anyOf'][2]['type'] | Should -BeExactly 'null'
            $properties['primary']['anyOf'][1]['type'] | Should -BeExactly 'null'
        }

        It 'Accepts null for a mandatory nullable property but not for an optional one' {
            $properties['limit']['type'] | Should -Be @('integer', 'null')
            $properties['burst']['type'] | Should -BeExactly 'integer'
        }

        It 'Accepts a null item in an array of a nullable type' {
            $properties['thresholds']['items']['type'] | Should -Be @('integer', 'null')
        }

        It 'Does not accept null for an enum' {
            $properties['protocol']['type'] | Should -BeExactly 'string'
        }

        It 'Does not accept null for a property that does not declare it' {
            $properties['ensure']['type'] | Should -BeExactly 'string'
        }

        It 'Accepts the value of a property that was not set when the resource can export' {
            $properties['ratio']['minimum'] | Should -Be 0
            $properties['ratio']['maximum'] | Should -Be 1.5
            $properties['retries']['minimum'] | Should -Be 0
            $properties['retries']['type'] | Should -Be @('integer', 'null')
            $properties['tier']['enum'] | Should -Be @(1, 2, 3, 0)
            $definitions['Endpoint']['properties']['HostName']['type'] | Should -Be @('string', 'null')
            $definitions['Endpoint']['properties']['Port']['minimum'] | Should -Be 0
            $definitions['Endpoint']['properties']['Protocol']['type'] | Should -Be @('string', 'integer', 'null')
        }

        It 'Keeps the schema exact when the resource cannot export' {
            $exactProperties['port']['minimum'] | Should -Be 1
            $exactProperties['code']['type'] | Should -BeExactly 'string'
            $exactProperties['tier']['enum'] | Should -Be @(1, 2, 3)
            $exactDefinitions['Endpoint']['properties']['HostName']['type'] | Should -BeExactly 'string'
            $exactDefinitions['Endpoint']['properties']['Port']['minimum'] | Should -Be 1
            $exactDefinitions['Endpoint']['properties']['Protocol']['type'] | Should -BeExactly 'string'
        }

        It 'Serializes the largest bound as a whole number' {
            $exporting.ToJson() | Should -Match '"maximum":\s*18446744073709551615[,\s}]'
        }

        It 'Imports the serialized manifest with the same keywords' {
            $file = Join-Path $TestDrive 'ValidationResource.dsc.adaptedResource.json'
            Set-Content -Path $file -Value $exporting.ToJson() -Encoding utf8
            $imported = Import-DscAdaptedResourceManifest -Path $file
            $importedProperties = $imported.ManifestSchema.Embedded['properties']

            $importedProperties['port']['minimum'] | Should -Be 1
            $importedProperties['secret']['writeOnly'] | Should -BeTrue
            $importedProperties['ensure']['default'] | Should -BeExactly 'Present'
            $imported.ToJson() | Should -Match '"maximum":\s*18446744073709551615[,\s}]'
        }
    }
}
