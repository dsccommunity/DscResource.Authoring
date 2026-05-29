<#
    .SYNOPSIS
        Creates a DSC expression from constrained PowerShell syntax.

    .DESCRIPTION
        The function New-DscExpression transpiles a small, safe subset of PowerShell expression
        syntax into a DSC expression string. Use Invoke-DscFunction inside the script block to
        call DSC or ARM-compatible functions. The plus operator is translated to concat().

    .PARAMETER ScriptBlock
        The PowerShell script block to transpile into a DSC expression.

    .EXAMPLE
        New-DscExpression -ScriptBlock { (Invoke-DscFunction -Name systemRoot) + '\Windows\System32' }

        Returns a Microsoft.DSC.Expression with the value [concat(systemRoot(), '\Windows\System32')].

    .OUTPUTS
        Returns a Microsoft.DSC.Expression object.
#>
function New-DscExpression
{
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    [OutputType([Microsoft.DSC.Expression])]
    param
    (
        [Parameter(Mandatory = $true, Position = 0)]
        [System.Management.Automation.ScriptBlock]
        $ScriptBlock
    )

    $body = ConvertTo-DscExpressionText -Ast $ScriptBlock.Ast
    if ($PSCmdlet.ShouldProcess('DSC expression', 'Create'))
    {
        return [Microsoft.DSC.Expression]::new("[$body]")
    }
}