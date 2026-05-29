<#
    .SYNOPSIS
        Discovers DSC resource authoring metadata through dsc.exe.

    .DESCRIPTION
        The function Invoke-DscResourceDiscovery calls dsc resource list and converts each returned
        resource into the normalized metadata shape consumed by Register-DscResourceAuthoringType.
        Discovery uses the schema data returned by dsc resource list when available and does not
        make additional per-resource schema calls.

    .PARAMETER DscExecutablePath
        The dsc executable or command name to invoke. Defaults to dsc.

    .PARAMETER ResourceType
        Optional resource type or wildcard pattern to pass to dsc resource list.

    .PARAMETER Adapter
        Optional adapter type to pass to dsc resource list.

    .EXAMPLE
        Invoke-DscResourceDiscovery -ResourceType 'Microsoft/OSInfo'

        Discovers authoring metadata for Microsoft/OSInfo by invoking dsc.exe.

    .OUTPUTS
        Returns normalized resource metadata objects.
#>
function Invoke-DscResourceDiscovery
{
    [CmdletBinding()]
    [OutputType([System.Management.Automation.PSCustomObject])]
    param
    (
        [Parameter()]
        [System.String]
        $DscExecutablePath = 'dsc',

        [Parameter()]
        [System.String]
        $ResourceType,

        [Parameter()]
        [System.String]
        $Adapter
    )

    $discovery = [DscExecutableResourceDiscovery]::new($DscExecutablePath)
    foreach ($metadata in $discovery.GetResourceMetadata($ResourceType, $Adapter))
    {
        Write-Output $metadata
    }
}
