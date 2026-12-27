<#
    .SYNOPSIS
        Recursively converts PSCustomObject and array structures to hashtables.

    .DESCRIPTION
        Walks the supplied object and converts every PSCustomObject into an
        ordered hashtable, every IDictionary into an ordered hashtable, and
        every IList into an array, recursing into the values. Scalar values
        and null are returned unchanged. Useful for normalizing the output of
        ConvertFrom-Json before consuming it as hashtables.

    .PARAMETER InputObject
        The object or structure to recursively convert to a hashtable.

    .EXAMPLE
        $parsed = ConvertFrom-Json -InputObject $jsonContent
        $hashtable = ConvertTo-Hashtable -InputObject $parsed

        Converts the PSCustomObject graph produced by ConvertFrom-Json into
        nested ordered hashtables.

    .OUTPUTS
        Returns an ordered hashtable object for dictionaries and PSCustomObjects,
        an array for lists, and the unchanged object for scalar values and null.
#>
function ConvertTo-Hashtable
{
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    [OutputType([System.Object[]])]
    [OutputType([System.Object])]
    param
    (
        [Parameter(Mandatory = $true)]
        [AllowNull()]
        [object]
        $InputObject
    )

    if ($InputObject -is [System.Collections.IDictionary])
    {
        $result = [ordered]@{}
        foreach ($key in $InputObject.Keys)
        {
            $result[$key] = ConvertTo-Hashtable -InputObject $InputObject[$key]
        }
        return $result
    }

    if ($InputObject -is [PSCustomObject])
    {
        $result = [ordered]@{}
        foreach ($property in $InputObject.PSObject.Properties)
        {
            $result[$property.Name] = ConvertTo-Hashtable -InputObject $property.Value
        }
        return $result
    }

    if ($InputObject -is [System.Collections.IList])
    {
        $items = [System.Collections.Generic.List[object]]::new()
        foreach ($item in $InputObject)
        {
            $items.Add((ConvertTo-Hashtable -InputObject $item))
        }

        # The unary comma keeps PowerShell from unrolling the array on output, which turns an
        # array with one item into that item and an empty array into null.
        return , $items.ToArray()
    }

    return $InputObject
}
