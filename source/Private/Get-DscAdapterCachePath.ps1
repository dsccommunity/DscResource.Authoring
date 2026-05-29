<#
    .SYNOPSIS
        Gets known DSC PowerShell adapter cache paths.

    .DESCRIPTION
        The function Get-DscAdapterCachePath returns the platform-specific cache paths used by the
        Microsoft.Adapter/PowerShell and Microsoft.Adapter/WindowsPowerShell DSC adapters. The
        function only calculates the well-known locations; it does not create, refresh, or validate
        the cache files.

    .PARAMETER Adapter
        The adapter cache path set to return. Specify PowerShell for PSAdapterCache.json,
        WindowsPowerShell for WindowsPSAdapterCache.json, or All for both known paths.

    .EXAMPLE
        Get-DscAdapterCachePath -Adapter All

        Returns every known PowerShell DSC adapter cache path for the current platform.

    .OUTPUTS
        Returns one or more file paths as strings.
#>
function Get-DscAdapterCachePath
{
    [CmdletBinding()]
    [OutputType([System.String])]
    param
    (
        [Parameter()]
        [ValidateSet('PowerShell', 'WindowsPowerShell', 'All')]
        [System.String]
        $Adapter = 'All'
    )

    $paths = [System.Collections.Generic.List[System.String]]::new()

    if ($Adapter -in @('PowerShell', 'All'))
    {
        if ($IsWindows -or $env:LOCALAPPDATA)
        {
            $paths.Add((Join-Path -Path $env:LOCALAPPDATA -ChildPath 'dsc\PSAdapterCache.json'))
        }
        elseif ($env:HOME)
        {
            $paths.Add((Join-Path -Path $env:HOME -ChildPath '.dsc/PSAdapterCache.json'))
        }
    }

    if ($Adapter -in @('WindowsPowerShell', 'All') -and $env:LOCALAPPDATA)
    {
        $paths.Add((Join-Path -Path $env:LOCALAPPDATA -ChildPath 'dsc\WindowsPSAdapterCache.json'))
    }

    foreach ($path in $paths | Select-Object -Unique)
    {
        Write-Output $path
    }
}