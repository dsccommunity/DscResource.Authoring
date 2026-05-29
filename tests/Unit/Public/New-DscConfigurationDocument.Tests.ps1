# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'New-DscConfigurationDocument' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force
    }

    Context 'When creating a document from resources' {

        BeforeAll {
            $resource = [Microsoft.DSC.Resource]::new()
            $resource.Name = 'Example resource'
            $resource.Type = 'Test.Company/Tool'
            $resource.Properties = @{ name = 'example' }

            $configuration = New-DscConfigurationDocument -Resource $resource
        }

        It 'Returns a Microsoft.DSC.Configuration object' {
            $configuration | Should -BeOfType ([Microsoft.DSC.Configuration])
        }

        It 'Adds supplied resources to the configuration document' {
            $configuration.Resources | Should -HaveCount 1
            $configuration.Resources[0].Name | Should -BeExactly 'Example resource'
            $configuration.Resources[0].Type | Should -BeExactly 'Test.Company/Tool'
        }

        It 'Sets the default configuration document schema' {
            $configuration.Schema | Should -BeExactly 'https://aka.ms/dsc/schemas/v3/bundled/config/document.json'
        }
    }

    Context 'When resources are provided from the pipeline' {

        BeforeAll {
            $firstResource = [Microsoft.DSC.Resource]::new()
            $firstResource.Name = 'First'
            $firstResource.Type = 'Test.Company/Tool'

            $secondResource = [Microsoft.DSC.Resource]::new()
            $secondResource.Name = 'Second'
            $secondResource.Type = 'Test.Company/Tool'

            $configuration = $firstResource, $secondResource | New-DscConfigurationDocument
        }

        It 'Collects every resource from the pipeline' {
            $configuration.Resources | Should -HaveCount 2
            $configuration.Resources[0].Name | Should -BeExactly 'First'
            $configuration.Resources[1].Name | Should -BeExactly 'Second'
        }
    }

    Context 'When optional document data is supplied' {

        BeforeAll {
            $resource = [Microsoft.DSC.Resource]::new()
            $resource.Name = 'Example resource'
            $resource.Type = 'Test.Company/Tool'

            $directive = [Microsoft.DSC.Directives]::new()
            $directive.SecurityContext = 'Elevated'

            $configuration = New-DscConfigurationDocument `
                -Resource $resource `
                -Parameter @{ serviceName = @{ type = 'string'; defaultValue = 'sshd' } } `
                -Variable @{ serviceDisplayName = "[concat(parameters('serviceName'), ' service')]" } `
                -Directive $directive `
                -Metadata @{ owner = 'DSC' }
        }

        It 'Stores configuration parameters' {
            $configuration.Parameters['serviceName']['type'] | Should -BeExactly 'string'
        }

        It 'Stores configuration variables' {
            $configuration.Variables['serviceDisplayName'] | Should -BeExactly "[concat(parameters('serviceName'), ' service')]"
        }

        It 'Stores configuration directives' {
            $configuration.Directives.SecurityContext | Should -BeExactly 'Elevated'
        }

        It 'Stores metadata' {
            $configuration.Metadata['owner'] | Should -BeExactly 'DSC'
        }
    }
}