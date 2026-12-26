<#
    .SYNOPSIS
        Reads a ValidateRange, ValidateLength, ValidateCount or ValidatePattern
        attribute of a class property from its AST.

    .DESCRIPTION
        Returns a hashtable with the kind of the attribute, its positional
        arguments as text in the invariant culture, the type name of each
        argument and the Options argument. The attribute name may be written
        the short way, with the Attribute suffix or fully qualified.

        Returns nothing for any other attribute. When an argument is not a
        constant, a warning is written and nothing is returned, so the
        constraint is left to PowerShell.

    .PARAMETER Attribute
        The attribute AST to read.

    .PARAMETER PropertyPath
        The class and property name, used in the warning.

    .EXAMPLE
        Get-AstPropertyValidation -Attribute $attributeAst -PropertyPath 'MyResource.Port'

        Returns @{ Kind = 'Range'; Arguments = @('1', '65535'); ArgumentTypes = @('Int32', 'Int32'); Options = $null }
        for a [ValidateRange(1, 65535)] attribute.

    .OUTPUTS
        Returns a hashtable object describing the attribute, or nothing.
#>
function Get-AstPropertyValidation
{
    [CmdletBinding()]
    [OutputType([hashtable])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.AttributeAst]
        $Attribute,

        [Parameter()]
        [string]
        $PropertyPath
    )

    if ($Attribute.TypeName.Name -notmatch '^(?:System\.Management\.Automation\.)?Validate(Range|Length|Count|Pattern)(?:Attribute)?$')
    {
        return
    }

    $kind = @('Range', 'Length', 'Count', 'Pattern') | Where-Object { $_ -eq $Matches[1] }

    $readArgument = {
        param
        (
            $Expression
        )

        if ($Expression -is [System.Management.Automation.Language.MemberExpressionAst] -and
            $Expression -isnot [System.Management.Automation.Language.InvokeMemberExpressionAst] -and
            $Expression.Static -and $Expression.Expression -is [System.Management.Automation.Language.TypeExpressionAst] -and
            $Expression.Member -is [System.Management.Automation.Language.StringConstantExpressionAst])
        {
            # SafeGetValue rejects member access, but [int]::MaxValue and enumeration members are constants.
            $member = $Expression.Member.Value
            $type = $Expression.Expression.TypeName.GetReflectionType()

            if ($null -eq $type -and $Expression.Expression.TypeName.Name -match '^(?:System\.Management\.Automation\.)?ValidateRangeKind$')
            {
                # Windows PowerShell does not have this type, but the member name is all that is needed.
                return @{ Text = $member; Type = 'String' }
            }

            if ($null -eq $type -or -not ($type.IsEnum -or (($type.IsPrimitive -or $type -eq [decimal]) -and $member -in @('MinValue', 'MaxValue'))))
            {
                throw "'$($Expression.Extent.Text)' isn't a constant"
            }

            $value = $type::$member
        }
        else
        {
            $value = $Expression.SafeGetValue()
        }

        if ($value -is [double] -or $value -is [single])
        {
            return @{ Text = $value.ToString('R', [cultureinfo]::InvariantCulture); Type = $value.GetType().Name }
        }

        if ($value -is [System.IFormattable] -and $value -isnot [System.Enum])
        {
            return @{ Text = $value.ToString($null, [cultureinfo]::InvariantCulture); Type = $value.GetType().Name }
        }

        return @{ Text = [string] $value; Type = 'String' }
    }

    try
    {
        $validation = @{
            Kind          = $kind
            Arguments     = @()
            ArgumentTypes = @()
            Options       = $null
        }

        foreach ($argument in $Attribute.PositionalArguments)
        {
            $read = & $readArgument $argument
            $validation.Arguments += $read.Text
            $validation.ArgumentTypes += $read.Type
        }

        foreach ($argument in $Attribute.NamedArguments)
        {
            if ($argument.ArgumentName -eq 'Options')
            {
                $validation.Options = (& $readArgument $argument.Argument).Text
            }
        }

        return $validation
    }
    catch
    {
        Write-Warning -Message "Cannot resolve Validate$kind for '$PropertyPath': $_. PowerShell will validate this constraint."
    }
}
