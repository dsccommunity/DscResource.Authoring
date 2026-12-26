class DscAdaptedResourceManifest
{
    [string] $Schema
    [string] $Type
    [string] $Kind
    [string] $Version
    [string[]] $Capabilities
    [string] $Description
    [string] $Author
    [string] $RequireAdapter
    [string] $Path
    [DscAdaptedResourceManifestSchema] $ManifestSchema

    # DSC uses the 'schema' object of an adapted resource manifest as the JSON schema itself,
    # so the schema is written directly under 'schema' and not under 'schema.embedded'.
    [string] ToJson()
    {
        $manifest = [ordered]@{
            '$schema'      = $this.Schema
            type           = $this.Type
            kind           = $this.Kind
            version        = $this.Version
            capabilities   = $this.Capabilities
            description    = $this.Description
            author         = $this.Author
            requireAdapter = $this.RequireAdapter
            path           = $this.Path
            schema         = $this.ManifestSchema.Embedded
        }
        return $manifest | ConvertTo-Json -Depth 20
    }

    [hashtable] ToHashtable()
    {
        return [ordered]@{
            '$schema'      = $this.Schema
            type           = $this.Type
            kind           = $this.Kind
            version        = $this.Version
            capabilities   = $this.Capabilities
            description    = $this.Description
            author         = $this.Author
            requireAdapter = $this.RequireAdapter
            path           = $this.Path
            schema         = $this.ManifestSchema.Embedded
        }
    }
}
