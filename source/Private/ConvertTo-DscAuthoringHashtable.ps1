<#
    .SYNOPSIS
        Converts authoring objects to hashtables for serialization.

    .DESCRIPTION
        The function ConvertTo-DscAuthoringHashtable recursively converts Microsoft DSC authoring
        objects, expressions, dictionaries, custom objects, and enumerable values into plain
        PowerShell objects that can be serialized into a DSC configuration document.

        Objects with a parameterless ToHashtable() method are converted by calling that
        method. Microsoft.DSC.Expression objects are serialized as their expression text.

    .PARAMETER InputObject
        The object or object graph to normalize for serialization. Null input is allowed
        and returns null.

    .EXAMPLE
        ConvertTo-DscAuthoringHashtable -InputObject $configuration

        Converts a Microsoft.DSC.Configuration instance into a hashtable graph suitable
        for ConvertTo-Json.

    .OUTPUTS
        Returns an ordered dictionary, hashtable, array, scalar value, or null, depending on the input object.
#>
function ConvertTo-DscAuthoringHashtable
{
    [CmdletBinding()]
    [OutputType([System.Collections.Hashtable])]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    [OutputType([System.Object[]])]
    [OutputType([System.Object])]
    param
    (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [AllowNull()]
        [System.Object]
        $InputObject
    )

    process
    {
        if ($null -eq $InputObject)
        {
            return $null
        }

        if ($InputObject -is [Microsoft.DSC.Expression])
        {
            return $InputObject.Value
        }

        $toHashtable = $InputObject.GetType().GetMethod('ToHashtable', [System.Type]::EmptyTypes)
        if ($null -ne $toHashtable)
        {
            return $toHashtable.Invoke($InputObject, $null)
        }

        if ($InputObject -is [System.Collections.IDictionary])
        {
            $result = [ordered]@{}
            foreach ($key in $InputObject.Keys)
            {
                $result[$key] = ConvertTo-DscAuthoringHashtable -InputObject $InputObject[$key]
            }

            return $result
        }

        if ($InputObject -is [PSCustomObject])
        {
            $result = [ordered]@{}
            foreach ($property in $InputObject.PSObject.Properties)
            {
                $result[$property.Name] = ConvertTo-DscAuthoringHashtable -InputObject $property.Value
            }

            return $result
        }

        if ($InputObject -is [System.Collections.IEnumerable] -and $InputObject -isnot [System.String])
        {
            $items = [System.Collections.Generic.List[System.Object]]::new()
            foreach ($item in $InputObject)
            {
                $items.Add((ConvertTo-DscAuthoringHashtable -InputObject $item))
            }

            return @($items)
        }

        return $InputObject
    }
}