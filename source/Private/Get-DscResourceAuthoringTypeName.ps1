<#
    .SYNOPSIS
        Converts a DSC resource type name into a generated .NET type name.

    .DESCRIPTION
        The function Get-DscResourceAuthoringTypeName builds the generated .NET type name used for
        DSC resource property authoring. Resource type segments are split on slash and dot
        separators, sanitized into valid C# identifiers, and prefixed with the DSC namespace root.

    .PARAMETER ResourceType
        The fully qualified DSC resource type name to convert, such as
        Microsoft.Windows/Service.

    .EXAMPLE
        Get-DscResourceAuthoringTypeName -ResourceType 'Microsoft.Windows/Service'

        Returns DSC.Microsoft.Windows.Service.

    .OUTPUTS
        Returns the generated .NET type name as a string.
#>
function Get-DscResourceAuthoringTypeName
{
    [CmdletBinding()]
    [OutputType([System.String])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.String]
        $ResourceType
    )

    $segments = [System.Collections.Generic.List[System.String]]::new()
    $segments.Add('DSC')

    foreach ($segment in ($ResourceType -split '[/\.]'))
    {
        if ([System.String]::IsNullOrWhiteSpace($segment))
        {
            continue
        }

        $identifier = $segment -replace '[^A-Za-z0-9_]', '_'

        if ($identifier -notmatch '^[A-Za-z_]')
        {
            $identifier = "_$identifier"
        }

        $segments.Add($identifier)
    }

    return ($segments -join '.')
}