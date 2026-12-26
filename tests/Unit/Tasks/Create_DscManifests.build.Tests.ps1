# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'Manifest build tasks' {

    BeforeAll {
        Import-Module -Name 'DscResource.Authoring' -Force
        Import-Module -Name 'InvokeBuild'

        $fixturesPath = Join-Path (Join-Path $PSScriptRoot '..') 'Fixtures'
        $builtModuleBase = Join-Path $TestDrive 'MultiResource'

        Copy-Item -Path (Join-Path $fixturesPath 'MultiResource') -Destination $builtModuleBase -Recurse

        # Replaces the Sampler script that the tasks dot-source to get the paths of the built module.
        $setTaskVariablePath = Join-Path $TestDrive 'Set-SamplerTaskVariable.ps1'
        Set-Content -Path $setTaskVariablePath -Value @"
`$BuiltModuleBase = '$builtModuleBase'
`$BuiltModuleManifest = '$(Join-Path $builtModuleBase 'MultiResource.psd1')'
"@
        Set-Alias -Name 'Set-SamplerTaskVariable' -Value $setTaskVariablePath
    }

    Context 'When running <TaskName>' -ForEach @(
        @{
            TaskName      = 'Create_DscAdaptedResourceManifests'
            ExpectedFiles = @(
                'MultiResource.ResourceA.dsc.adaptedResource.json'
                'MultiResource.ResourceB.dsc.adaptedResource.json'
            )
        }
        @{
            TaskName      = 'Create_DscResourceManifestsList'
            ExpectedFiles = @('MultiResource.dsc.manifests.json')
        }
    ) {

        BeforeAll {
            $taskFile = (Get-Alias -Name "Task.$TaskName").Definition

            Invoke-Build -Task $TaskName -File $taskFile -ProjectName 'MultiResource' -BuildInfo @{} | Out-Null
        }

        It 'Creates <_> as valid JSON' -ForEach $ExpectedFiles {
            $path = Join-Path $builtModuleBase $_

            $path | Should -Exist
            { Get-Content -Path $path -Raw | ConvertFrom-Json -ErrorAction Stop } | Should -Not -Throw
        }

        It 'Ends <_> with exactly one newline' -ForEach $ExpectedFiles {
            $content = [System.IO.File]::ReadAllText((Join-Path $builtModuleBase $_))

            $content | Should -Match '\}\r?\n\z'
        }

        It 'Writes <_> without a byte order mark' -ForEach $ExpectedFiles {
            $bytes = [System.IO.File]::ReadAllBytes((Join-Path $builtModuleBase $_))

            $bytes[0] | Should -Be ([System.Byte][System.Char] '{')
        }
    }
}
