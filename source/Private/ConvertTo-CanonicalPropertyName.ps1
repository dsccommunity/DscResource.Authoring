<#
    .SYNOPSIS
        Converts a class property name to the name the PowerShell adapter uses.

    .DESCRIPTION
        The PowerShell adapters return the state of a resource with camelCase
        property names and DSC validates that state against the schema of the
        adapted resource manifest. The schema therefore has to use the same
        names. A leading run of capitals is lowered as one word, so an acronym
        keeps its boundary: 'IPAddress' becomes 'ipAddress' and 'URL' becomes
        'url'. A name with a character other than a letter or a digit, such as
        '_exist', is returned unchanged.

    .PARAMETER Name
        The property name as it is declared on the class.

    .EXAMPLE
        ConvertTo-CanonicalPropertyName -Name 'KeySize'

        Returns 'keySize'.

    .EXAMPLE
        ConvertTo-CanonicalPropertyName -Name 'IPAddress'

        Returns 'ipAddress'.

    .OUTPUTS
        Returns a string object with the canonical property name.
#>
function ConvertTo-CanonicalPropertyName
{
    [CmdletBinding()]
    [OutputType([string])]
    param
    (
        [Parameter(Mandatory = $true)]
        [string]
        $Name
    )

    if ($Name -cmatch '^[A-Za-z0-9]+$')
    {
        $prefix = [regex]::Match($Name, '^[A-Z]+(?=[A-Z][a-z]|[0-9]|$)|^[A-Z]').Value
        return $prefix.ToLowerInvariant() + $Name.Substring($prefix.Length)
    }

    return $Name
}
