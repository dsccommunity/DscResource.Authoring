<#
    .SYNOPSIS
        Reads the default value of a class property from its initializer.

    .DESCRIPTION
        Returns the constant a class property is initialized with, such as
        'Present' in '[string] $Ensure = ''Present''', so it can be emitted as
        the default keyword of the JSON schema. A member of an enumeration,
        such as [Ensure]::Present, is returned as the name of the member.

        Nothing is returned when the property has no initializer, when the
        initializer is $null, or when it is not a constant, such as a command
        or a method call. The value is then only known when the resource runs.

    .PARAMETER PropertyAst
        The property member AST to read.

    .PARAMETER AllTypeDefinitions
        All type definition AST nodes discovered in the script. Used to
        recognize an enumeration that is defined in the same file.

    .EXAMPLE
        Get-AstPropertyDefaultValue -PropertyAst $propertyAst

        Returns 'Present' for the property '[string] $Ensure = ''Present'''.

    .OUTPUTS
        Returns the default value as a string, number, boolean or array
        object, or nothing.
#>
function Get-AstPropertyDefaultValue
{
    [CmdletBinding()]
    [OutputType([System.Object])]
    [OutputType([System.Object[]])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.PropertyMemberAst]
        $PropertyAst,

        [Parameter()]
        [System.Management.Automation.Language.TypeDefinitionAst[]]
        $AllTypeDefinitions
    )

    $expression = $PropertyAst.InitialValue
    if ($null -eq $expression)
    {
        return
    }

    # An enumeration member such as [Ensure]::Present. The enumeration can be defined in the
    # parsed file, where it cannot be loaded, so the name of the member is the value.
    if ($expression -is [System.Management.Automation.Language.MemberExpressionAst] -and
        $expression -isnot [System.Management.Automation.Language.InvokeMemberExpressionAst] -and
        $expression.Static -and $expression.Expression -is [System.Management.Automation.Language.TypeExpressionAst] -and
        $expression.Member -is [System.Management.Automation.Language.StringConstantExpressionAst])
    {
        $member = $expression.Member.Value
        $type = $null
        try
        {
            $type = $expression.Expression.TypeName.GetReflectionType()
        }
        catch
        {
            $type = $null
        }

        if ($null -eq $type)
        {
            $typeName = $expression.Expression.TypeName.Name
            if ($AllTypeDefinitions | Where-Object { $_.Name -eq $typeName -and $_.IsEnum })
            {
                return $member
            }

            return
        }

        if ($type.IsEnum)
        {
            return $member
        }

        if (($type.IsPrimitive -or $type -eq [decimal]) -and $member -in @('MinValue', 'MaxValue'))
        {
            return $type::$member
        }

        return
    }

    try
    {
        $value = $expression.SafeGetValue()
    }
    catch
    {
        # The initializer is not a constant.
        return
    }

    if ($null -eq $value)
    {
        return
    }

    if ($value -is [array])
    {
        return , $value
    }

    return $value
}
