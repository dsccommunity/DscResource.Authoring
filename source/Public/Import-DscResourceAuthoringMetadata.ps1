<#
    .SYNOPSIS
        Imports DSC resource metadata for configuration document authoring.

    .DESCRIPTION
        The function Import-DscResourceAuthoringMetadata reads command-based and adapted DSC
        resource manifests, optional PowerShell adapter cache files, or dsc.exe discovery output,
        returning normalized metadata that can be used to generate authoring types and functions.

    .PARAMETER Path
        A manifest file or directory containing .dsc.resource.json or .dsc.manifests.json files.
        When omitted and IncludeAdapterCache is not specified, the current directory is searched recursively.

    .PARAMETER IncludeAdapterCache
        Includes metadata from known PowerShell adapter cache files when those files exist.

    .PARAMETER AdapterCachePath
        One or more explicit adapter cache files to read.

    .PARAMETER Recurse
        Searches directories recursively for manifest files.

    .PARAMETER ResolveSchemaCommand
        Runs schema commands from resource manifests when an embedded schema is not available.
        This can call external resource executables and is disabled by default.

    .PARAMETER UseDscExecutable
        Uses dsc.exe resource discovery instead of reading manifests directly.

    .PARAMETER DscExecutablePath
        The dsc executable or command name to invoke when UseDscExecutable is specified.

    .PARAMETER ResourceType
        Optional resource type or wildcard pattern to pass to dsc resource list.

    .PARAMETER Adapter
        Optional adapter type to pass to dsc resource list.

    .EXAMPLE
        Import-DscResourceAuthoringMetadata -Path ./resources -Recurse

        Imports command resource metadata from manifests below the resources folder.

    .OUTPUTS
        Returns normalized resource metadata objects.
#>
function Import-DscResourceAuthoringMetadata
{
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Metadata is a domain term used by the DSC resource manifest schema.')]
    [CmdletBinding(DefaultParameterSetName = 'Path')]
    [OutputType([System.Management.Automation.PSCustomObject])]
    param
    (
        [Parameter(ParameterSetName = 'Path', ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
        [Alias('FullName')]
        [System.String[]]
        $Path,

        [Parameter(ParameterSetName = 'Path')]
        [System.Management.Automation.SwitchParameter]
        $IncludeAdapterCache,

        [Parameter(ParameterSetName = 'Path')]
        [System.String[]]
        $AdapterCachePath,

        [Parameter(ParameterSetName = 'Path')]
        [System.Management.Automation.SwitchParameter]
        $Recurse,

        [Parameter(ParameterSetName = 'Path')]
        [System.Management.Automation.SwitchParameter]
        $ResolveSchemaCommand,

        [Parameter(Mandatory = $true, ParameterSetName = 'DscExecutable')]
        [System.Management.Automation.SwitchParameter]
        $UseDscExecutable,

        [Parameter(ParameterSetName = 'DscExecutable')]
        [System.String]
        $DscExecutablePath = 'dsc',

        [Parameter(ParameterSetName = 'DscExecutable')]
        [System.String]
        $ResourceType,

        [Parameter(ParameterSetName = 'DscExecutable')]
        [System.String]
        $Adapter
    )

    begin
    {
        $paths = [System.Collections.Generic.List[System.String]]::new()
    }

    process
    {
        foreach ($item in $Path)
        {
            $paths.Add($item)
        }
    }

    end
    {
        if ($PSCmdlet.ParameterSetName -eq 'DscExecutable')
        {
            Write-Debug "Importing DSC resource metadata from dsc.exe. UseDscExecutable: $($UseDscExecutable.IsPresent). ResourceType: '$ResourceType'. Adapter: '$Adapter'."
            Invoke-DscResourceDiscovery -DscExecutablePath $DscExecutablePath -ResourceType $ResourceType -Adapter $Adapter
            return
        }

        if ($paths.Count -eq 0 -and -not $IncludeAdapterCache.IsPresent -and -not $AdapterCachePath)
        {
            $paths.Add((Get-Location).Path)
            Write-Debug "No path was specified. Searching current location '$((Get-Location).Path)'."
        }

        foreach ($candidatePath in $paths)
        {
            Write-Debug "Resolving DSC resource metadata path '$candidatePath'."
            $resolvedPaths = Resolve-Path -LiteralPath $candidatePath -ErrorAction Stop

            foreach ($resolvedPath in $resolvedPaths)
            {
                $item = Get-Item -LiteralPath $resolvedPath.ProviderPath
                Write-Debug "Inspecting '$($item.FullName)'. Is directory: $($item.PSIsContainer)."
                $manifestFiles = if ($item.PSIsContainer)
                {
                    $searchParameters = @{
                        LiteralPath = $item.FullName
                        File        = $true
                    }

                    if ($Recurse.IsPresent)
                    {
                        $searchParameters['Recurse'] = $true
                    }

                    @(
                        Get-ChildItem @searchParameters -Filter '*.dsc.resource.json'
                        Get-ChildItem @searchParameters -Filter '*.dsc.adaptedResource.json'
                        Get-ChildItem @searchParameters -Filter '*.dsc.manifests.json'
                    )
                }
                else
                {
                    $item
                }

                Write-Debug "Found $(@($manifestFiles).Count) DSC resource manifest file(s) under '$($item.FullName)'."

                foreach ($manifestFile in $manifestFiles)
                {
                    Write-Debug "Reading DSC resource manifest '$($manifestFile.FullName)'."
                    $json = Get-Content -LiteralPath $manifestFile.FullName -Raw
                    $parsed = ConvertTo-Hashtable -InputObject (ConvertFrom-Json -InputObject $json)

                    if ($manifestFile.Name -like '*.dsc.manifests.json')
                    {
                        if (-not $parsed.Contains('resources') -and -not $parsed.Contains('adaptedResources'))
                        {
                            Write-Debug "Skipping manifest list '$($manifestFile.FullName)' because it does not contain resources or adaptedResources."
                            continue
                        }

                        foreach ($resourceManifest in @($parsed['resources']))
                        {
                            if ($null -eq $resourceManifest)
                            {
                                Write-Debug "Skipping null resource entry in manifest list '$($manifestFile.FullName)'."
                                continue
                            }

                            Write-Debug "Converting resource '$($resourceManifest['type'])' from manifest list '$($manifestFile.FullName)'."
                            ConvertTo-DscResourceAuthoringMetadata -Manifest $resourceManifest -SourcePath $manifestFile.FullName -ResolveSchemaCommand:$ResolveSchemaCommand
                        }

                        foreach ($resourceManifest in @($parsed['adaptedResources']))
                        {
                            if ($null -eq $resourceManifest)
                            {
                                Write-Debug "Skipping null adapted resource entry in manifest list '$($manifestFile.FullName)'."
                                continue
                            }

                            Write-Debug "Converting adapted resource '$($resourceManifest['type'])' from manifest list '$($manifestFile.FullName)'."
                            ConvertTo-DscResourceAuthoringMetadata -Manifest $resourceManifest -SourcePath $manifestFile.FullName -ResolveSchemaCommand:$ResolveSchemaCommand
                        }
                        continue
                    }

                    Write-Debug "Converting resource '$($parsed['type'])' from manifest '$($manifestFile.FullName)'."
                    ConvertTo-DscResourceAuthoringMetadata -Manifest $parsed -SourcePath $manifestFile.FullName -ResolveSchemaCommand:$ResolveSchemaCommand
                }
            }
        }

        $cachePaths = [System.Collections.Generic.List[System.String]]::new()
        if ($IncludeAdapterCache.IsPresent)
        {
            Write-Debug 'Including known DSC adapter cache paths.'
            foreach ($cachePath in Get-DscAdapterCachePath)
            {
                $cachePaths.Add($cachePath)
            }
        }

        foreach ($cachePath in $AdapterCachePath)
        {
            Write-Debug "Including explicit DSC adapter cache path '$cachePath'."
            $cachePaths.Add($cachePath)
        }

        foreach ($cachePath in $cachePaths | Select-Object -Unique)
        {
            if (-not (Test-Path -LiteralPath $cachePath))
            {
                Write-Verbose "Skipping missing DSC adapter cache '$cachePath'."
                continue
            }

            Write-Debug "Reading DSC adapter cache '$cachePath'."
            $cache = ConvertFrom-Json -InputObject (Get-Content -LiteralPath $cachePath -Raw)
            $requireAdapter = if ((Split-Path -Path $cachePath -Leaf) -eq 'WindowsPSAdapterCache.json')
            {
                'Microsoft.Adapter/WindowsPowerShell'
            }
            else
            {
                'Microsoft.Adapter/PowerShell'
            }

            foreach ($entry in @($cache.ResourceCache))
            {
                Write-Debug "Converting adapter cache entry '$($entry.Type)' from '$cachePath'."
                ConvertTo-DscResourceAuthoringMetadata -AdapterCacheEntry $entry -SourcePath $cachePath -RequireAdapter $requireAdapter
            }
        }
    }
}