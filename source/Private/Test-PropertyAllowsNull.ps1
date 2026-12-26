<#
    .SYNOPSIS
        Tests whether the desired state of a DSC resource property can be null.

    .DESCRIPTION
        Decides whether the schema of a property also accepts null. The rules
        follow the schema that the PowerShell adapter of DSC generates.

        A property declares that it takes null with the [AllowNull()]
        attribute, or by being a mandatory property of a Nullable[T] type. The
        items of an array take null when the element type is Nullable[T].

        PowerShell applies [ValidateSet()] and the other validation attributes
        to the value that null converts to, which is zero for a number and the
        empty string for a string. Null is therefore only accepted when that
        value satisfies every attribute:

        - A [ValidateSet()] has to list the converted value.
        - A [ValidateRange()] has to include zero.
        - A [ValidateLength()] has to start at zero.
        - A [ValidatePattern()] has to match the empty string.
        - A Nullable[T] value with a validation attribute rejects null.
        - A null array only passes a [ValidateCount()] that starts at zero.

        PowerShell cannot convert null to an enumeration, so a property of an
        enum type never accepts null unless the type is Nullable[T].

    .PARAMETER Property
        The property hashtable produced by Add-AstProperty.

    .PARAMETER Item
        Test the items of an array property instead of the property itself.

    .PARAMETER SkipConstraint
        Accept null for every property that declares it, without looking at
        its validation attributes. A resource returns null for such a property
        when it was not set, whatever its attributes say.

    .EXAMPLE
        Test-PropertyAllowsNull -Property @{ Name = 'Comment'; TypeName = 'string'; AllowNull = $true }

        Returns $true.

    .EXAMPLE
        Test-PropertyAllowsNull -Property @{ Name = 'Limits'; TypeName = 'Nullable[int][]'; IsArray = $true } -Item

        Returns $true, because the items of the array are nullable.

    .OUTPUTS
        Returns a boolean object: $true when the schema accepts null, otherwise $false.
#>
function Test-PropertyAllowsNull
{
    [CmdletBinding()]
    [OutputType([bool])]
    param
    (
        [Parameter(Mandatory = $true)]
        [hashtable]
        $Property,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $Item,

        [Parameter()]
        [System.Management.Automation.SwitchParameter]
        $SkipConstraint
    )

    # Resolve the element type: strip an array suffix, then look for Nullable[T].
    $typeName = ([string] $Property['TypeName']).Trim()
    $isArray = $false
    if ($typeName -match '^(.+)\[\]$')
    {
        $isArray = $true
        $typeName = $Matches[1]
    }
    elseif ($typeName -match '^(?:System\.Collections\.Generic\.)?(?:I?List|IEnumerable|ICollection|HashSet)\[(.+)\]$')
    {
        $isArray = $true
        $typeName = $Matches[1]
    }

    $isNullable = $false
    if ($typeName -match '^(?:System\.)?Nullable\[(.+)\]$')
    {
        $isNullable = $true
        $typeName = $Matches[1]
    }

    $validation = @($Property['Validation'] | Where-Object { $null -ne $_ })

    if ($Item)
    {
        if (-not $isArray -or -not $isNullable)
        {
            return $false
        }

        # ValidateCount applies to the array. The other attributes apply to each item.
        $validation = @($validation | Where-Object { $_.Kind -ne 'Count' })
        $isArray = $false
    }
    elseif (-not $Property['AllowNull'] -and -not ($Property['IsMandatory'] -and $isNullable -and -not $isArray))
    {
        return $false
    }
    elseif ($isArray)
    {
        $isNullable = $false
    }

    if ($Property['IsEnum'] -and -not $Property['HasValidateSet'] -and -not $isArray -and -not $isNullable)
    {
        # PowerShell cannot convert null to an enumeration.
        return $false
    }

    if ($SkipConstraint)
    {
        return $true
    }

    $values = @($Property['EnumValues'] | Where-Object { $null -ne $_ })
    if ($Property['HasValidateSet'] -and $values.Count -gt 0)
    {
        if ($isArray -or $isNullable)
        {
            return $false
        }

        $nullType = [System.Management.Automation.PSTypeName]::new($typeName).Type
        if ($null -eq $nullType -or -not ($nullType.IsPrimitive -or $nullType.IsEnum -or
                $nullType -in @([string], [decimal], [datetime], [datetimeoffset], [guid], [timespan])))
        {
            return $false
        }

        try
        {
            $convertedNull = [System.Management.Automation.LanguagePrimitives]::ConvertTo($null, $nullType)
        }
        catch [System.Management.Automation.PSInvalidCastException]
        {
            # Some value types reject null before validation runs.
            return $false
        }

        if ($null -eq $convertedNull)
        {
            return $false
        }

        $ignoreCase = -not $Property.ContainsKey('IgnoreCase') -or $Property['IgnoreCase']
        $isValidValue = if ($ignoreCase) { $values -contains [string] $convertedNull } else { $values -ccontains [string] $convertedNull }
        if (-not $isValidValue)
        {
            return $false
        }
    }

    if ($validation.Count -eq 0)
    {
        return $true
    }

    if ($isArray)
    {
        # ValidateCount treats null as an empty array. The other attributes reject a null array.
        foreach ($entry in $validation)
        {
            $count = @($entry.Arguments)
            if ($entry.Kind -ne 'Count' -or $count.Count -ne 2 -or ($count[0] -as [int]) -ne 0)
            {
                return $false
            }
        }

        return $true
    }

    if ($isNullable)
    {
        # A nullable value with a validation attribute rejects null.
        return $false
    }

    $name = ($typeName -replace '^System\.', '').ToLowerInvariant()
    $isNumeric = $name -match '^(s?byte|u?short|u?int|u?long|u?int(16|32|64)|float|single|double|decimal)$'
    foreach ($entry in $validation)
    {
        $arguments = @($entry.Arguments)
        if ($entry.Kind -eq 'Range' -and $isNumeric)
        {
            if ($arguments.Count -eq 1 -and $arguments[0] -in @('Positive', 'Negative'))
            {
                return $false
            }

            # Only the sign of a bound matters, and a double holds the sign of every numeric bound.
            for ($index = 0; $arguments.Count -eq 2 -and $index -lt 2; $index++)
            {
                $bound = [double] 0
                if ([double]::TryParse($arguments[$index], [System.Globalization.NumberStyles]::Float, [cultureinfo]::InvariantCulture, [ref] $bound) -and
                    (($index -eq 0 -and $bound -gt 0) -or ($index -eq 1 -and $bound -lt 0)))
                {
                    return $false
                }
            }
        }
        elseif ($entry.Kind -eq 'Length' -and $name -eq 'string')
        {
            if ($arguments.Count -eq 2 -and ($arguments[0] -as [int]) -gt 0)
            {
                return $false
            }
        }
        elseif ($entry.Kind -eq 'Pattern' -and $name -eq 'string' -and $arguments.Count -eq 1)
        {
            try
            {
                $regexOptions = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
                if ($entry.Options)
                {
                    $regexOptions = [System.Text.RegularExpressions.RegexOptions] $entry.Options
                }

                if (-not [regex]::IsMatch('', $arguments[0], $regexOptions))
                {
                    return $false
                }
            }
            catch
            {
                # PowerShell reports an invalid pattern when it loads the resource.
                continue
            }
        }
    }

    return $true
}
