<#
    .SYNOPSIS
        Registers a PowerShell function that emits a DSC resource instance.

    .DESCRIPTION
        The function Register-DscResourceFunction creates a global PowerShell function for a
        generated DSC authoring resource. The function name is derived from the DSC resource type by
        replacing the slash with a dot. The generated function accepts resource schema properties as
        parameters and emits a Microsoft.DSC.Resource object with typed property data.

    .PARAMETER Metadata
        Normalized resource metadata returned by Import-DscResourceAuthoringMetadata.

    .PARAMETER PropertyTypeName
        The generated .NET type name used for the resource instance properties.

    .EXAMPLE
        Register-DscResourceFunction -Metadata $metadata -PropertyTypeName 'DSC.Test.Company.Tool'

        Creates a Test.Company.Tool function that emits Microsoft.DSC.Resource instances.

    .OUTPUTS
        Returns the generated PowerShell function name.
#>
function Register-DscResourceFunction
{
    [CmdletBinding()]
    [OutputType([System.String])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]
        $Metadata,

        [Parameter(Mandatory = $true)]
        [System.String]
        $PropertyTypeName
    )

    $resourceType = [System.String]$Metadata['Type']
    $functionName = $resourceType -replace '/', '.'
    $propertyNames = [System.Collections.Generic.List[System.String]]::new()
    Write-Debug "Preparing generated resource function '$functionName' for DSC resource '$resourceType'."

    if ($Metadata.Contains('Schema') -and $Metadata['Schema'] -is [System.Collections.IDictionary] -and $Metadata['Schema'].Contains('properties'))
    {
        foreach ($propertyName in $Metadata['Schema']['properties'].Keys)
        {
            $propertyNames.Add([System.String]$propertyName)
        }
    }
    Write-Debug "Generated resource function '$functionName' will expose $($propertyNames.Count) schema parameter(s)."

    $parameterBlocks = [System.Collections.Generic.List[System.String]]::new()
    foreach ($propertyName in $propertyNames)
    {
        $safePropertyName = $propertyName -replace '[^A-Za-z0-9_]', '_'
        if ($safePropertyName -notmatch '^[A-Za-z_]')
        {
            $safePropertyName = "_$safePropertyName"
        }

        $validateSet = $null
        if ($Metadata.Contains('Schema') -and
            $Metadata['Schema'] -is [System.Collections.IDictionary] -and
            $Metadata['Schema'].Contains('properties') -and
            $Metadata['Schema']['properties'] -is [System.Collections.IDictionary] -and
            $Metadata['Schema']['properties'].Contains($propertyName) -and
            $Metadata['Schema']['properties'][$propertyName] -is [System.Collections.IDictionary] -and
            $Metadata['Schema']['properties'][$propertyName].Contains('enum'))
        {
            $enumValues = @($Metadata['Schema']['properties'][$propertyName]['enum'] | Where-Object -FilterScript { $null -ne $_ })
            if ($enumValues.Count -gt 0)
            {
                $quotedEnumValues = @($enumValues | ForEach-Object -Process { "'$([System.String]$_ -replace '''', '''''')'" })
                $validateSet = "    [ValidateSet($($quotedEnumValues -join ', '))]$([System.Environment]::NewLine)"
            }
        }

        $parameterBlocks.Add(@"
    [Parameter(ValueFromPipelineByPropertyName = `$true)]
$validateSet    [System.Object]`$$safePropertyName
"@)
    }

    $parameterText = if ($parameterBlocks.Count -gt 0)
    {
        ($parameterBlocks -join ",$([System.Environment]::NewLine)$([System.Environment]::NewLine)") + ','
    }
    else
    {
        ''
    }

    $quotedResourceType = "'$($resourceType -replace '''', '''''')'"
    $quotedPropertyTypeName = "'$($PropertyTypeName -replace '''', '''''')'"
    $quotedRequireAdapter = if ($Metadata.Contains('RequireAdapter') -and -not [System.String]::IsNullOrWhiteSpace([System.String]$Metadata['RequireAdapter']))
    {
        "'$([System.String]$Metadata['RequireAdapter'] -replace '''', '''''')'"
    }
    else
    {
        '$null'
    }
    $quotedProperties = ($propertyNames | ForEach-Object { "'$($_ -replace '''', '''''')'" }) -join ', '

    $functionSource = @"
[CmdletBinding()]
[OutputType([Microsoft.DSC.Resource])]
param(
$parameterText
    [Parameter()]
    [System.String]`$InstanceName,

    [Parameter()]
    [System.String[]]`$DependsOn
)

process {
    `$propertyTypeName = $quotedPropertyTypeName
    `$resourceType = $quotedResourceType
    `$resourceName = if (`$PSBoundParameters.ContainsKey('InstanceName')) { `$InstanceName } else { `$resourceType }
    `$propertyObject = New-Object -TypeName `$propertyTypeName

    foreach (`$propertyName in @($quotedProperties)) {
        `$safePropertyName = `$propertyName -replace '[^A-Za-z0-9_]', '_'
        if (`$safePropertyName -notmatch '^[A-Za-z_]') {
            `$safePropertyName = "_`$safePropertyName"
        }

        if (`$PSBoundParameters.ContainsKey(`$safePropertyName)) {
            `$propertyObject.`$safePropertyName = `$PSBoundParameters[`$safePropertyName]
        }
    }

    `$resource = [Microsoft.DSC.Resource]::new()
    `$resource.Name = `$resourceName
    `$resource.Type = `$resourceType
    `$resource.Properties = `$propertyObject
    `$resource.DependsOn = `$DependsOn

    `$requireAdapter = $quotedRequireAdapter
    if (-not [System.String]::IsNullOrWhiteSpace(`$requireAdapter)) {
        `$resource.Directives = [Microsoft.DSC.ResourceDirectives]::new()
        `$resource.Directives.RequireAdapter = `$requireAdapter
    }

    Write-Output `$resource
}
"@

    Set-Item -Path "Function:\global:$functionName" -Value ([scriptblock]::Create($functionSource))
    Write-Debug "Registered generated resource function '$functionName'."
    return $functionName
}