## Contents

1. <a href="#overview">Overview</a>
1. <a href="#prerequisites">Prerequisites</a>
1. <a href="#metadata">Load resource metadata</a>
1. <a href="#dsc-executable">Discover resources with dsc.exe</a>
1. <a href="#schema-commands">Resolve command-backed schemas</a>
1. <a href="#functions">Author with generated resource functions</a>
1. <a href="#types">Author with generated .NET types</a>
1. <a href="#expressions">Use DSC expressions</a>
1. <a href="#variables">Use configuration variables</a>
1. <a href="#adapter-cache">Use existing PowerShell adapter cache metadata</a>
1. <a href="#export">Export a configuration document</a>
1. <a href="#commands">Command quick reference</a>

<a name="overview" />

## Overview

`DscResource.Authoring` can help authors create Microsoft DSC configuration
documents from PowerShell. This authoring experience focuses on command-based
DSC resources first. It reads resource manifests and uses their JSON schemas to
generate:

- .NET property types under the `DSC.*` namespace.
- PowerShell resource functions named from the DSC resource type.
- `Microsoft.DSC.Resource` objects for configuration documents.
- `Microsoft.DSC.Configuration` objects that can be exported as DSC documents.

The default resource metadata import path is file-based. It reads
`.dsc.resource.json`, `.dsc.adaptedResource.json`, `.dsc.manifests.json`, and
existing adapter cache files. If a command-based resource defines its schema with
`schema.command`, you can opt in to running that resource's schema command with
`-ResolveSchemaCommand`. You can also opt in to asking `dsc.exe` for discovered
resource metadata with `-UseDscExecutable`.

<a name="prerequisites" />

## Prerequisites

- PowerShell 7 is recommended for authoring configuration documents.
- A built or imported `DscResource.Authoring` module.
- One or more command-based or adapted DSC resource manifests with embedded
    schemas, schema commands that can be resolved locally, or `dsc.exe`
    available on `$env:PATH` for executable-backed discovery.

Import the module:

```powershell
Import-Module DscResource.Authoring
```

For local repository development, import the built module from the output folder:

```powershell
Import-Module ./output/module/DscResource.Authoring/DscResource.Authoring.psd1
```

<a name="metadata" />

## Load resource metadata

Use `Import-DscResourceAuthoringMetadata` when you want to inspect resource
metadata before registering authoring types:

```powershell
$metadata = Import-DscResourceAuthoringMetadata -Path ./resources -Recurse
$metadata | Format-Table Type, Kind, Version, RequireAdapter
```

The path-based import reads standalone command resource manifests, standalone
adapted resource manifests, and manifest-list files containing `resources` or
`adaptedResources` arrays.

Use `Import-DscAuthoringResource` when you want to load metadata and immediately
register generated .NET types and resource functions:

```powershell
$registration = Import-DscAuthoringResource -Path ./resources -Recurse -PassThru
$registration | Format-Table Type, TypeName, FunctionName
```

For a resource type named `Test.Company/Tool`, the command registers:

- A .NET type named `DSC.Test.Company.Tool`.
- A PowerShell function named `Test.Company.Tool`.

The command name is intentionally `Import-DscAuthoringResource` to avoid
conflicting with the `Import-DscResource` keyword from PSDesiredStateConfiguration.

<a name="dsc-executable" />

## Discover resources with dsc.exe

Use `-UseDscExecutable` when you want DSC itself to discover resources. This path
calls `dsc resource list` and normalizes the returned metadata into the same
shape used by manifest and adapter-cache imports. The module uses schema data
returned by `dsc resource list` when available and does not make additional
per-resource `dsc resource schema` calls during discovery.

```powershell
$metadata = Import-DscResourceAuthoringMetadata `
    -UseDscExecutable `
    -ResourceType 'Microsoft/OSInfo'
```

Register generated functions directly from `dsc.exe` discovery:

```powershell
Import-DscAuthoringResource -UseDscExecutable -ResourceType 'Microsoft/OSInfo'
```

You can pass an explicit executable path or command name when `dsc` is not on
`$env:PATH`:

```powershell
Import-DscAuthoringResource `
    -UseDscExecutable `
    -DscExecutablePath 'C:\Tools\dsc\dsc.exe'
```

Adapter-backed resources can be filtered through DSC discovery. The returned
metadata preserves the resource's `requireAdapter` value, so generated resource
functions emit resource instances with the adapter directive already set.

```powershell
Import-DscAuthoringResource `
    -UseDscExecutable `
    -Adapter 'Microsoft.Adapter/PowerShell'
```

This mode invokes `dsc.exe` during discovery. Use the file-based `-Path`,
`-IncludeAdapterCache`, or `-AdapterCachePath` modes when you want metadata
loading to avoid external process execution.

<a name="schema-commands" />

## Resolve command-backed schemas

Some command-based resources do not embed their JSON schema in the manifest.
Instead, the manifest contains a `schema.command` entry that tells DSC how to ask
the resource executable for its schema. The Registry resources in the DSC
repository are an example of this pattern.

By default, `DscResource.Authoring` does not run those commands. This keeps the
normal path-based metadata import file-based and avoids unexpected external
calls:

```powershell
Import-DscAuthoringResource -Path ./resources -Recurse
```

When you want generated functions and generated .NET types to include properties
from command-backed schemas, opt in with `-ResolveSchemaCommand`:

```powershell
Import-DscAuthoringResource -Path ./resources -Recurse -ResolveSchemaCommand

$resource = Microsoft.Windows.Registry `
    -InstanceName 'Configure registry value' `
    -keyPath 'HKCU\Software\Example' `
    -valueName 'Enabled' `
    -_exist $true
```

`-ResolveSchemaCommand` invokes the resource executable named in the manifest's
schema command. The executable must be available from the current environment,
such as from the repository build output or from `$env:PATH`. To have DSC resolve
discovered schemas instead, use `-UseDscExecutable`.

Tab completion depends on the schema information that was loaded. If a resource
only has `schema.command` and you do not specify `-ResolveSchemaCommand`, the
generated resource function can be registered, but PowerShell cannot complete the
resource-specific property parameters because the module has not loaded those
property names. After resolving the schema command, parameters such as `-keyPath`,
`-valueName`, and `-_exist` can be exposed by the generated function.

<a name="functions" />

## Author with generated resource functions

Generated resource functions are the quickest way to create resource instances.
Each schema property becomes a function parameter. The function emits a
`Microsoft.DSC.Resource` object.

```powershell
Import-DscAuthoringResource -Path ./resources -Recurse

$resource = Test.Company.Tool `
    -InstanceName 'Configure example tool' `
    -name 'example' `
    -enabled $true
```

The generated resource object can be placed directly in a configuration document:

```powershell
$configuration = New-DscConfigurationDocument -Resource $resource
```

You can also create many resources with normal PowerShell pipeline patterns:

```powershell
$tools = @(
    @{ name = 'alpha'; enabled = $true }
    @{ name = 'beta';  enabled = $false }
)

$resources = $tools | Test.Company.Tool
$configuration = $resources | New-DscConfigurationDocument
```

<a name="types" />

## Author with generated .NET types

Generated .NET types support a type-first authoring style. Use the generated
type for resource properties and create `Microsoft.DSC.Resource` objects
directly:

```powershell
Import-DscAuthoringResource -Path ./resources -Recurse

$properties = [DSC.Test.Company.Tool]@{
    name    = 'example'
    enabled = $true
}

$resource = [Microsoft.DSC.Resource]@{
    Name       = 'Configure example tool'
    Type       = 'Test.Company/Tool'
    Properties = $properties
}

$configuration = [Microsoft.DSC.Configuration]@{
    Resources = @($resource)
}
```

The function style and the type-first style produce the same resource object
shape, so authors can mix both approaches in the same script.

<a name="expressions" />

## Use DSC expressions

Use `New-DscExpression` to build DSC expression strings from a constrained
PowerShell script block. Call DSC or ARM-compatible functions with
`Invoke-DscFunction`. The `+` operator is translated to `concat()`.

```powershell
$system32 = New-DscExpression -ScriptBlock {
    (Invoke-DscFunction -Name systemRoot) + '\System32'
}
```

The resulting expression value is:

```text
[concat(systemRoot(), '\System32')]
```

Use the expression as a resource property value:

```powershell
$resource = Test.Company.Tool `
    -InstanceName 'Configure example tool' `
    -name 'example' `
    -path $system32
```

Variables in expression script blocks are converted to DSC parameter references:

```powershell
New-DscExpression -ScriptBlock { $installRoot }
```

The resulting expression value is:

```text
[parameters('installRoot')]
```

<a name="variables" />

## Use configuration variables

Use the `-Variable` parameter on `New-DscConfigurationDocument` to include
document-level DSC variables. Variables can be scalar values, nested hashtables,
arrays, or DSC expression strings.

```powershell
$parameter = @{
    myParameter = @{
        type         = 'string'
        defaultValue = "[concat('world','!')]"
    }
}

$variable = @{
    myOutput = "[concat('Hello ', parameters('myParameter'))]"
    myObject = @{
        test = 'baz'
    }
}

$resource = Microsoft.DSC.Debug.Echo `
    -InstanceName 'test' `
    -output "[concat('myOutput is: ', variables('myOutput'), ', myObject is: ', variables('myObject').test)]"

$configuration = New-DscConfigurationDocument `
    -Resource $resource `
    -Parameter $parameter `
    -Variable $variable
```

When exported, the configuration document contains a top-level `variables` block:

```yaml
variables:
  myOutput: "[concat('Hello ', parameters('myParameter'))]"
  myObject:
    test: baz
```

<a name="adapter-cache" />

## Use existing PowerShell adapter cache metadata

PowerShell adapted resources can be loaded from `.dsc.adaptedResource.json`
files, from manifest lists containing `adaptedResources`, from existing adapter
cache files, or through `dsc.exe` discovery. The adapter cache mode only reads
cache files that already exist; it does not invoke `dsc.exe` or refresh missing
caches.

Known cache locations are:

| Adapter                               | Platform       | Path                                            |
|---------------------------------------|----------------|-------------------------------------------------|
| `Microsoft.Adapter/PowerShell`        | Windows        | `%LOCALAPPDATA%\dsc\PSAdapterCache.json`        |
| `Microsoft.Adapter/PowerShell`        | Linux or macOS | `$HOME/.dsc/PSAdapterCache.json`                |
| `Microsoft.Adapter/WindowsPowerShell` | Windows        | `%LOCALAPPDATA%\dsc\WindowsPSAdapterCache.json` |

Load existing adapter cache metadata:

```powershell
Import-DscAuthoringResource -IncludeAdapterCache
```

Or specify a cache file explicitly:

```powershell
Import-DscAuthoringResource -AdapterCachePath "$env:LOCALAPPDATA\dsc\PSAdapterCache.json"
```

Adapter-backed resources include a `requireAdapter` directive automatically when
the generated function creates a resource instance.

<a name="export" />

## Export a configuration document

Use `Export-DscConfigurationDocument` to serialize a configuration document or a
stream of resources. The command writes JSON, which is valid YAML and can be
saved with a `.dsc.config.yaml` file name.

```powershell
$configuration = Test.Company.Tool `
    -InstanceName 'Configure example tool' `
    -name 'example' `
    -enabled $true |
        New-DscConfigurationDocument

$configuration | Export-DscConfigurationDocument -Path ./example.dsc.config.yaml
```

You can also pipe resources directly to the export command. The command wraps
them in a configuration document automatically:

```powershell
Test.Company.Tool -name 'example' -enabled $true |
    Export-DscConfigurationDocument -Path ./example.dsc.config.yaml
```

<a name="commands" />

## Command quick reference

| Command                               | Purpose                                                                                                             |
|---------------------------------------|---------------------------------------------------------------------------------------------------------------------|
| `Import-DscResourceAuthoringMetadata` | Reads command/adapted resource manifests, existing adapter caches, or `dsc.exe` discovery into normalized metadata. |
| `Register-DscResourceAuthoringType`   | Generates .NET property types and optional resource functions from metadata.                                        |
| `Import-DscAuthoringResource`         | Imports metadata and registers generated authoring types and functions in one step.                                 |
| `New-DscConfigurationDocument`        | Creates a `Microsoft.DSC.Configuration` object from resources and document data.                                    |
| `New-DscExpression`                   | Converts constrained PowerShell expression syntax into DSC expression strings.                                      |
| `Export-DscConfigurationDocument`     | Serializes resources or configuration objects to a DSC configuration document.                                      |

Start with `Import-DscAuthoringResource` for the simplest workflow. Use
`Import-DscResourceAuthoringMetadata` and `Register-DscResourceAuthoringType`
separately when you need to inspect or filter metadata before registering types.
