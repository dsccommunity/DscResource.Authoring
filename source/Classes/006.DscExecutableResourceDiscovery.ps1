class DscExecutableResourceDiscovery
{
    [System.String] $ExecutablePath

    DscExecutableResourceDiscovery([System.String] $ExecutablePath)
    {
        if ([System.String]::IsNullOrWhiteSpace($ExecutablePath))
        {
            $this.ExecutablePath = 'dsc'
        }
        else
        {
            $this.ExecutablePath = $ExecutablePath
        }
    }

    [System.Object[]] GetResourceMetadata([System.String] $ResourceType, [System.String] $Adapter)
    {
        $arguments = [System.Collections.Generic.List[System.String]]::new()
        $arguments.Add('resource')
        $arguments.Add('list')

        if (-not [System.String]::IsNullOrWhiteSpace($ResourceType))
        {
            $arguments.Add($ResourceType)
        }

        if (-not [System.String]::IsNullOrWhiteSpace($Adapter))
        {
            $arguments.Add('--adapter')
            $arguments.Add($Adapter)
        }

        $metadataItems = [System.Collections.Generic.List[System.Object]]::new()
        foreach ($resourceInfo in $this.InvokeJson($arguments.ToArray()))
        {
            $metadata = $this.ConvertResourceInfo($resourceInfo)
            if ($null -ne $metadata)
            {
                $metadataItems.Add($metadata)
            }
        }

        return $metadataItems.ToArray()
    }

    hidden [System.Object[]] InvokeJson([System.String[]] $Arguments)
    {
        $command = Get-Command -Name $this.ExecutablePath -ErrorAction Stop
        $commandName = if ($command.CommandType -eq 'Application' -or $command.CommandType -eq 'ExternalScript')
        {
            $command.Source
        }
        else
        {
            $this.ExecutablePath
        }

        $errorPath = [System.IO.Path]::GetTempFileName()
        try
        {
            $output = & $commandName @Arguments 2> $errorPath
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
                $commandText = @($this.ExecutablePath) + @($Arguments) -join ' '
                throw "Command '$commandText' failed with exit code $exitCode. $([System.String] $errorText)"
            }

            $items = [System.Collections.Generic.List[System.Object]]::new()
            $jsonText = (@($output) | ForEach-Object -Process { [System.String] $_ }) -join [System.Environment]::NewLine

            if ([System.String]::IsNullOrWhiteSpace($jsonText))
            {
                return $items.ToArray()
            }

            try
            {
                $parsed = ConvertTo-Hashtable -InputObject $this.ConvertFromJson($jsonText)
                $this.AddJsonItem($items, $parsed)
            }
            catch
            {
                foreach ($line in @($output))
                {
                    $json = [System.String] $line
                    if ([System.String]::IsNullOrWhiteSpace($json))
                    {
                        continue
                    }

                    $parsed = ConvertTo-Hashtable -InputObject $this.ConvertFromJson($json)
                    $this.AddJsonItem($items, $parsed)
                }
            }

            return $items.ToArray()
        }
        finally
        {
            Remove-Item -LiteralPath $errorPath -ErrorAction SilentlyContinue
        }
    }

    hidden [System.Object] ConvertFromJson([System.String] $Json)
    {
        $parameters = @{
            InputObject = $Json
        }

        if ((Get-Command -Name ConvertFrom-Json).Parameters.ContainsKey('Depth'))
        {
            $parameters['Depth'] = 100
        }

        return ConvertFrom-Json @parameters
    }

    hidden [void] AddJsonItem([System.Collections.Generic.List[System.Object]] $Items, [System.Object] $Item)
    {
        if ($null -eq $Item)
        {
            return
        }

        if ($Item -is [System.Collections.IDictionary])
        {
            $Items.Add($Item)
            return
        }

        if ($Item -is [System.Collections.IEnumerable] -and $Item -isnot [System.String])
        {
            foreach ($entry in $Item)
            {
                if ($null -ne $entry)
                {
                    $Items.Add($entry)
                }
            }

            return
        }

        $Items.Add($Item)
    }

    hidden [System.Object] ConvertResourceInfo([System.Object] $ResourceInfo)
    {
        $resource = ConvertTo-Hashtable -InputObject $ResourceInfo
        if ($resource -isnot [System.Collections.IDictionary] -or -not $resource.Contains('type'))
        {
            return $null
        }

        $capabilities = [System.Collections.Generic.List[System.String]]::new()
        if ($resource.Contains('capabilities'))
        {
            foreach ($capability in @($resource['capabilities']))
            {
                if ($null -ne $capability)
                {
                    $capabilities.Add([System.String] $capability)
                }
            }
        }

        $resourceType = [System.String] $resource['type']
        $schema = $this.ResolveSchema($resource)

        return [PSCustomObject] @{
            Type           = $resourceType
            Kind           = if ($resource.Contains('kind')) { [System.String] $resource['kind'] } else { 'resource' }
            Version        = if ($resource.Contains('version')) { [System.String] $resource['version'] } else { $null }
            Description    = if ($resource.Contains('description')) { [System.String] $resource['description'] } else { $null }
            RequireAdapter = if ($resource.Contains('requireAdapter')) { [System.String] $resource['requireAdapter'] } else { $null }
            Capabilities   = [System.String[]] $capabilities
            Schema         = $schema
            SourcePath     = if ($resource.Contains('path')) { [System.String] $resource['path'] } else { $null }
            Manifest       = if ($resource.Contains('manifest')) { $resource['manifest'] } else { $null }
        }
    }

    hidden [System.Collections.IDictionary] ResolveSchema([System.Collections.IDictionary] $ResourceInfo)
    {
        if ($ResourceInfo.Contains('schema'))
        {
            $schema = $this.UnwrapSchema($ResourceInfo['schema'])
            if ($null -ne $schema)
            {
                return $schema
            }
        }

        if ($ResourceInfo.Contains('manifest') -and $ResourceInfo['manifest'] -is [System.Collections.IDictionary])
        {
            $manifest = $ResourceInfo['manifest']
            if ($manifest.Contains('schema'))
            {
                return $this.UnwrapSchema($manifest['schema'])
            }
        }

        return $null
    }

    hidden [System.Collections.IDictionary] UnwrapSchema([System.Object] $Schema)
    {
        if ($Schema -isnot [System.Collections.IDictionary])
        {
            return $null
        }

        if ($Schema.Contains('embedded') -and $Schema['embedded'] -is [System.Collections.IDictionary])
        {
            return $Schema['embedded']
        }

        if ($Schema.Contains('properties') -or $Schema.Contains('type'))
        {
            return $Schema
        }

        return $null
    }
}
