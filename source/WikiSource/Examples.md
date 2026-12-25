## Contents

1. <a href="#overview">Overview</a>
1. <a href="#single-module">Generate manifests for one module</a>
1. <a href="#all-modules">Generate manifests for multiple modules</a>
1. <a href="#source-files">Generate manifests from resource source files</a>
1. <a href="#property-types">Declare property types</a>
1. <a href="#complex-types">Describe nested values with classes</a>
1. <a href="#description-attribute">Describe properties with the Description attribute</a>
1. <a href="#override-description">Override schema descriptions</a>
1. <a href="#json-schema">Add JSON schema constraints</a>
1. <a href="#readonly">Generate read-only properties</a>
1. <a href="#validateset">Restrict property values with ValidateSet</a>
1. <a href="#validatepattern">Validate property format with ValidatePattern</a>
1. <a href="#validation-attributes">Validate numbers, lengths and counts</a>
1. <a href="#default-values">Declare default values</a>
1. <a href="#null">Accept null</a>
1. <a href="#export">Advertise export with a static Export method</a>
1. <a href="#publish">Publish manifests with a module</a>

<a name="overview" />

## Overview

These examples show common authoring tasks for PowerShell class-based DSC
resources and Microsoft DSC v3 manifests. Adapted resource manifests provide
`dsc.exe` with resource metadata and schema context before execution, which
improves discovery speed and enables commands such as
`dsc resource schema --resource <resource-type>`.

<a name="single-module" />

## Generate manifests for one module

Generate adapted resource manifests from a module manifest and write one JSON
file per resource:

```powershell
New-DscAdaptedResourceManifest -Path ./MyModule/MyModule.psd1 |
    ForEach-Object {
        $fileName = '{0}.dsc.adaptedResource.json' -f ($_.Type -replace '/', '.')
        $_.ToJson() | Set-Content -Path $fileName
    }
```

<a name="all-modules" />

## Generate manifests for multiple modules

Discover module manifests below a folder and generate adapted resource
manifests for every class-based DSC resource:

```powershell
Get-ChildItem -Path ./Modules -Filter *.psd1 -Recurse |
    New-DscAdaptedResourceManifest |
    New-DscResourceManifest |
    ForEach-Object {
        $_.ToJson() | Set-Content -Path ./resources.dsc.manifests.json
    }
```

<a name="source-files" />

## Generate manifests from resource source files

A module that keeps one source file per resource can generate the manifests
from those files while naming them after the built module. `-ModuleManifestPath`
supplies the module name, version, author, description and the `path` of the
manifest; the classes are still parsed from each file:

```powershell
Get-ChildItem -Path ./source/Resources -Filter *.psm1 -Recurse |
    New-DscAdaptedResourceManifest -ModuleManifestPath ./output/MyModule/MyModule.psd1 |
    ForEach-Object {
        $fileName = '{0}.dsc.adaptedResource.json' -f ($_.Type -replace '/', '.')
        $_.ToJson() | Set-Content -Path (Join-Path ./output/MyModule $fileName)
    }
```

Every manifest carries `type: MyModule/<Class>` and `path: MyModule.psd1`. A
four-part `ModuleVersion` such as `1.2.3.4` is written as `1.2.3`, because the
manifest requires a semantic version.

<a name="property-types" />

## Declare property types

Property types may be written the short way or fully qualified, wrapped in
`Nullable[T]`, or declared as arrays. All of these map to the expected JSON
schema types:

```powershell
[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [System.String] $Name

    [DscProperty()]
    [System.Boolean] $Enabled

    [DscProperty()]
    [System.Nullable[System.Int32]] $Limit

    [DscProperty()]
    [System.String[]] $Tags

    [DscProperty()]
    [System.Management.Automation.PSCredential] $Credential

    # ...
}
```

The generated schema fragment:

```json
{
  "name": { "type": "string", "title": "Name" },
  "enabled": { "type": "boolean", "title": "Enabled" },
  "limit": { "type": "integer", "minimum": -2147483648, "maximum": 2147483647, "title": "Limit" },
  "tags": { "type": "array", "items": { "type": "string" }, "title": "Tags" },
  "credential": { "$ref": "#/$defs/PSCredential", "writeOnly": true, "title": "Credential" }
}
```

An integer type gets the bounds of its storage type, so a `[byte]` property
accepts 0 through 255 and DSC rejects a larger number before the resource runs.

Property names are the canonical names the PowerShell adapter returns, so
`Name` becomes `name` and `IPAddress` becomes `ipAddress`. DSC validates the
state a resource returns against the schema, which is why the names have to
match. The declared name is kept as the `title`.

A type the module does not know, such as a class from another module, gets no
`type` keyword and accepts any value. PowerShell validates it when DSC invokes
the resource.

A credential property references one shared definition with `username` and
`password` string properties, which is the shape the PowerShell adapter turns
into a `PSCredential`.

`SecureString` and `PSCredential` properties are marked as `writeOnly`. DSC
does not compare a write-only property when it tests the state, and hides its
value in trace and error messages.

<a name="complex-types" />

## Describe nested values with classes

A property typed as a class defined in the same file is described once under
`$defs` and referenced from every property that uses it, including arrays and
classes nested in other classes:

```powershell
class Segment
{
    [DscProperty(Key)]
    [System.String] $Name

    [DscProperty()]
    [System.String[]] $AllowedOrigins
}

[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [System.String] $Name

    [DscProperty()]
    [Segment] $Primary

    [DscProperty()]
    [Segment[]] $Segments

    # ...
}
```

The generated schema fragment:

```json
{
  "properties": {
    "primary": { "$ref": "#/$defs/Segment", "title": "Primary" },
    "segments": {
      "type": "array",
      "items": { "$ref": "#/$defs/Segment" },
      "title": "Segments"
    }
  },
  "$defs": {
    "Segment": {
      "type": "object",
      "additionalProperties": false,
      "properties": {
        "Name": { "type": "string", "title": "Name" },
        "AllowedOrigins": { "type": "array", "items": { "type": "string" }, "title": "AllowedOrigins" }
      }
    }
  }
}
```

Definitions list the `[DscProperty()]` members of the class. A class without
`[DscProperty()]` members is described by its public instance properties.
Definitions carry no `required` list. The properties of a nested class keep
their declared names, because the adapter only renames the properties of the
resource itself.

<a name="description-attribute" />

## Describe properties with the Description attribute

When a class has no comment-based help, or its help has no `.PARAMETER`
entry for a property, a `[System.ComponentModel.Description()]` attribute on
the property supplies the description:

```powershell
[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [System.ComponentModel.Description('The unique name of the resource.')]
    [System.String] $Name

    # ...
}
```

The generated schema fragment:

```json
{
  "name": {
    "type": "string",
    "title": "Name",
    "description": "The unique name of the resource."
  }
}
```

A `.PARAMETER` entry in the comment-based help wins over the attribute when
both exist.

<a name="override-description" />

## Override schema descriptions

Use `New-DscPropertyOverride` and `Update-DscAdaptedResourceManifest` when the
generated schema needs more specific text. `-Name` takes the property name as
it is declared on the class (`Name`) or as it appears in the schema (`name`):

```powershell
$overrides = @(
    New-DscPropertyOverride -Name 'Name' `
        -Description 'The unique name of the resource instance.'
)

New-DscAdaptedResourceManifest -Path ./MyModule/MyModule.psd1 |
    Update-DscAdaptedResourceManifest -PropertyOverride $overrides |
    ForEach-Object {
        $_.ToJson() | Set-Content -Path ./MyResource.dsc.adaptedResource.json
    }
```

<a name="json-schema" />

## Add JSON schema constraints

Add JSON schema keywords that cannot be inferred from the class, or replace
the ones the module derived:

```powershell
$override = New-DscPropertyOverride -Name 'Count' -JsonSchema @{
    minimum = 0
    maximum = 100
    default = 1
}

$manifest = New-DscAdaptedResourceManifest -Path ./MyModule/MyModule.psd1
$manifest = $manifest | Update-DscAdaptedResourceManifest -PropertyOverride $override
$manifest.ToJson() | Set-Content -Path ./MyResource.dsc.adaptedResource.json
```

<a name="readonly" />

## Generate read-only properties

Mark a property with `[DscProperty(NotConfigurable)]` in the class-based DSC
resource:

```powershell
[DscProperty(NotConfigurable)]
[string] $Status
```

`DscResource.Authoring` emits the property as read-only in the embedded JSON
schema:

```json
{
  "status": {
    "type": "string",
    "title": "Status",
    "readOnly": true,
    "description": "The current status returned by the resource."
  }
}
```

<a name="validateset" />

## Restrict property values with ValidateSet

Decorate a `[string]` property with `[ValidateSet()]` to restrict the values
a caller may supply. `DscResource.Authoring` reads the allowed values from the
AST and emits them in the JSON schema, so DSC and schema-aware editors enforce
the constraint before the resource runs.

```powershell
[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [string] $Name

    [DscProperty()]
    [ValidateSet('Present', 'Absent')]
    [string] $Ensure

    [DscProperty()]
    [ValidateSet('Low', 'Medium', 'High')]
    [string] $Priority

    # ...
}
```

The generated schema fragment for those two properties:

```json
{
  "ensure": {
    "type": "string",
    "anyOf": [
      { "enum": ["Present", "Absent"] },
      { "pattern": "^(?i:Present|Absent)$" }
    ],
    "title": "Ensure"
  },
  "priority": {
    "type": "string",
    "anyOf": [
      { "enum": ["Low", "Medium", "High"] },
      { "pattern": "^(?i:Low|Medium|High)$" }
    ],
    "title": "Priority"
  }
}
```

PowerShell compares the values of a `[ValidateSet()]` without regard to case,
so `present` is as valid as `Present`. A plain `enum` is case-sensitive and
would reject it. The `enum` gives editors the values to complete and the
`pattern` accepts the other spellings. A `[ValidateSet()]` that sets
`IgnoreCase = $false` is emitted as a plain `enum`.

A PowerShell `enum` type defined in the same file is handled identically —
you do not need `[ValidateSet()]` when an `enum` type is already used. A
`[Flags()]` enum accepts combinations of its members, so it is emitted as a
string without a list of values.

On an array property the values are emitted under `items`. On a numeric or
boolean property the values are converted to the mapped type, so
`[ValidateSet('0', '1')] [System.Int32] $Level` becomes
`{ "type": "integer", "enum": [0, 1] }` and a configuration can carry the
value as a number.

<a name="validatepattern" />

## Validate property format with ValidatePattern

Decorate a `[string]` property with `[ValidatePattern()]` to constrain its
format. `DscResource.Authoring` emits the regex as a JSON Schema `pattern`
keyword so DSC and schema-aware tools can validate the value before invoking
the resource.

```powershell
[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [string] $Name

    [DscProperty()]
    [ValidatePattern('^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')]
    [string] $CorrelationId

    # ...
}
```

The generated schema fragment:

```json
{
  "correlationId": {
    "type": "string",
    "pattern": "^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$",
    "title": "CorrelationId"
  }
}
```

When a property has both `[ValidateSet()]` and `[ValidatePattern()]`, the
values of the set take precedence and the `[ValidatePattern()]` is not emitted.

### .NET-specific regex constructs

JSON Schema validators use the ECMA 262 regex dialect. If a pattern contains
.NET-only constructs such as `\A`/`\Z` anchors, atomic groups `(?>...)`,
inline comments `(?#...)`, or inline option flags `(?i)`, `DscResource.Authoring`
skips the `pattern` keyword and writes a warning:

```
WARNING: Property 'Value': ValidatePattern value contains .NET-specific regex
constructs that are not ECMA 262 compatible and will not be emitted.
Use -AllowNonEcmaPattern to override.
```

To emit the pattern anyway, pass `-AllowNonEcmaPattern`:

```powershell
New-DscAdaptedResourceManifest -Path ./MyModule/MyModule.psd1 -AllowNonEcmaPattern
```

<a name="validation-attributes" />

## Validate numbers, lengths and counts

`[ValidateRange()]`, `[ValidateLength()]` and `[ValidateCount()]` are emitted
as the matching JSON schema keywords:

```powershell
[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [ValidateLength(1, 64)]
    [string] $Name

    [DscProperty(Mandatory)]
    [ValidateRange(1, 65535)]
    [int] $Port

    [DscProperty()]
    [ValidateCount(1, 5)]
    [ValidateLength(1, 20)]
    [string[]] $Tags

    # ...
}
```

The generated schema fragment:

```json
{
  "name": { "type": "string", "minLength": 1, "maxLength": 64, "title": "Name" },
  "port": { "type": "integer", "minimum": 1, "maximum": 65535, "title": "Port" },
  "tags": {
    "type": "array",
    "items": { "type": "string", "minLength": 1, "maxLength": 20 },
    "minItems": 1,
    "maxItems": 5,
    "title": "Tags"
  }
}
```

`[ValidateCount()]` applies to the array. The other attributes apply to each
item, as they do in PowerShell.

The schema never rejects a value that PowerShell accepts. A constraint that
JSON Schema cannot express exactly is widened or left out, and PowerShell
validates it when DSC invokes the resource:

- A `[double]` with integer bounds is widened by a half, because PowerShell
  rounds the value before it compares it. `[single]` and `[decimal]`
  properties get no bounds.
- A `[ValidateLength()]` minimum above one does not apply to a string with
  characters outside the Basic Multilingual Plane, because PowerShell and JSON
  Schema count those differently.
- A property with a `[ValidateSet()]` or an enum type gets no other keywords.
  The list of values already limits it.
- An attribute whose arguments are not constants is skipped with a warning.

<a name="default-values" />

## Declare default values

A constant that a property is initialized with is emitted as the `default`
keyword:

```powershell
[DscProperty()]
[string] $Ensure = 'Present'

[DscProperty()]
[int] $Retries = 3
```

```json
{
  "ensure": { "type": "string", "default": "Present", "title": "Ensure" },
  "retries": { "type": "integer", "minimum": -2147483648, "maximum": 2147483647, "default": 3, "title": "Retries" }
}
```

DSC uses the default when it compares the desired state with a state that does
not return the property. Editors show it as a suggestion. A member of an enum,
such as `[Protocol]::Https`, is emitted as its name.

No default is emitted when the initial value is not a constant, such as
`(Get-Date)`, when it does not have the type of the schema, such as
`[int] $Count = '5'`, or when the property is read-only or holds a secret.

<a name="null" />

## Accept null

A property rejects `null` in a configuration unless the class declares that it
takes it. Decorate the property with `[AllowNull()]`, or make a mandatory
property `Nullable[T]`:

```powershell
[DscProperty()]
[AllowNull()]
[string] $Comment

[DscProperty(Mandatory)]
[Nullable[int]] $Limit
```

```json
{
  "comment": { "type": ["string", "null"], "title": "Comment" },
  "limit": { "type": ["integer", "null"], "minimum": -2147483648, "maximum": 2147483647, "title": "Limit" }
}
```

PowerShell converts `null` to the default value of the type before it
validates it, which is zero for a number and the empty string for a string.
`null` is therefore only accepted when that value passes the validation
attributes of the property. `[AllowNull()] [ValidateRange(1, 10)] [int]`
rejects `null`, and `[AllowNull()] [ValidateSet('', 'Daily')] [string]` accepts
it. An enum type never accepts `null`, because PowerShell cannot convert it.

The items of an array accept `null` when the element type is `Nullable[T]`.

<a name="export" />

## Advertise export with a static Export method

`dsc resource export` invokes `Export()` on the class type, not on an
instance. The `export` capability is therefore only emitted for a static
method:

```powershell
[DscResource()]
class MyResource
{
    [DscProperty(Key)]
    [System.String] $Name

    static [MyResource[]] Export()
    {
        return @()
    }

    # ...
}
```

An instance `Export()` method leaves the capability out, so `dsc` does not
advertise an operation the adapter cannot run.

DSC validates every exported instance against the schema for the desired
state, and the adapter returns a property that was not set as it is. The
schema of a resource that can export therefore also accepts those values:

- The range of an optional number is widened to include zero, so
  `[ValidateRange(1, 65535)] [int] $Port` becomes `minimum` 0. A numeric
  `[ValidateSet()]` also lists zero.
- A property with `[AllowNull()]` accepts `null` whatever its validation
  attributes say.
- The properties of a nested class accept `null`, and a nested enum also
  accepts the number of a member, because the adapter returns a nested object
  the way PowerShell serializes it.

PowerShell still validates the desired state when DSC invokes the resource.
Use a property override when a stricter schema is preferred.

<a name="publish" />

## Publish manifests with a module

Place adapted resource manifest files in the module that you publish to
PowerShell Gallery. The PowerShell discovery extension searches paths from
`$env:PSModulePath` for DSC manifest files. When the module is installed, DSC
can discover those manifests from the installed module path.

Example module layout:

```text
ExampleModule/
    ExampleModule.psd1
    ExampleModule.psm1
    ExampleModule.ExampleResource.dsc.adaptedResource.json
```

After installation, DSC can use the manifest metadata for schema lookup:

```powershell
dsc resource schema --resource ExampleModule/ExampleResource
```
