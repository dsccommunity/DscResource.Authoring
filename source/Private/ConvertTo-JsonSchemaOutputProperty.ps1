<#
    .SYNOPSIS
        Converts a DSC resource property into the JSON schema of the value a
        resource returns for it.

    .DESCRIPTION
        Produces the ordered hashtable that describes one property in the
        'x-dsc-outputSchema' keyword of an adapted resource schema. DSC
        validates the state a resource returns against that keyword in place of
        the schema for the desired state.

        The schema describes the type only. Validation attributes do not apply
        to the actual state, an enum is returned as its name and a class as an
        object. A property that is not a key also accepts null, because a
        resource can leave it unset.

    .PARAMETER Property
        The property hashtable produced by Add-AstProperty.

    .EXAMPLE
        ConvertTo-JsonSchemaOutputProperty -Property @{ Name = 'Count'; TypeName = 'int'; IsKey = $false }

        Returns @{ type = @('integer', 'null') }.

    .OUTPUTS
        Returns an ordered hashtable object describing the JSON schema of the returned value.
#>
function ConvertTo-JsonSchemaOutputProperty
{
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param
    (
        [Parameter(Mandatory = $true)]
        [hashtable]
        $Property
    )

    $itemSchema = $null
    if ($Property['ComplexTypeName'])
    {
        $itemSchema = [ordered]@{ type = 'object' }
    }
    elseif ($Property['IsEnum'])
    {
        $itemSchema = [ordered]@{ type = 'string' }
    }

    if ($null -eq $itemSchema)
    {
        $schemaProperty = ConvertTo-JsonSchemaType -TypeName $Property['TypeName'] -ForOutput
    }
    elseif ($Property['IsArray'])
    {
        $schemaProperty = [ordered]@{ type = 'array'; items = $itemSchema }
    }
    else
    {
        $schemaProperty = $itemSchema
    }

    if (-not $Property['IsKey'] -and $schemaProperty.Contains('type') -and $schemaProperty['type'] -notcontains 'null')
    {
        $schemaProperty['type'] = @($schemaProperty['type']) + 'null'
    }

    if ($Property['IsNotConfigurable'])
    {
        $schemaProperty['readOnly'] = $true
    }

    return $schemaProperty
}
