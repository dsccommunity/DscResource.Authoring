<#
    .SYNOPSIS
        Resolves a DSC resource schema command.

    .DESCRIPTION
        The function Resolve-DscResourceAuthoringSchemaCommand invokes the schema command defined
        in a DSC resource manifest and converts the JSON schema output to a hashtable. If the
        manifest does not define a schema command, the function returns null.

    .PARAMETER Manifest
        A hashtable representation of a DSC command resource manifest.

    .PARAMETER SourcePath
        The path to the manifest that supplied the schema command. When specified, the schema
        command runs from the manifest directory so relative paths behave like they do for the
        resource manifest.

    .EXAMPLE
        Resolve-DscResourceAuthoringSchemaCommand -Manifest $manifest -SourcePath $path

        Runs the schema command from the manifest and returns the parsed JSON schema.

    .OUTPUTS
        Returns a hashtable representation of the JSON schema, or null.
#>
function Resolve-DscResourceAuthoringSchemaCommand
{
    [CmdletBinding()]
    [OutputType([System.Collections.IDictionary])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]
        $Manifest,

        [Parameter()]
        [System.String]
        $SourcePath
    )

    if (-not $Manifest.Contains('schema') -or $Manifest['schema'] -isnot [System.Collections.IDictionary])
    {
        Write-Debug "Resource '$($Manifest['type'])' does not define a schema object."
        return $null
    }

    $schema = $Manifest['schema']
    if (-not $schema.Contains('command') -or $schema['command'] -isnot [System.Collections.IDictionary])
    {
        Write-Debug "Resource '$($Manifest['type'])' does not define a schema command."
        return $null
    }

    $schemaCommand = $schema['command']
    if (-not $schemaCommand.Contains('executable') -or [System.String]::IsNullOrWhiteSpace([System.String]$schemaCommand['executable']))
    {
        Write-Debug "Resource '$($Manifest['type'])' defines a schema command without an executable."
        return $null
    }

    $executable = [System.String]$schemaCommand['executable']
    $arguments = [System.Collections.Generic.List[System.String]]::new()
    if ($schemaCommand.Contains('args'))
    {
        foreach ($argument in @($schemaCommand['args']))
        {
            if ($null -ne $argument)
            {
                $arguments.Add([System.String]$argument)
            }
        }
    }

    Write-Debug "Resolving schema command for resource '$($Manifest['type'])' with executable '$executable' and $($arguments.Count) argument(s)."

    $locationChanged = $false
    $errorPath = [System.IO.Path]::GetTempFileName()
    try
    {
        if (-not [System.String]::IsNullOrWhiteSpace($SourcePath))
        {
            $sourceDirectory = Split-Path -Path $SourcePath -Parent
            if (-not [System.String]::IsNullOrWhiteSpace($sourceDirectory) -and (Test-Path -LiteralPath $sourceDirectory))
            {
                Write-Debug "Running schema command from manifest directory '$sourceDirectory'."
                Push-Location -LiteralPath $sourceDirectory
                $locationChanged = $true
            }
        }

        $output = & $executable @arguments 2> $errorPath
        $exitCode = $LASTEXITCODE
        $errorText = if (Test-Path -LiteralPath $errorPath)
        {
            Get-Content -LiteralPath $errorPath -Raw
        }
        else
        {
            $null
        }

        if ($exitCode -ne 0)
        {
            $commandText = @($executable) + @($arguments) -join ' '
            Write-Warning "Schema command '$commandText' failed with exit code $exitCode. $([System.String]$errorText)"
            return $null
        }

        $schemaJson = ($output | ForEach-Object -Process { [System.String]$_ }) -join [System.Environment]::NewLine
        Write-Debug "Schema command for resource '$($Manifest['type'])' returned $($schemaJson.Length) character(s)."
        if ([System.String]::IsNullOrWhiteSpace($schemaJson))
        {
            Write-Warning "Schema command '$executable' returned no output."
            return $null
        }

        Write-Debug "Parsing schema command output for resource '$($Manifest['type'])'."
        return ConvertTo-Hashtable -InputObject (ConvertFrom-Json -InputObject $schemaJson)
    }
    catch
    {
        Write-Warning "Failed to resolve schema command '$executable': $($_.Exception.Message)"
        return $null
    }
    finally
    {
        if ($locationChanged)
        {
            Pop-Location
        }

        Remove-Item -LiteralPath $errorPath -ErrorAction SilentlyContinue
    }
}