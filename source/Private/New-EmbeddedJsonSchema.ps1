<#
    .SYNOPSIS
        Builds the embedded JSON schema for a class-based DSC resource.

    .DESCRIPTION
        The function New-EmbeddedJsonSchema produces an ordered hashtable representing the embedded
        JSON Schema document for an adapted resource manifest. The schema describes the DSC resource
        properties and their required-ness, and uses descriptions from the supplied class
        comment-based help when available.

    .PARAMETER ResourceName
        The fully-qualified resource type name (for example 'MyModule/MyResource')
        used as the schema title.

    .PARAMETER Properties
        The list of property hashtables produced by Get-DscResourceProperty.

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
#>
function New-EmbeddedJsonSchema
{
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.String]
        $ResourceName,

        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [System.Collections.Generic.List[System.Collections.Hashtable]]
        $Properties,

        [Parameter()]
        [System.String]
        $Description,

        [Parameter()]
        [System.Collections.Hashtable]
        $ClassHelp,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $AllowNonEcmaPattern
    )

    $schemaProperties = [ordered]@{}
    $requiredList = [System.Collections.Generic.List[string]]::new()

    foreach ($prop in $Properties)
    {
        $schemaProp = [ordered]@{}

        if ($prop.EnumValues)
        {
            $schemaProp['type'] = 'string'
            $schemaProp['enum'] = $prop.EnumValues
        }
        else
        {
            $jsonType = ConvertTo-JsonSchemaType -TypeName $prop.TypeName
            foreach ($key in $jsonType.Keys)
            {
                $schemaProp[$key] = $jsonType[$key]
            }
        }

        $schemaProp['title'] = $prop.Name

        if (-not $prop.EnumValues -and $prop.PatternValue)
        {
            if ($AllowNonEcmaPattern -or (Test-IsEcmaCompatiblePattern -Pattern $prop.PatternValue))
            {
                $schemaProp['pattern'] = $prop.PatternValue
            }
            else
            {
                Write-Warning "Property '$($prop.Name)': ValidatePattern value contains .NET-specific regex constructs that are not ECMA 262 compatible and will not be emitted. Use -AllowNonEcmaPattern to override."
            }
        }

        if ($prop.IsNotConfigurable)
        {
            $schemaProp['readOnly'] = $true
        }

        if ($ClassHelp -and $ClassHelp.Parameters.ContainsKey($prop.Name))
        {
            $schemaProp['description'] = $ClassHelp.Parameters[$prop.Name]
        }
        else
        {
            $schemaProp['description'] = "The $($prop.Name) property."
        }

        $schemaProperties[$prop.Name] = $schemaProp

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

    if (-not [string]::IsNullOrEmpty($Description))
    {
        $schema['description'] = $Description
    }

    if ($PSCmdlet.ShouldProcess($ResourceName, 'Create embedded JSON schema'))
    {
        return $schema
    }
}
