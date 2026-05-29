<#
    .SYNOPSIS
        Creates a Microsoft DSC configuration document object.

    .DESCRIPTION
        The function New-DscConfigurationDocument creates a Microsoft.DSC.Configuration object
        from resource instances and optional configuration-level metadata, parameters, variables, and
        directives.

    .PARAMETER Resource
        One or more Microsoft.DSC.Resource instances to include in the configuration document.

    .PARAMETER Parameter
        Configuration parameters to include in the document.

    .PARAMETER Variable
        Configuration variables to include in the document.

    .PARAMETER Directive
        Configuration-level directives to include in the document.

    .PARAMETER Metadata
        Metadata to include in the document.

    .EXAMPLE
        New-DscConfigurationDocument -Resource $resources

        Creates a configuration document containing the supplied resources.

    .OUTPUTS
        Returns a Microsoft.DSC.Configuration object.
#>
function New-DscConfigurationDocument
{
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    [OutputType([Microsoft.DSC.Configuration])]
    param
    (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [Microsoft.DSC.Resource[]]
        $Resource,

        [Parameter()]
        [System.Collections.IDictionary]
        $Parameter,

        [Parameter()]
        [System.Collections.IDictionary]
        $Variable,

        [Parameter()]
        [Microsoft.DSC.Directives]
        $Directive,

        [Parameter()]
        [System.Collections.IDictionary]
        $Metadata
    )

    begin
    {
        $configuration = [Microsoft.DSC.Configuration]::new()
        $configuration.Parameters = $Parameter
        $configuration.Variables = $Variable
        $configuration.Directives = $Directive

        if ($Metadata)
        {
            foreach ($key in $Metadata.Keys)
            {
                $configuration.Metadata[$key] = $Metadata[$key]
            }
        }
    }

    process
    {
        foreach ($resourceInstance in $Resource)
        {
            $configuration.Resources.Add($resourceInstance)
        }
    }

    end
    {
        if ($PSCmdlet.ShouldProcess('DSC configuration document', 'Create'))
        {
            Write-Output $configuration
        }
    }
}