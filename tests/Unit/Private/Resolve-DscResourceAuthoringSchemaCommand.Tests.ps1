# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'Resolve-DscResourceAuthoringSchemaCommand' {

    It 'Returns null when a manifest does not define a schema command' {
        InModuleScope 'DscResource.Authoring' {
            $manifest = [ordered]@{
                type   = 'Test.Schema/Embedded'
                schema = [ordered]@{
                    embedded = [ordered]@{
                        type       = 'object'
                        properties = [ordered]@{}
                    }
                }
            }

            Resolve-DscResourceAuthoringSchemaCommand -Manifest $manifest |
                Should -BeNullOrEmpty
        }
    }

    It 'Runs a schema command and returns the parsed JSON schema' {
        InModuleScope 'DscResource.Authoring' {
            $powerShellExecutable = (Get-Process -Id $PID).Path
            $schemaCommand = @'
$schema = [ordered]@{
    type = 'object'
    properties = [ordered]@{
        keyPath = [ordered]@{ type = 'string' }
        _exist = [ordered]@{ type = 'boolean' }
    }
}
$schema | ConvertTo-Json -Depth 10 -Compress
'@

            $manifest = [ordered]@{
                type   = 'Test.Schema/Command'
                schema = [ordered]@{
                    command = [ordered]@{
                        executable = $powerShellExecutable
                        args       = @('-NoLogo', '-NoProfile', '-NonInteractive', '-Command', $schemaCommand)
                    }
                }
            }

            $result = Resolve-DscResourceAuthoringSchemaCommand -Manifest $manifest

            $result['type'] | Should -BeExactly 'object'
            $result['properties'].Keys | Should -Contain 'keyPath'
            $result['properties'].Keys | Should -Contain '_exist'
        }
    }

    It 'Returns null when a schema command fails' {
        InModuleScope 'DscResource.Authoring' {
            $powerShellExecutable = (Get-Process -Id $PID).Path
            $schemaCommand = @'
[Console]::Error.WriteLine('expected schema failure')
exit 12
'@

            $manifest = [ordered]@{
                type   = 'Test.Schema/Failure'
                schema = [ordered]@{
                    command = [ordered]@{
                        executable = $powerShellExecutable
                        args       = @('-NoLogo', '-NoProfile', '-NonInteractive', '-Command', $schemaCommand)
                    }
                }
            }

            Resolve-DscResourceAuthoringSchemaCommand -Manifest $manifest |
                Should -BeNullOrEmpty
        }
    }
}