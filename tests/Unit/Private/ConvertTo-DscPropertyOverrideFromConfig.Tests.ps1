# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
	$script:dscModuleName = 'DscResource.Authoring'

	Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
	Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-DscPropertyOverrideFromConfig' {

	It 'Converts configuration hashtables to property override objects' {
		InModuleScope 'DscResource.Authoring' {
			$overrideConfig = @(
				@{
					Name        = 'Status'
					Description = 'The status description.'
					Title       = 'Status title'
					JsonSchema  = @{ enum = @('Enabled', 'Disabled') }
					RemoveKeys  = @('type')
					Required    = $true
				}
			)

			$result = ConvertTo-DscPropertyOverrideFromConfig -OverrideConfig $overrideConfig

			$result | Should -HaveCount 1
			$result[0].Name | Should -BeExactly 'Status'
			$result[0].Description | Should -BeExactly 'The status description.'
			$result[0].Title | Should -BeExactly 'Status title'
			$result[0].JsonSchema['enum'] | Should -Contain 'Enabled'
			$result[0].RemoveKeys | Should -Contain 'type'
			$result[0].Required | Should -BeTrue
		}
	}

	It 'Skips entries with missing names' {
		InModuleScope 'DscResource.Authoring' {
			$overrideConfig = @(
				@{ Description = 'No name.' }
				@{ Name = '' }
				@{ Name = 'Valid' }
			)

			$result = ConvertTo-DscPropertyOverrideFromConfig -OverrideConfig $overrideConfig -WarningVariable warnings

			$result | Should -HaveCount 1
			$result[0].Name | Should -BeExactly 'Valid'
			$warnings | Should -HaveCount 2
		}
	}
}
