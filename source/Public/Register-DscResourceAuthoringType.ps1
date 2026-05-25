<#
    .SYNOPSIS
        Registers generated .NET types and resource functions for DSC authoring.

    .DESCRIPTION
        The function Register-DscResourceAuthoringType generates a schema-backed .NET property type
        under the DSC namespace for each supplied resource metadata object. By default, the command
        also creates a PowerShell function named after the resource type, replacing the slash with a
        dot, that emits Microsoft.DSC.Resource instances.

    .PARAMETER Metadata
        Metadata objects returned by Import-DscResourceAuthoringMetadata.

    .PARAMETER NoFunction
        Skips generating resource functions and registers only .NET property types.

    .EXAMPLE
        Import-DscResourceAuthoringMetadata -Path ./registry.dsc.resource.json |
            Register-DscResourceAuthoringType

        Registers the generated DSC property type and resource function.

    .OUTPUTS
        For each metadata object, outputs a custom object with the following properties:
        - Type: The original resource type from the metadata (e.g. 'MyCompany/MyResource').
        - TypeName: The full name of the generated .NET type for the resource properties (e.g. 'Dsc.MyCompany.MyResourceProperties').
        - FunctionName: The name of the generated PowerShell function for creating resource instances (e.g. 'MyCompany.MyResource'), or null if NoFunction was specified.
#>
function Register-DscResourceAuthoringType
{
    [CmdletBinding()]
    [OutputType([System.Management.Automation.PSCustomObject])]
    param
    (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [System.Object[]]
        $Metadata,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $NoFunction
    )

    process
    {
        foreach ($metadataObject in $Metadata)
        {
            $metadataHashtable = ConvertTo-DscAuthoringHashtable -InputObject $metadataObject
            $resourceType = [System.String]$metadataHashtable['Type']
            Write-Debug "Processing DSC authoring metadata for resource type '$resourceType'."
            if ([System.String]::IsNullOrWhiteSpace($resourceType))
            {
                Write-Debug 'Skipping metadata item because the resource type is empty.'
                continue
            }

            $typeName = Get-DscResourceAuthoringTypeName -ResourceType $resourceType
            $type = $typeName -as [System.Type]
            Write-Debug "Resolved DSC resource '$resourceType' to generated type '$typeName'. Type already loaded: $($null -ne $type)."

            if ($null -eq $type)
            {
                $schema = if ($metadataHashtable.Contains('Schema') -and $metadataHashtable['Schema'] -is [System.Collections.IDictionary])
                {
                    $metadataHashtable['Schema']
                }
                else
                {
                    [ordered]@{ type = 'object'; properties = [ordered]@{} }
                }

                $schemaPropertyCount = if ($schema.Contains('properties') -and $schema['properties'] -is [System.Collections.IDictionary])
                {
                    $schema['properties'].Count
                }
                else
                {
                    0
                }
                Write-Debug "Compiling generated type '$typeName' for resource '$resourceType' with $schemaPropertyCount schema propertie(s)."

                $source = New-DscResourceAuthoringTypeSource -TypeName $typeName -Schema $schema
                Add-Type -TypeDefinition $source -Language CSharp
            }

            $functionName = $null
            if (-not $NoFunction.IsPresent)
            {
                Write-Debug "Registering generated resource function for '$resourceType'."
                $functionName = Register-DscResourceFunction -Metadata $metadataHashtable -PropertyTypeName $typeName
            }
            else
            {
                Write-Debug "Skipping generated resource function for '$resourceType' because NoFunction was specified."
            }

            [PSCustomObject]@{
                Type         = $resourceType
                TypeName     = $typeName
                FunctionName = $functionName
            }
        }
    }
}