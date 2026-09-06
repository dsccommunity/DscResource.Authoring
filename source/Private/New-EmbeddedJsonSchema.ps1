<#
    .SYNOPSIS
        Builds the embedded JSON schema for a class-based DSC resource.

    .DESCRIPTION
        Produces an ordered hashtable representing the embedded JSON Schema
        document for an adapted resource manifest. The schema describes the
        DSC resource properties and their required-ness, and uses descriptions
        from the supplied class comment-based help when available. Complex
        class types and credentials are emitted once under the $defs keyword
        and referenced from the properties that use them.

    .PARAMETER ResourceName
        The fully-qualified resource type name (for example 'MyModule/MyResource')
        used as the schema title.

    .PARAMETER Properties
        The list of property hashtables produced by Get-DscResourceProperty.

    .PARAMETER AllTypeDefinitions
        All type definition AST nodes discovered in the script. Required to
        build definitions for properties typed as a class from the same file.

    .PARAMETER Description
        Optional description to embed in the schema document.

    .PARAMETER ClassHelp
        Optional hashtable produced by Get-ClassCommentBasedHelp containing
        per-parameter descriptions to use for property descriptions.

    .PARAMETER AllowNonEcmaPattern
        When specified, `[ValidatePattern()]` values containing .NET-specific
        regex constructs (such as `\A`, `\Z`, atomic groups, or inline flags)
        are still emitted as the JSON Schema `pattern` keyword even though they
        may not be understood by ECMA 262 validators. By default such patterns
        are silently skipped and a warning is written.

    .EXAMPLE
        $schema = New-EmbeddedJsonSchema -ResourceName 'MyModule/MyResource' -Properties $properties

        Builds an embedded JSON Schema document for the given resource and
        property list using default descriptions.

    .EXAMPLE
        $schema = New-EmbeddedJsonSchema -ResourceName 'MyModule/MyResource' `
            -Properties $properties -Description 'Manages my resource.' -ClassHelp $helpMap

        Builds the schema using descriptions sourced from the class comment-based help.

    .OUTPUTS
        Returns an ordered hashtable object representing the embedded JSON Schema document.
#>
function New-EmbeddedJsonSchema
{
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param
    (
        [Parameter(Mandatory = $true)]
        [string]
        $ResourceName,

        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [System.Collections.Generic.List[hashtable]]
        $Properties,

        [Parameter()]
        [System.Management.Automation.Language.TypeDefinitionAst[]]
        $AllTypeDefinitions,

        [Parameter()]
        [string]
        $Description,

        [Parameter()]
        [hashtable]
        $ClassHelp,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AllowNonEcmaPattern
    )

    $schemaProperties = [ordered]@{}
    $requiredList = [System.Collections.Generic.List[string]]::new()
    $definitions = [ordered]@{}

    foreach ($prop in $Properties)
    {
        $schemaProperties[$prop.Name] = ConvertTo-JsonSchemaProperty -Property $prop -AllTypeDefinitions $AllTypeDefinitions `
            -Definitions $definitions -ClassHelp $ClassHelp -AllowNonEcmaPattern:$AllowNonEcmaPattern

        if ($prop.IsMandatory)
        {
            $requiredList.Add($prop.Name)
        }
    }

    $schema = [ordered]@{
        '$schema'            = $script:JsonSchemaUri
        title                = $ResourceName
        type                 = 'object'
        required             = @($requiredList)
        additionalProperties = $false
        properties           = $schemaProperties
    }

    if ($definitions.Count -gt 0)
    {
        $sortedDefinitions = [ordered]@{}
        foreach ($definitionName in ($definitions.Keys | Sort-Object))
        {
            $sortedDefinitions[$definitionName] = $definitions[$definitionName]
        }

        $schema['$defs'] = $sortedDefinitions
    }

    if (-not [string]::IsNullOrEmpty($Description))
    {
        $schema['description'] = $Description
    }

    if ($PSCmdlet.ShouldProcess($ResourceName, 'Create embedded JSON schema'))
    {
        return $schema
    }
}
