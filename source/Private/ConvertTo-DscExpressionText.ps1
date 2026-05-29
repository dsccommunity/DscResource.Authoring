<#
    .SYNOPSIS
        Converts a constrained PowerShell AST into a DSC expression body.

    .DESCRIPTION
        The function ConvertTo-DscExpressionText walks the PowerShell AST from a script block
        supplied to New-DscExpression and transpiles supported syntax into the inner DSC expression
        text. The helper supports string constants, numeric and Boolean constants, variables as
        parameter references, Invoke-DscFunction command calls, parentheses, and the plus operator
        as concat().

        Unsupported syntax raises a terminating error with the original AST text as the
        target object so callers can report actionable authoring errors.

    .PARAMETER Ast
        The PowerShell AST node to convert into DSC expression text.

    .EXAMPLE
        ConvertTo-DscExpressionText -Ast $ScriptBlock.Ast

        Converts a supported script block AST into text such as
        concat(systemRoot(), '\Windows\System32').

    .OUTPUTS
        Returns the DSC expression body without the surrounding square brackets.
#>
function ConvertTo-DscExpressionText
{
    [CmdletBinding()]
    [OutputType([System.String])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.Ast]
        $Ast
    )

    if ($Ast -is [System.Management.Automation.Language.ScriptBlockAst])
    {
        if ($Ast.EndBlock.Statements.Count -ne 1)
        {
            $exception = [System.NotSupportedException]::new('DSC expressions must contain exactly one statement.')
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, 'DscExpressionStatementCount', [System.Management.Automation.ErrorCategory]::InvalidArgument, $Ast.Extent.Text))
        }

        return ConvertTo-DscExpressionText -Ast $Ast.EndBlock.Statements[0]
    }

    if ($Ast -is [System.Management.Automation.Language.PipelineAst])
    {
        if ($Ast.PipelineElements.Count -ne 1)
        {
            $exception = [System.NotSupportedException]::new('Pipeline expressions are not supported in DSC expressions.')
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, 'DscExpressionPipeline', [System.Management.Automation.ErrorCategory]::InvalidArgument, $Ast.Extent.Text))
        }

        return ConvertTo-DscExpressionText -Ast $Ast.PipelineElements[0]
    }

    if ($Ast -is [System.Management.Automation.Language.CommandExpressionAst])
    {
        return ConvertTo-DscExpressionText -Ast $Ast.Expression
    }

    if ($Ast -is [System.Management.Automation.Language.ParenExpressionAst])
    {
        return ConvertTo-DscExpressionText -Ast $Ast.Pipeline
    }

    if ($Ast -is [System.Management.Automation.Language.BinaryExpressionAst])
    {
        if ($Ast.Operator -ne [System.Management.Automation.Language.TokenKind]::Plus)
        {
            $exception = [System.NotSupportedException]::new("The '$($Ast.Operator)' operator is not supported in DSC expressions.")
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, 'DscExpressionOperator', [System.Management.Automation.ErrorCategory]::InvalidArgument, $Ast.Extent.Text))
        }

        $items = [System.Collections.Generic.List[System.String]]::new()

        foreach ($side in @($Ast.Left, $Ast.Right))
        {
            $text = ConvertTo-DscExpressionText -Ast $side
            if ($text -match '^concat\((?<inner>.*)\)$')
            {
                foreach ($item in $Matches['inner'] -split ',\s*')
                {
                    $items.Add($item)
                }
            }
            else
            {
                $items.Add($text)
            }
        }

        return "concat($($items -join ', '))"
    }

    if ($Ast -is [System.Management.Automation.Language.StringConstantExpressionAst])
    {
        return "'$($Ast.Value -replace '''', '''''')'"
    }

    if ($Ast -is [System.Management.Automation.Language.ConstantExpressionAst])
    {
        if ($Ast.Value -is [System.Boolean])
        {
            return $Ast.Value.ToString().ToLowerInvariant()
        }

        return [System.Convert]::ToString($Ast.Value, [System.Globalization.CultureInfo]::InvariantCulture)
    }

    if ($Ast -is [System.Management.Automation.Language.VariableExpressionAst])
    {
        return "parameters('$($Ast.VariablePath.UserPath -replace '''', '''''')')"
    }

    if ($Ast -is [System.Management.Automation.Language.ConvertExpressionAst])
    {
        return ConvertTo-DscExpressionText -Ast $Ast.Child
    }

    if ($Ast -is [System.Management.Automation.Language.CommandAst])
    {
        $commandName = $Ast.GetCommandName()

        if ($commandName -ne 'Invoke-DscFunction')
        {
            $exception = [System.NotSupportedException]::new("Only Invoke-DscFunction command expressions are supported. Found '$commandName'.")
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, 'DscExpressionCommand', [System.Management.Automation.ErrorCategory]::InvalidArgument, $Ast.Extent.Text))
        }

        $functionName = $null
        $arguments = [System.Collections.Generic.List[System.String]]::new()

        for ($index = 1; $index -lt $Ast.CommandElements.Count; $index++)
        {
            $element = $Ast.CommandElements[$index]

            if ($element -is [System.Management.Automation.Language.CommandParameterAst])
            {
                if ($element.ParameterName -eq 'Name')
                {
                    $index++
                    $functionName = $Ast.CommandElements[$index].Extent.Text.Trim('''', '"')
                    continue
                }

                if ($element.ParameterName -eq 'Argument')
                {
                    $index++
                    $argumentAst = $Ast.CommandElements[$index]

                    if ($argumentAst -is [System.Management.Automation.Language.ArrayLiteralAst])
                    {
                        foreach ($nestedArgument in $argumentAst.Elements)
                        {
                            $arguments.Add((ConvertTo-DscExpressionText -Ast $nestedArgument))
                        }
                    }
                    else
                    {
                        $arguments.Add((ConvertTo-DscExpressionText -Ast $argumentAst))
                    }
                    continue
                }
            }
        }

        if ([System.String]::IsNullOrWhiteSpace($functionName))
        {
            $exception = [System.ArgumentException]::new('Invoke-DscFunction requires the -Name parameter in DSC expressions.')
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, 'DscExpressionFunctionName', [System.Management.Automation.ErrorCategory]::InvalidArgument, $Ast.Extent.Text))
        }

        return "$functionName($($arguments -join ', '))"
    }

    $notSupported = [System.NotSupportedException]::new("The expression syntax '$($Ast.GetType().Name)' is not supported.")
    $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($notSupported, 'DscExpressionSyntax', [System.Management.Automation.ErrorCategory]::InvalidArgument, $Ast.Extent.Text))
}