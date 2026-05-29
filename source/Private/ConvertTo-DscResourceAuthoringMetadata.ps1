<#
    .SYNOPSIS
        Normalizes DSC resource manifests and adapter cache entries into authoring metadata.

    .DESCRIPTION
        The function ConvertTo-DscResourceAuthoringMetadata converts command-based DSC resource
        manifests and PowerShell adapter cache entries into a common metadata shape consumed by
        Register-DscResourceAuthoringType. Command resource manifests contribute their embedded
        JSON schema directly. Adapter cache entries are converted into a schema from cached DSC
        resource property information.

    .PARAMETER Manifest
        A hashtable representation of a DSC command resource manifest.

    .PARAMETER AdapterCacheEntry
        A resource entry from a PowerShell DSC adapter cache file.

    .PARAMETER SourcePath
        The path to the manifest or adapter cache file that supplied the metadata.

    .PARAMETER RequireAdapter
        The adapter type name to assign to metadata converted from an adapter cache entry.

    .PARAMETER ResolveSchemaCommand
        Runs schema commands from resource manifests when an embedded schema is not available.

    .EXAMPLE
        ConvertTo-DscResourceAuthoringMetadata -Manifest $manifest -SourcePath $path

        Converts a command resource manifest into normalized authoring metadata.

    .EXAMPLE
        ConvertTo-DscResourceAuthoringMetadata -AdapterCacheEntry $entry -RequireAdapter 'Microsoft.Adapter/PowerShell'

        Converts one adapter cache entry into normalized authoring metadata.

    .OUTPUTS
        Returns a PSCustomObject with Type, Kind, Version, Description, RequireAdapter,
        Capabilities, Schema, SourcePath, and Manifest properties.
#>
function ConvertTo-DscResourceAuthoringMetadata
{
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Metadata is a domain term used by the DSC resource manifest schema.')]
    [CmdletBinding(DefaultParameterSetName = 'Manifest')]
    [OutputType([System.Management.Automation.PSCustomObject])]
    param
    (
        [Parameter(Mandatory = $true, ParameterSetName = 'Manifest')]
        [System.Collections.IDictionary]
        $Manifest,

        [Parameter(Mandatory = $true, ParameterSetName = 'AdapterCacheEntry')]
        [System.Object]
        $AdapterCacheEntry,

        [Parameter(ParameterSetName = 'Manifest')]
        [Parameter(ParameterSetName = 'AdapterCacheEntry')]
        [System.String]
        $SourcePath,

        [Parameter(ParameterSetName = 'AdapterCacheEntry')]
        [System.String]
        $RequireAdapter,

        [Parameter(ParameterSetName = 'Manifest')]
        [System.Management.Automation.SwitchParameter]
        $ResolveSchemaCommand
    )

    if ($PSCmdlet.ParameterSetName -eq 'Manifest')
    {
        Write-Debug "Normalizing DSC resource manifest '$($Manifest['type'])' from '$SourcePath'."
        $schema = $null
        if ($Manifest.Contains('schema') -and $Manifest['schema'] -is [System.Collections.IDictionary] -and $Manifest['schema'].Contains('embedded'))
        {
            Write-Debug "Using embedded schema for DSC resource '$($Manifest['type'])'."
            $schema = $Manifest['schema']['embedded']
        }
        elseif ($ResolveSchemaCommand.IsPresent)
        {
            Write-Debug "Attempting to resolve schema command for DSC resource '$($Manifest['type'])'."
            $schema = Resolve-DscResourceAuthoringSchemaCommand -Manifest $Manifest -SourcePath $SourcePath
        }
        else
        {
            Write-Debug "No embedded schema found for DSC resource '$($Manifest['type'])'. Schema command resolution is disabled."
        }

        $capabilities = [System.Collections.Generic.List[System.String]]::new()
        foreach ($capabilityName in @('get', 'set', 'test', 'delete', 'export', 'whatIf', 'validate'))
        {
            if ($Manifest.Contains($capabilityName))
            {
                $capabilities.Add($capabilityName)
            }
        }

        if ($Manifest.Contains('capabilities'))
        {
            foreach ($capability in @($Manifest['capabilities']))
            {
                if ($capability -notin $capabilities)
                {
                    $capabilities.Add([System.String]$capability)
                }
            }
        }

        Write-Debug "Normalized DSC resource '$($Manifest['type'])' with $($capabilities.Count) discovered capability value(s). Schema available: $($null -ne $schema)."

        return [PSCustomObject]@{
            Type           = [System.String]$Manifest['type']
            Kind           = if ($Manifest.Contains('kind')) { [System.String]$Manifest['kind'] } else { 'resource' }
            Version        = if ($Manifest.Contains('version')) { [System.String]$Manifest['version'] } else { $null }
            Description    = if ($Manifest.Contains('description')) { [System.String]$Manifest['description'] } else { $null }
            RequireAdapter = if ($Manifest.Contains('requireAdapter')) { [System.String]$Manifest['requireAdapter'] } else { $null }
            Capabilities   = [System.String[]]($capabilities | Select-Object -Unique)
            Schema         = $schema
            SourcePath     = $SourcePath
            Manifest       = $Manifest
        }
    }

    $resourceInfo = $AdapterCacheEntry.DscResourceInfo
    if ($null -eq $resourceInfo)
    {
        Write-Debug "Skipping adapter cache entry '$($AdapterCacheEntry.Type)' because DscResourceInfo is null."
        return
    }

    Write-Debug "Normalizing DSC adapter cache entry '$($AdapterCacheEntry.Type)' from '$SourcePath'."

    $properties = [ordered]@{}
    $required = [System.Collections.Generic.List[System.String]]::new()

    foreach ($property in @($resourceInfo.Properties))
    {
        $jsonType = switch -Regex ([System.String]$property.PropertyType)
        {
            'Boolean|bool' { 'boolean'; break }
            'Byte|Int16|Int32|Int64|UInt16|UInt32|UInt64|SInt|UInt' { 'integer'; break }
            'Single|Double|Decimal' { 'number'; break }
            'String' { 'string'; break }
            'Hashtable|Dictionary|Object' { 'object'; break }
            '\[\]|Array' { 'array'; break }
            default { 'string' }
        }

        $propertySchema = [ordered]@{ type = $jsonType }
        if ($property.Values -and $property.Values.Count -gt 0)
        {
            $propertySchema['enum'] = [System.String[]]$property.Values
        }

        $properties[[System.String]$property.Name] = $propertySchema

        if ($property.IsMandatory)
        {
            $required.Add([System.String]$property.Name)
        }
    }

    Write-Debug "Built adapter cache schema for '$($AdapterCacheEntry.Type)' with $($properties.Count) propertie(s)."

    $schema = [ordered]@{
        '$schema'              = $script:JsonSchemaUri
        type                   = 'object'
        additionalProperties   = $false
        properties             = $properties
    }

    if ($required.Count -gt 0)
    {
        $schema['required'] = [System.String[]]$required
    }

    return [PSCustomObject]@{
        Type           = [System.String]$AdapterCacheEntry.Type
        Kind           = 'resource'
        Version        = if ($resourceInfo.Version) { [System.String]$resourceInfo.Version } else { $null }
        Description    = if ($resourceInfo.FriendlyName) { [System.String]$resourceInfo.FriendlyName } else { [System.String]$resourceInfo.Name }
        RequireAdapter = $RequireAdapter
        Capabilities   = [System.String[]]$resourceInfo.Capabilities
        Schema         = $schema
        SourcePath     = $SourcePath
        Manifest       = $null
    }
}