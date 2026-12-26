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

        The schema follows what the PowerShell adapters and DSC expect of an
        adapted resource. Property names are the canonical (camelCase) names
        the adapter returns, the adapter-owned '_inDesiredState' property is
        declared, 'x-dsc-getRequired' lists the key properties and
        'x-dsc-outputSchema' describes the state the resource returns.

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

    .PARAMETER AcceptUnsetValue
        The resource can export instances. DSC validates an exported instance
        against the schema for the desired state, so the schema then also
        accepts the value of a property that was not set: zero for an optional
        number and null for a property that declares it.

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
        $AllowNonEcmaPattern,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AcceptUnsetValue
    )

    $schemaProperties = [ordered]@{}
    $requiredList = [System.Collections.Generic.List[string]]::new()
    $definitions = [ordered]@{}

    $outputProperties = [ordered]@{}
    $keyList = [System.Collections.Generic.List[string]]::new()

    foreach ($prop in $Properties)
    {
        # The adapter returns state with canonical (camelCase) names and DSC validates that
        # state against this schema, so the schema uses the same names.
        $propertyName = ConvertTo-CanonicalPropertyName -Name $prop.Name

        $schemaProperties[$propertyName] = ConvertTo-JsonSchemaProperty -Property $prop -AllTypeDefinitions $AllTypeDefinitions `
            -Definitions $definitions -ClassHelp $ClassHelp -AllowNonEcmaPattern:$AllowNonEcmaPattern -AcceptUnsetValue:$AcceptUnsetValue
        $outputProperties[$propertyName] = ConvertTo-JsonSchemaOutputProperty -Property $prop

        if ($prop.IsMandatory -and $propertyName -cnotin $requiredList)
        {
            $requiredList.Add($propertyName)
        }

        if ($prop.IsKey -and $propertyName -cnotin $keyList)
        {
            $keyList.Add($propertyName)
        }
    }

    # The adapter adds this property to the result of a test operation. A schema that rejects
    # additional properties has to declare it.
    if (-not $schemaProperties.Contains('_inDesiredState'))
    {
        $schemaProperties['_inDesiredState'] = [ordered]@{
            type        = 'boolean'
            readOnly    = $true
            title       = 'In desired state'
            description = 'Indicates whether the instance is in the desired state. DSC returns this property for the test operation.'
        }
        $outputProperties['_inDesiredState'] = [ordered]@{
            type     = 'boolean'
            readOnly = $true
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

    # A get operation only needs the key properties to find the instance.
    $schema['x-dsc-getRequired'] = @($keyList)

    # DSC validates the state a resource returns against this schema in place of the schema for
    # the desired state. It describes types only, because a resource can return null for a
    # property it did not set and validation attributes do not apply to actual state.
    $schema['x-dsc-outputSchema'] = [ordered]@{
        type                 = 'object'
        required             = @($keyList)
        additionalProperties = $false
        properties           = $outputProperties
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
