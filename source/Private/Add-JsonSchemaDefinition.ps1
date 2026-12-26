<#
    .SYNOPSIS
        Adds the JSON schema definition of a complex class type to the $defs dictionary.

    .DESCRIPTION
        Builds an object schema for a class defined in the parsed file and
        stores it in the supplied definitions dictionary under the class name,
        so properties can reference it with '#/$defs/<Name>'. The schema lists
        the [DscProperty()] members of the class and its base classes. A class
        without [DscProperty()] members contributes all of its public instance
        properties instead. Definitions carry no required list so that nested
        values stay as permissive as the class itself. Nested complex types are
        added recursively and self-referencing types are guarded against.

    .PARAMETER Name
        The name of the class to describe.

    .PARAMETER AllTypeDefinitions
        All type definition AST nodes discovered in the script. Used to find the
        class and to resolve its base classes and nested types.

    .PARAMETER Definitions
        The ordered dictionary that collects shared definitions for the $defs
        keyword of the embedded schema.

    .PARAMETER AllowNonEcmaPattern
        When specified, [ValidatePattern()] values containing .NET-specific
        regex constructs are still emitted as the pattern keyword.

    .PARAMETER AcceptUnsetValue
        The resource can export instances. The definition then accepts a
        nested object the way the adapter returns it, see
        ConvertTo-JsonSchemaProperty.

    .EXAMPLE
        $definitions = [ordered]@{}
        Add-JsonSchemaDefinition -Name 'Segment' -AllTypeDefinitions $allTypes -Definitions $definitions

        Adds the definition of the Segment class to $definitions.

    .OUTPUTS
        Returns no object. The definition is added to the ordered dictionary
        object passed in the Definitions parameter.
#>
function Add-JsonSchemaDefinition
{
    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory = $true)]
        [string]
        $Name,

        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.TypeDefinitionAst[]]
        $AllTypeDefinitions,

        [Parameter(Mandatory = $true)]
        [System.Collections.Specialized.OrderedDictionary]
        $Definitions,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AllowNonEcmaPattern,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AcceptUnsetValue
    )

    if ($Definitions.Contains($Name))
    {
        return
    }

    $typeAst = @($AllTypeDefinitions | Where-Object { $_.Name -eq $Name -and $_.IsClass })
    if ($typeAst.Count -eq 0)
    {
        return
    }

    # The placeholder stops a type that references itself from recursing forever.
    $Definitions[$Name] = $null

    $properties = [System.Collections.Generic.List[hashtable]]::new()
    Add-AstProperty -AllTypeDefinitions $AllTypeDefinitions -TypeAst $typeAst[0] -Properties $properties

    if ($properties.Count -eq 0)
    {
        Add-AstProperty -AllTypeDefinitions $AllTypeDefinitions -TypeAst $typeAst[0] -Properties $properties -AllProperties
    }

    $schemaProperties = [ordered]@{}
    foreach ($property in $properties)
    {
        $schemaProperties[$property.Name] = ConvertTo-JsonSchemaProperty -Property $property -AllTypeDefinitions $AllTypeDefinitions `
            -Definitions $Definitions -AllowNonEcmaPattern:$AllowNonEcmaPattern -NestedValue -AcceptUnsetValue:$AcceptUnsetValue
    }

    $Definitions[$Name] = [ordered]@{
        type                 = 'object'
        additionalProperties = $false
        properties           = $schemaProperties
    }
}
