<#
    .SYNOPSIS
        Imports DSC resources for configuration document authoring.

    .DESCRIPTION
        The function Import-DscAuthoringResource reads DSC resource metadata from manifests,
        preloaded metadata, adapter cache files, or dsc.exe discovery, generates .NET property
        types, and creates resource functions that emit Microsoft.DSC.Resource instances.

        This command intentionally avoids the resource import command name used by
        PSDesiredStateConfiguration.

    .PARAMETER Path
        A manifest file or directory containing DSC resource manifests.

    .PARAMETER Metadata
        Preloaded resource metadata to register.

    .PARAMETER IncludeAdapterCache
        Includes existing PowerShell adapter cache files when importing metadata.

    .PARAMETER AdapterCachePath
        Explicit adapter cache files to read.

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

    .PARAMETER PassThru
        Returns registration information for generated types and functions.

    .EXAMPLE
        Import-DscAuthoringResource -Path ./resources -Recurse

        Imports command-based DSC resources from manifests below the resources folder.

    .OUTPUTS
        Returns registration information when PassThru is specified.
#>
function Import-DscAuthoringResource
{
    [CmdletBinding(DefaultParameterSetName = 'Path')]
    [OutputType([System.Management.Automation.PSCustomObject])]
    param
    (
        [Parameter(ParameterSetName = 'Path', ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
        [Alias('FullName')]
        [System.String[]]
        $Path,

        [Parameter(Mandatory = $true, ParameterSetName = 'Metadata', ValueFromPipeline = $true)]
        [System.Object[]]
        $Metadata,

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
        $Adapter,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $PassThru
    )

    begin
    {
        $metadataItems = [System.Collections.Generic.List[System.Object]]::new()
        Write-Debug 'Starting DSC authoring resource import.'
    }

    process
    {
        if ($PSCmdlet.ParameterSetName -eq 'Metadata')
        {
            Write-Debug "Import-DscAuthoringResource received metadata from the pipeline. Count: $(@($Metadata).Count)."
            foreach ($item in $Metadata)
            {
                $metadataItems.Add($item)
            }
        }
        elseif ($PSCmdlet.ParameterSetName -eq 'DscExecutable')
        {
            Write-Debug "Import-DscAuthoringResource importing metadata from dsc.exe. UseDscExecutable: $($UseDscExecutable.IsPresent). ResourceType: '$ResourceType'. Adapter: '$Adapter'."
            foreach ($item in Import-DscResourceAuthoringMetadata -UseDscExecutable -DscExecutablePath $DscExecutablePath -ResourceType $ResourceType -Adapter $Adapter)
            {
                Write-Debug "Import-DscAuthoringResource collected metadata for resource type '$($item.Type)' from dsc.exe."
                $metadataItems.Add($item)
            }
        }
        else
        {
            Write-Debug "Import-DscAuthoringResource importing metadata from paths. Path count: $(@($Path).Count). Recurse: $($Recurse.IsPresent). IncludeAdapterCache: $($IncludeAdapterCache.IsPresent). ResolveSchemaCommand: $($ResolveSchemaCommand.IsPresent)."
            $metadataParameters = @{
                IncludeAdapterCache = $IncludeAdapterCache
                ResolveSchemaCommand = $ResolveSchemaCommand
                Recurse             = $Recurse
            }

            if ($Path)
            {
                $metadataParameters['Path'] = $Path
            }

            if ($AdapterCachePath)
            {
                $metadataParameters['AdapterCachePath'] = $AdapterCachePath
            }

            foreach ($item in Import-DscResourceAuthoringMetadata @metadataParameters)
            {
                Write-Debug "Import-DscAuthoringResource collected metadata for resource type '$($item.Type)'."
                $metadataItems.Add($item)
            }
        }
    }

    end
    {
        Write-Debug "Registering $($metadataItems.Count) DSC authoring metadata item(s)."
        $registrations = $metadataItems | Register-DscResourceAuthoringType
        Write-Debug "Finished registering $(@($registrations).Count) DSC authoring resource type(s)."
        if ($PassThru.IsPresent)
        {
            Write-Output $registrations
        }
    }
}