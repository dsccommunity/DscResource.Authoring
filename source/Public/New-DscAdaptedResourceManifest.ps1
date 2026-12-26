<#
    .SYNOPSIS
        Creates adapted resource manifest objects from class-based PowerShell DSC resources.

    .DESCRIPTION
        Parses the AST of a PowerShell file (.ps1, .psm1, or .psd1) to find class-based DSC
        resources decorated with the [DscResource()] attribute. For each resource found, it
        returns a DscAdaptedResourceManifest object that complies with the DSCv3 adapted
        resource manifest JSON schema.

        Property types are mapped from their short or fully qualified names, Nullable[T] is
        unwrapped, classes defined in the same file are emitted once under the $defs keyword
        of the embedded schema and referenced from the properties that use them, and
        PSCredential properties reference a shared credential definition. Property
        descriptions come from the class comment-based help, then from a
        [System.ComponentModel.Description()] attribute on the property.

        The bounds of an integer type and the [ValidateRange()], [ValidateLength()] and
        [ValidateCount()] attributes are emitted as the matching JSON schema keywords,
        SecureString and PSCredential properties are marked as writeOnly, and a constant a
        property is initialized with is emitted as its default. A property accepts null when
        it carries [AllowNull()] or is a mandatory Nullable[T]. The schema never rejects a
        value that PowerShell accepts. For a resource with a static Export() method it also
        accepts the value of a property that was not set, because DSC validates exported
        instances against it.

        The returned objects can be serialized to JSON using the .ToJson() method and written
        to `.dsc.adaptedResource.json` files. These manifests enable DSCv3 to discover and
        use PowerShell DSC resources without running Invoke-DscCacheRefresh.

    .PARAMETER Path
        The path to a .ps1, .psm1, or .psd1 file containing class-based DSC resources.
        When a .psd1 is provided, the RootModule is resolved and parsed automatically.
        If no .psd1 is available (e.g. a standalone .ps1 or .psm1 without a sibling manifest),
        the version defaults to '0.0.1'. Use the Version parameter to supply the correct version
        in that case.

    .PARAMETER ModuleManifestPath
        The path to the module manifest (.psd1) that the adapted resource manifests describe.
        When specified, the module name, version, author, description and the manifest path
        are taken from this file instead of from the file given in Path, while the classes are
        still parsed from Path. Use it to generate manifests from the source files of a module
        whose built manifest lives elsewhere. The file is read once per command invocation.

    .PARAMETER Version
        Overrides the version resolved from the module manifest. Must be a valid semantic version
        string (e.g. '1.2.3' or '1.2.3-preview'). When omitted, the version from the .psd1
        ModuleVersion field is used, or '0.0.1' for files without a co-located manifest.

    .PARAMETER AllowNonEcmaPattern
        When specified, `[ValidatePattern()]` regex values that contain .NET-specific constructs
        incompatible with ECMA 262 (e.g. `\A`, `\Z`, atomic groups, inline flags) are still
        written into the JSON Schema `pattern` keyword. By default such patterns are skipped
        and a warning is written instead.

    .EXAMPLE
        New-DscAdaptedResourceManifest -Path ./MyModule/MyModule.psd1

        Returns adapted resource manifest objects for all class-based DSC resources in the module.

    .EXAMPLE
        New-DscAdaptedResourceManifest -Path ./MyResource.ps1 | ForEach-Object {
            $_.ToJson() | Set-Content "$($_.Type -replace '/', '.').dsc.adaptedResource.json"
        }

        Generates manifest objects and writes each to a JSON file.

    .EXAMPLE
        Get-ChildItem -Path ./MyModules -Filter *.psd1 -Recurse | New-DscAdaptedResourceManifest

        Discovers all module manifests under `./MyModules` and pipes them into the function
        to generate adapted resource manifests for every class-based DSC resource found.

    .EXAMPLE
        Get-ChildItem -Path ./source/Resources -Filter *.psm1 -Recurse |
            New-DscAdaptedResourceManifest -ModuleManifestPath ./output/MyModule/MyModule.psd1

        Parses every resource source file and names the manifests after the built module,
        so that each manifest carries type 'MyModule/<Class>' and path 'MyModule.psd1'.

    .OUTPUTS
        Returns a DscAdaptedResourceManifest object for each class-based DSC resource found.
        The object has a .ToJson() method for serialization to the adapted resource manifest
        JSON format.
#>
function New-DscAdaptedResourceManifest
{
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    [OutputType([DscAdaptedResourceManifest])]
    param
    (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
        [Alias('FullName')]
        [ValidateScript({
                if (-not (Test-Path -LiteralPath $_))
                {
                    throw "Path '$_' does not exist."
                }
                $ext = [System.IO.Path]::GetExtension($_)
                if ($ext -notin '.ps1', '.psm1', '.psd1')
                {
                    throw "Path '$_' must be a .ps1, .psm1, or .psd1 file."
                }
                return $true
            })]
        [string]
        $Path,

        [Parameter()]
        [ValidateScript({
                if (-not (Test-Path -LiteralPath $_))
                {
                    throw "Module manifest '$_' does not exist."
                }
                if ([System.IO.Path]::GetExtension($_) -ne '.psd1')
                {
                    throw "Module manifest '$_' must be a .psd1 file."
                }
                return $true
            })]
        [string]
        $ModuleManifestPath,

        # Semantic version string for PS7: SemanticVersion Class
        [Parameter()]
        [ValidateScript({
                if ($_ -notmatch '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$')
                {
                    throw "Version '$_' is not a valid semantic version (e.g. '1.2.3' or '1.2.3-preview')."
                }
                return $true
            })]
        [string]
        $Version,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AllowNonEcmaPattern
    )

    begin
    {
        $moduleInfoOverride = $null

        if ($PSBoundParameters.ContainsKey('ModuleManifestPath'))
        {
            $moduleInfoOverride = Resolve-ModuleInfo -Path $ModuleManifestPath
        }
    }

    process
    {
        $moduleInfo = Resolve-ModuleInfo -Path $Path

        if ($null -ne $moduleInfoOverride)
        {
            foreach ($key in @('ModuleName', 'Version', 'Author', 'Description', 'Psd1Path'))
            {
                $moduleInfo[$key] = $moduleInfoOverride[$key]
            }
        }

        if (-not (Test-Path -LiteralPath $moduleInfo.ScriptPath))
        {
            Write-Error "Cannot find script file '$($moduleInfo.ScriptPath)' to parse."
            return
        }

        $dscTypes = Get-DscResourceTypeDefinition -Path $moduleInfo.ScriptPath

        if ($dscTypes.Count -eq 0)
        {
            Write-Warning "No class-based DSC resources found in '$Path'."
            return
        }

        $classHelpMap = Get-ClassCommentBasedHelp -Path $moduleInfo.ScriptPath

        foreach ($entry in $dscTypes)
        {
            $typeDefinitionAst = $entry.TypeDefinitionAst
            $allTypeDefinitions = $entry.AllTypeDefinitions
            $resourceName = $typeDefinitionAst.Name
            $resourceType = "$($moduleInfo.ModuleName)/$resourceName"

            Write-Verbose "Processing DSC resource '$resourceType'"

            $capabilities = Get-DscResourceCapability -MemberAst $typeDefinitionAst.Members
            $properties = Get-DscResourceProperty -AllTypeDefinitions $allTypeDefinitions -TypeDefinitionAst $typeDefinitionAst

            $classHelp = $null
            $resourceDescription = $moduleInfo.Description
            $hasDescriptionAttribute = $false
            foreach ($prop in $properties)
            {
                if (-not [string]::IsNullOrWhiteSpace($prop.Description))
                {
                    $hasDescriptionAttribute = $true
                    break
                }
            }

            if ($classHelpMap.ContainsKey($resourceName))
            {
                $classHelp = $classHelpMap[$resourceName]

                if (-not [string]::IsNullOrWhiteSpace($classHelp.Synopsis))
                {
                    $resourceDescription = $classHelp.Synopsis
                }
                elseif (-not [string]::IsNullOrWhiteSpace($classHelp.Description))
                {
                    $resourceDescription = $classHelp.Description
                }

                $missingParams = @()
                foreach ($prop in $properties)
                {
                    if (-not $classHelp.Parameters.ContainsKey($prop.Name) -and [string]::IsNullOrWhiteSpace($prop.Description))
                    {
                        $missingParams += $prop.Name
                    }
                }

                if ($missingParams.Count -gt 0)
                {
                    Write-Warning "Class '$resourceName' comment-based help is missing .PARAMETER documentation for: $($missingParams -join ', ')"
                }
            }
            elseif (-not $hasDescriptionAttribute)
            {
                Write-Warning "No comment-based help found above class '$resourceName'. Using default descriptions."
            }

            $newEmbeddedJsonSchemaParameters = @{
                ResourceName        = $resourceType
                Properties          = $properties
                AllTypeDefinitions  = $allTypeDefinitions
                Description         = $resourceDescription
                ClassHelp           = $classHelp
                AllowNonEcmaPattern = $AllowNonEcmaPattern
                # DSC validates an exported instance against the schema for the desired state.
                AcceptUnsetValue    = $capabilities -contains 'export'
            }

            $embeddedSchema = New-EmbeddedJsonSchema @newEmbeddedJsonSchemaParameters

            $manifest = [DscAdaptedResourceManifest]::new()
            $manifest.Schema = $script:AdaptedResourceSchemaUri
            $manifest.Type = $resourceType
            $manifest.Kind = 'resource'
            $manifest.Version = if ($PSBoundParameters.ContainsKey('Version')) { $Version } else { $moduleInfo.Version }
            $manifest.Capabilities = @($capabilities)
            $manifest.Description = $resourceDescription
            $manifest.Author = $moduleInfo.Author
            $manifest.RequireAdapter = $script:DefaultAdapter
            $manifest.Path = $moduleInfo.Psd1Path
            $manifest.ManifestSchema = [DscAdaptedResourceManifestSchema]@{
                Embedded = $embeddedSchema
            }

            if ($PSCmdlet.ShouldProcess($resourceType, 'Create adapted resource manifest'))
            {
                Write-Output $manifest
            }
        }
    }
}
