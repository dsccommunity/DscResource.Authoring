<#
    .SYNOPSIS
        Exports a Microsoft DSC configuration document.

    .DESCRIPTION
        The function Export-DscConfigurationDocument serializes Microsoft.DSC.Configuration
        objects, or resource instances that can be wrapped in a configuration document, to JSON.
        JSON is valid YAML, so the output can be saved with a .json, .yaml, or .yml extension for
        DSC configuration document authoring workflows.

    .PARAMETER InputObject
        The configuration document or resource instances to export.

    .PARAMETER Path
        The output path for the serialized document. When omitted, the JSON text is written to the pipeline.

    .PARAMETER Depth
        The JSON serialization depth. The default is 20.

    .EXAMPLE
        $configuration | Export-DscConfigurationDocument -Path ./example.dsc.config.yaml

        Writes the configuration document as YAML-compatible JSON.

    .OUTPUTS
        Returns a string of the serialized configuration document when Path is not specified. Otherwise, returns null.
#>
function Export-DscConfigurationDocument
{
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    [OutputType([System.String])]
    param
    (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [System.Object[]]
        $InputObject,

        [Parameter()]
        [System.String]
        $Path,

        [Parameter()]
        [System.Int32]
        $Depth = 20
    )

    begin
    {
        $items = [System.Collections.Generic.List[System.Object]]::new()
    }

    process
    {
        foreach ($item in $InputObject)
        {
            $items.Add($item)
        }
    }

    end
    {
        if ($items.Count -eq 1 -and $items[0] -is [Microsoft.DSC.Configuration])
        {
            $configuration = $items[0]
        }
        else
        {
            $configuration = New-DscConfigurationDocument -Resource ([Microsoft.DSC.Resource[]]$items.ToArray())
        }

        $json = ConvertTo-DscAuthoringHashtable -InputObject $configuration | ConvertTo-Json -Depth $Depth

        if ([System.String]::IsNullOrWhiteSpace($Path))
        {
            Write-Output $json
            return
        }

        if ($PSCmdlet.ShouldProcess($Path, 'Export DSC configuration document'))
        {
            $parentPath = Split-Path -Path $Path -Parent
            if (-not [System.String]::IsNullOrWhiteSpace($parentPath) -and -not (Test-Path -LiteralPath $parentPath))
            {
                New-Item -Path $parentPath -ItemType Directory -Force | Out-Null
            }

            Set-Content -LiteralPath $Path -Value $json -Encoding utf8
        }
    }
}