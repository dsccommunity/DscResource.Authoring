<#
    .SYNOPSIS
        Converts a PowerShell type name to its JSON Schema type definition.

    .DESCRIPTION
        Maps a PowerShell type name to an ordered hashtable describing the
        equivalent JSON Schema type. The name may be written the short way
        ('string', 'int', 'bool') or fully qualified ('System.String',
        'System.Boolean'), wrapped in 'Nullable[T]' or 'System.Nullable[T]',
        declared as an array ('string[]', 'System.String[]') or as a generic
        list ('System.Collections.Generic.List[string]'). Nullable types map to
        their inner type, arrays and lists map to a JSON array of the element
        type, credentials map to a reference to the shared PSCredential
        definition, and types that serialize as an object but also accept a
        string ('timespan', 'version') map to both. Secure strings and
        credentials are marked as writeOnly, so DSC does not compare them and
        hides their value. An unknown type maps to an
        empty schema that accepts any value, because the JSON representation of
        the type is not known and PowerShell validates the value when DSC
        invokes the resource.

    .PARAMETER TypeName
        The PowerShell type name to convert.

    .PARAMETER ForOutput
        Describe the value a resource returns instead of the value it accepts.
        Nullable types then also accept null, and secure strings and
        credentials map to an object.

    .EXAMPLE
        ConvertTo-JsonSchemaType -TypeName 'bool'

        Returns @{ type = 'boolean' }.

    .EXAMPLE
        ConvertTo-JsonSchemaType -TypeName 'System.Nullable[System.Int32]'

        Returns @{ type = 'integer' }.

    .EXAMPLE
        ConvertTo-JsonSchemaType -TypeName 'System.String[]'

        Returns @{ type = 'array'; items = @{ type = 'string' } }.

    .OUTPUTS
        Returns an ordered hashtable object describing the JSON Schema type.
#>
function ConvertTo-JsonSchemaType
{
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param
    (
        [Parameter(Mandatory = $true)]
        [string]
        $TypeName,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $ForOutput
    )

    $name = $TypeName.Trim()

    # Nullable[T] and System.Nullable[T] describe the inner type. An array of a nullable type,
    # such as Nullable[int][], is handled as an array first.
    if ($name -notmatch '\[\]$' -and $name -match '^(?:System\.)?Nullable\[(.+)\]$')
    {
        $innerType = ConvertTo-JsonSchemaType -TypeName $Matches[1] -ForOutput:$ForOutput
        if ($ForOutput -and $innerType.Contains('type') -and $innerType['type'] -notcontains 'null')
        {
            $innerType['type'] = @($innerType['type']) + 'null'
        }

        return $innerType
    }

    # Arrays like string[] or System.String[].
    if ($name -match '^(.+)\[\]$')
    {
        $innerType = ConvertTo-JsonSchemaType -TypeName $Matches[1] -ForOutput:$ForOutput
        $arrayType = [ordered]@{ type = 'array'; items = $innerType }
        if ($innerType['writeOnly'])
        {
            # DSC looks for the keyword on the property itself.
            $arrayType['writeOnly'] = $true
        }

        return $arrayType
    }

    # Generic collections like System.Collections.Generic.List[string].
    if ($name -match '^(?:System\.Collections\.Generic\.)?(?:I?List|IEnumerable|ICollection|HashSet)\[(.+)\]$')
    {
        $innerType = ConvertTo-JsonSchemaType -TypeName $Matches[1] -ForOutput:$ForOutput
        $arrayType = [ordered]@{ type = 'array'; items = $innerType }
        if ($innerType['writeOnly'])
        {
            # DSC looks for the keyword on the property itself.
            $arrayType['writeOnly'] = $true
        }

        return $arrayType
    }

    # Generic dictionaries like System.Collections.Generic.Dictionary[string, string].
    if ($name -match '^(?:System\.Collections\.Generic\.)?I?Dictionary\[.+\]$')
    {
        return [ordered]@{ type = 'object' }
    }

    # Fully qualified names such as System.Boolean map through their short name.
    $shortName = ($name -split '\.')[-1]

    switch ($shortName)
    {
        'string' { return [ordered]@{ type = 'string' } }
        'char' { return [ordered]@{ type = 'string' } }
        'guid' { return [ordered]@{ type = 'string' } }
        'uri' { return [ordered]@{ type = 'string' } }
        # These accept a string as input but serialize as an object in the state a resource returns.
        'timespan' { return [ordered]@{ type = @('string', 'object') } }
        'version' { return [ordered]@{ type = @('string', 'object') } }
        'securestring'
        {
            if ($ForOutput)
            {
                return [ordered]@{ type = 'object'; writeOnly = $true }
            }

            return [ordered]@{ type = 'string'; writeOnly = $true }
        }
        'int' { return [ordered]@{ type = 'integer' } }
        'int16' { return [ordered]@{ type = 'integer' } }
        'short' { return [ordered]@{ type = 'integer' } }
        'int32' { return [ordered]@{ type = 'integer' } }
        'int64' { return [ordered]@{ type = 'integer' } }
        'long' { return [ordered]@{ type = 'integer' } }
        'uint16' { return [ordered]@{ type = 'integer' } }
        'ushort' { return [ordered]@{ type = 'integer' } }
        'uint32' { return [ordered]@{ type = 'integer' } }
        'uint' { return [ordered]@{ type = 'integer' } }
        'uint64' { return [ordered]@{ type = 'integer' } }
        'ulong' { return [ordered]@{ type = 'integer' } }
        'byte' { return [ordered]@{ type = 'integer' } }
        'sbyte' { return [ordered]@{ type = 'integer' } }
        'double' { return [ordered]@{ type = 'number' } }
        'float' { return [ordered]@{ type = 'number' } }
        'single' { return [ordered]@{ type = 'number' } }
        'decimal' { return [ordered]@{ type = 'number' } }
        'bool' { return [ordered]@{ type = 'boolean' } }
        'boolean' { return [ordered]@{ type = 'boolean' } }
        'switch' { return [ordered]@{ type = 'boolean' } }
        'switchparameter' { return [ordered]@{ type = 'boolean' } }
        'hashtable' { return [ordered]@{ type = 'object' } }
        'ordereddictionary' { return [ordered]@{ type = 'object' } }
        'idictionary' { return [ordered]@{ type = 'object' } }
        'datetime' { return [ordered]@{ type = 'string'; format = 'date-time' } }
        'datetimeoffset' { return [ordered]@{ type = 'string'; format = 'date-time' } }
        'ciminstance' { return [ordered]@{ type = 'object' } }
        'pscredential'
        {
            if ($ForOutput)
            {
                return [ordered]@{ type = 'object'; writeOnly = $true }
            }

            return [ordered]@{ '$ref' = '#/$defs/PSCredential'; writeOnly = $true }
        }
        'object' { return [ordered]@{} }
        'psobject' { return [ordered]@{} }
        'pscustomobject' { return [ordered]@{} }
        default
        {
            # The JSON representation of an unknown type is not known, so accept any value.
            return [ordered]@{}
        }
    }
}
