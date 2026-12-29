# Changelog for DscResource.Authoring

The format is based on and uses the types of changes according to [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- Corrected `Import-DscAdaptedResourceManifest` and `Import-DscResourceManifest` so they don't convert an array with one element and an empty array back into an array. Since they were now being treated as a single value and `null` respectively, `ToJson()` was generating code like `"x-dsc-getRequired": "name"` instead of `"x-dsc-getRequired": ["name"]`. This isn't a valid schema. Fixes [issue #17](https://github.com/dsccommunity/DscResource.Authoring/issues/17).
- Corrected `Import-DscAdaptedResourceManifest` and `Import-DscResourceManifest` so they don't throw `Cannot bind argument to parameter 'InputObject' because it is null` when importing a manifest with `null` values (e.g. the `enum` used for a property that can be set to null). Fixes [issue #17](https://github.com/dsccommunity/DscResource.Authoring/issues/17).

## [0.3.0] - 2026-12-26

### Added

- Added the JSON schema keywords for the bounds of an integer type and for the `[ValidateRange()]`, `[ValidateLength()]` and `[ValidateCount()]` attributes: `minimum`, `maximum`, `minLength`, `maxLength`, `minItems` and `maxItems`. The logic follows the schema of the PowerShell adapter in [PowerShell/DSC#1924](https://github.com/PowerShell/DSC/pull/1924) and never rejects a value that PowerShell accepts. For a resource with a static `Export()` method the schema also accepts the value of a property that was not set, because DSC validates exported instances against it. Fixes [issue #12](https://github.com/dsccommunity/DscResource.Authoring/issues/12).
- Added `writeOnly` for `SecureString` and `PSCredential` properties, the `default` keyword for a constant a property is initialized with, and `null` as a valid value for a property with `[AllowNull()]` or a mandatory `Nullable[T]` property. Fixes [issue #12](https://github.com/dsccommunity/DscResource.Authoring/issues/12).

### Changed

- The schema of a generated adapted resource manifest now has the shape DSC and the PowerShell adapters consume. It is written directly under `schema` instead of `schema.embedded`, uses the canonical property names the adapter returns (`Name` becomes `name`, `IPAddress` becomes `ipAddress`), declares the adapter-owned `_inDesiredState` property and adds the `x-dsc-getRequired` and `x-dsc-outputSchema` keywords. DSC ignored the wrapped schema, so it validated nothing. Existing manifests have to be generated again. A property override can name a property either way.
- The schema no longer rejects values that PowerShell accepts. Enum and `[ValidateSet()]` values are emitted as an `anyOf` of the `enum` and a case-insensitive `pattern` (a plain `enum` is kept for `IgnoreCase = $false`), a `[Flags()]` enum lists no values, `timespan` and `version` accept a string or an object, and a type the module does not know accepts any value instead of only a string.

### Fixed

- Fixed the capability of a `WhatIf()` method, which is now `setWhatIf`. DSC does not know the `whatIf` value and refused to load the manifest, and every other entry of a manifest list with it.
- Fixed the `delete` capability being emitted for a `Delete()` method. The PowerShell adapters have no delete operation, so DSC routed an instance with `_exist` set to `false` to an operation that fails. A warning is written instead.
- Fixed the `Create_DscAdaptedResourceManifests` and `Create_DscResourceManifestsList` build tasks to end the generated JSON files with a newline, so they pass the HQRM file formatting tests in DscResource.Test. Fixes [issue #14](https://github.com/dsccommunity/DscResource.Authoring/issues/14).

## [0.2.0] - 2026-12-24

### Added

- Added support for `[ValidatePattern()]` attributes on DSC properties, emitting the regex as a `pattern` keyword in the generated JSON schema.
- Added `-AllowNonEcmaPattern` switch to `New-DscAdaptedResourceManifest` to force-emit patterns containing .NET-specific regex constructs that are not ECMA 262 compatible.
- Added `-ModuleManifestPath` to `New-DscAdaptedResourceManifest` to take the module name, version, author, description and manifest path from a built module manifest while the resource classes are parsed from the file given in `-Path`, so manifests can be generated from resource source files.
- Added support for fully qualified type names such as `System.Boolean` and `System.Int32`, for `Nullable[T]`, for generic collections and for additional CLR types (`Guid`, `TimeSpan`, `SecureString`, unsigned integers, ...) in the generated JSON schema. These previously fell back to `string`.
- Added support for class types defined in the same file. They are emitted once under `$defs` in the embedded schema and referenced with `$ref`, including arrays of a class and classes nested in other classes. A class without `[DscProperty()]` members is described by its public instance properties.
- Added a shared `PSCredential` definition under `$defs` for credential properties, with `username` and `password` as the PowerShell adapter expects.
- Added property descriptions from `[System.ComponentModel.Description()]` attributes when the class comment-based help has no entry for the property. The missing-help warnings are only written when neither source describes a property.
- Added `ConvertTo-DscPropertyOverrideFromConfig` as a public command so the `Create_DscAdaptedResourceManifests` and `Create_DscResourceManifestsList` build tasks can apply `PropertyOverrides` from `build.yaml`.

### Changed

- The default `$schema` of generated adapted resource manifests is now `https://aka.ms/dsc/schemas/v3/bundled/resource/adapted/manifest.json`. DSC 3.3 reports the previous URI as deprecated.
- The `export` capability is only emitted for a `static Export()` method, because the PowerShell adapter invokes `Export` on the type rather than on an instance.
- A four-part `ModuleVersion` is emitted as `Major.Minor.Build` because the adapted resource manifest requires a semantic version.
- `New-DscPropertyOverride -JsonSchema` and `DscPropertyOverride.JsonSchema` accept any `IDictionary`, including ordered hashtables.
- `ToJson()` on `DscAdaptedResourceManifest` and `DscResourceManifestList` serializes with a depth of 20 to allow nested definitions and overrides.
- The build tasks write the manifest files as UTF-8 without a byte order mark on every PowerShell edition.
- Added `.OUTPUTS` to the comment-based help of every private function.

### Fixed

- Fixed the `pack` workflow to prepare the wiki for deployment and create `WikiContent.zip`. The wiki home page now shows the module version.
- Fixed build dependency restoration to use the configured PowerShell repository with PSResourceGet.
- Fixed build task import so module aliases are correctly exported when the module is loaded.
- Fixed `[ValidateSet()]` attributes on `[string]` DSC properties now being correctly emitted as `enum` in the generated JSON schema.
- Fixed `[ValidateSet()]` attributes on array properties now being emitted under `items` instead of as a top-level `enum`.
- Fixed `[ValidateSet()]` attributes on numeric and boolean properties now keeping the mapped JSON type with the values converted (`"enum": [0, 1]` for an `[int]`) instead of turning the property into a string enum.
- Fixed the Windows PowerShell test job by moving the Pester settings in `build.yaml` to the advanced configuration with `CodeCoverage.UseBreakpoints: true`. The profiler-based tracer that Pester 6 uses by default fails with `Index was out of range` as soon as a PowerShell class is instantiated under Windows PowerShell 5.1; breakpoint-based coverage works on every edition.
- Fixed `UTF8BOM` issue on new script.
- Fixed tasks not being updated in the manifest.
- Added `Configuration` to `RequiredModules.psd1` for latest `ModuleBuilder` version.

## [0.2.0] - 2026-05-14

### Added

- Added `New-DscAdaptedResourceManifest` to generate adapted resource manifests from PowerShell class-based DSC resources.
- Added `-Version` parameter to `New-DscAdaptedResourceManifest` to override the version resolved from the module manifest, accepting a semantic version string.

### Fixed

- Fixed descriptions in generated manifests containing literal `\r\n`.
- Added `Import-DscAdaptedResourceManifest` to load an adapted resource manifest from a `.dsc.adaptedResource.json` file.
- Added `Import-DscResourceManifest` to load a full DSC resource manifest list from a `.dsc.manifests.json` file.
- Added `New-DscResourceManifest` to build a `DscResourceManifestList` object from adapted resource manifests.
- Added `New-DscPropertyOverride` to create property override objects for use with `Update-DscAdaptedResourceManifest`.
- Added `Update-DscAdaptedResourceManifest` to apply property overrides to the embedded JSON schema of an adapted resource manifest.
