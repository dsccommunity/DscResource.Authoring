<#
    .SYNOPSIS
        Adds the JSON Schema keywords for the type bounds and validation
        attributes of a scalar value to its schema.

    .DESCRIPTION
        Adds the keywords that describe an integer type, [ValidateRange()] and
        [ValidateLength()] to the schema of a property, or to the schema of the
        items of an array property. The logic follows the schema that the
        PowerShell adapter of DSC generates.

        The keywords never reject a value that PowerShell accepts. A constraint
        that JSON Schema cannot express exactly is widened or left out, and
        PowerShell validates it when DSC invokes the resource:

        - An integer type gets the bounds of its storage type, narrowed by
          [ValidateRange()].
        - A double gets the [ValidateRange()] bounds. PowerShell rounds the
          value to an integer before it compares it with integer bounds, so
          those are widened by a half.
        - Single and decimal get no bounds, because PowerShell rounds the value
          to the property type before it validates it.
        - A char is a string of one character.
        - A string gets [ValidateLength()]. PowerShell counts UTF-16 code units
          and JSON Schema counts code points, so a minimum length above one is
          not applied to a string with characters outside the Basic
          Multilingual Plane.

        [ValidateCount()] applies to an array and [ValidatePattern()] is
        emitted by ConvertTo-JsonSchemaProperty, so neither is handled here.

        With IncludeZero a range is widened to include zero. A resource
        returns zero for a number that was not set, and DSC validates an
        exported instance against this schema.

    .PARAMETER Schema
        The schema of the value. The keywords are added to it.

    .PARAMETER TypeName
        The name of the type of the value, without an array suffix and without
        a Nullable wrapper.

    .PARAMETER Validation
        The validation attributes of the property, as returned by
        Get-AstPropertyValidation.

    .PARAMETER IncludeZero
        Widen a [ValidateRange()] that excludes zero so that zero is valid.


    .EXAMPLE
        $schema = [ordered]@{ type = 'integer' }
        Add-JsonSchemaValidationKeyword -Schema $schema -TypeName 'byte'

        Adds minimum 0 and maximum 255 to $schema.

    .OUTPUTS
        Returns no object. The keywords are added to the dictionary object
        passed in the Schema parameter.
#>
function Add-JsonSchemaValidationKeyword
{
    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]
        $Schema,

        [Parameter(Mandatory = $true)]
        [string]
        $TypeName,

        [Parameter()]
        [AllowNull()]
        [AllowEmptyCollection()]
        [hashtable[]]
        $Validation,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $IncludeZero
    )

    $integerBounds = @{
        byte   = @(0, 255)
        sbyte  = @(-128, 127)
        short  = @(-32768, 32767)
        int16  = @(-32768, 32767)
        ushort = @(0, 65535)
        uint16 = @(0, 65535)
        int    = @(-2147483648, 2147483647)
        int32  = @(-2147483648, 2147483647)
        uint   = @(0, 4294967295)
        uint32 = @(0, 4294967295)
        long   = @([long]::MinValue, [long]::MaxValue)
        int64  = @([long]::MinValue, [long]::MaxValue)
        ulong  = @(0, [uint64]::MaxValue)
        uint64 = @(0, [uint64]::MaxValue)
    }

    $name = ($TypeName.Trim() -replace '^System\.', '').ToLowerInvariant()
    $invariant = [cultureinfo]::InvariantCulture
    $float = [System.Globalization.NumberStyles]::Float

    $rangeKind = $null
    $range = @()
    $rangeIsFloatingPoint = $false
    $length = @()
    foreach ($item in $Validation)
    {
        if ($null -eq $item)
        {
            continue
        }

        $arguments = @($item.Arguments)
        $types = @($item.ArgumentTypes)
        if ($item.Kind -eq 'Range' -and $arguments.Count -eq 1)
        {
            $rangeKind = @('Positive', 'NonNegative', 'Negative', 'NonPositive') | Where-Object { $_ -eq $arguments[0] }
        }
        elseif ($item.Kind -eq 'Range' -and $arguments.Count -eq 2 -and
            @($types | Where-Object { $_ -notmatch '^(S?Byte|U?Int(16|32|64)|BigInteger|Double|Decimal)$' }).Count -eq 0)
        {
            # PowerShell compares the value with decimal bounds as a decimal, which rounds a
            # double, so only an integer property can use them.
            if ($types -notcontains 'Decimal' -or $integerBounds.ContainsKey($name))
            {
                $range = $arguments
                $rangeIsFloatingPoint = $types -contains 'Double'
            }
        }
        elseif ($item.Kind -eq 'Length' -and $arguments.Count -eq 2 -and
            $null -ne ($arguments[0] -as [int]) -and $null -ne ($arguments[1] -as [int]))
        {
            $length = @([int] $arguments[0], [int] $arguments[1])
        }
    }

    if ($integerBounds.ContainsKey($name))
    {
        [decimal] $typeMinimum = $integerBounds[$name][0]
        [decimal] $typeMaximum = $integerBounds[$name][1]
        $minimum = $typeMinimum
        $maximum = $typeMaximum
        for ($index = 0; $index -lt $range.Count; $index++)
        {
            $bound = [decimal] 0
            # A bound outside the decimal range is outside every integer type, and a double
            # cannot hold every 64-bit integer, so PowerShell rounds values near large bounds.
            if (-not [decimal]::TryParse($range[$index], $float, $invariant, [ref] $bound) -or
                ($rangeIsFloatingPoint -and [System.Math]::Abs($bound) -ge 9007199254740992))
            {
                continue
            }

            if ($index -eq 0)
            {
                $minimum = [System.Math]::Max($minimum, [System.Math]::Ceiling($bound))
            }
            else
            {
                $maximum = [System.Math]::Min($maximum, [System.Math]::Floor($bound))
            }
        }

        switch ($rangeKind)
        {
            'Positive' { $minimum = [System.Math]::Max($minimum, [decimal] 1) }
            'NonNegative' { $minimum = [System.Math]::Max($minimum, [decimal] 0) }
            'Negative' { $maximum = [System.Math]::Min($maximum, [decimal] -1) }
            'NonPositive' { $maximum = [System.Math]::Min($maximum, [decimal] 0) }
        }

        if ($IncludeZero)
        {
            $minimum = [System.Math]::Min($minimum, [decimal] 0)
            $maximum = [System.Math]::Max($maximum, [decimal] 0)
        }

        # Integer types keep the bounds exact in JSON, where a decimal gets a fraction.
        $minimum = [System.Math]::Min($minimum, $typeMaximum)
        $maximum = [System.Math]::Max($maximum, $typeMinimum)
        $Schema['minimum'] = if ($minimum -gt [long]::MaxValue) { [uint64] $minimum } else { [long] $minimum }
        $Schema['maximum'] = if ($maximum -gt [long]::MaxValue) { [uint64] $maximum } else { [long] $maximum }
    }
    elseif ($name -eq 'double')
    {
        switch ($rangeKind)
        {
            'Positive' { $Schema[$(if ($IncludeZero) { 'minimum' } else { 'exclusiveMinimum' })] = 0 }
            'NonNegative' { $Schema['minimum'] = 0 }
            'Negative' { $Schema[$(if ($IncludeZero) { 'maximum' } else { 'exclusiveMaximum' })] = 0 }
            'NonPositive' { $Schema['maximum'] = 0 }
        }

        for ($index = 0; $index -lt $range.Count; $index++)
        {
            $bound = [double] 0
            if (-not [double]::TryParse($range[$index], $float, $invariant, [ref] $bound))
            {
                continue
            }

            if (-not $rangeIsFloatingPoint)
            {
                # PowerShell rounds the value to the type of the integer bounds first, so a
                # value within a half of a bound can still be valid.
                if ([System.Math]::Abs($bound) -ge 4503599627370496)
                {
                    continue
                }

                $bound += if ($index -eq 0) { -0.5 } else { 0.5 }
            }

            # The limits of the type exclude nothing, and many JSON readers cannot hold them.
            if ($bound -eq $(if ($index -eq 0) { [double]::MinValue } else { [double]::MaxValue }))
            {
                continue
            }

            if ($index -eq 0)
            {
                $Schema['minimum'] = if ($IncludeZero -and $bound -gt 0) { 0 } else { $bound }
            }
            else
            {
                $Schema['maximum'] = if ($IncludeZero -and $bound -lt 0) { 0 } else { $bound }
            }
        }
    }
    elseif ($name -eq 'char')
    {
        $Schema['minLength'] = 1
        $Schema['maxLength'] = 1
    }
    elseif ($name -eq 'string' -and $length.Count -eq 2)
    {
        if ($length[0] -eq 1)
        {
            $Schema['minLength'] = 1
        }
        elseif ($length[0] -gt 1)
        {
            $Schema['anyOf'] = @(
                [ordered]@{ minLength = $length[0] }
                [ordered]@{ pattern = '[^\x00-\uFFFF]' }
            )
        }

        $Schema['maxLength'] = $length[1]
    }
}
