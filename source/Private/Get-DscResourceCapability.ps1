<#
    .SYNOPSIS
        Returns the DSCv3 capabilities for a class-based DSC resource.

    .DESCRIPTION
        Inspects the member AST of a class-based DSC resource type definition and
        returns the DSCv3 capability strings (such as 'get', 'set', 'test',
        'setWhatIf', 'setHandlesExist', 'export') corresponding to the methods
        implemented on the class. A WhatIf() method maps to 'setWhatIf', the
        name DSC uses for that capability. The 'export' capability is only
        returned for a static Export() method, because the PowerShell adapter
        invokes Export on the type rather than on an instance. The 'delete'
        capability is not returned for a Delete() method, because the
        PowerShell adapters have no delete operation and DSC would route an
        instance with '_exist' set to false to an operation that fails. A
        warning is written instead.

    .PARAMETER MemberAst
        The collection of member AST nodes from the class type definition.

    .EXAMPLE
        $capabilities = Get-DscResourceCapability -MemberAst $typeDefinitionAst.Members

        Returns strings such as 'get', 'set' and 'test' for each DSCv3 method
        implemented on the class.

    .OUTPUTS
        Returns a string array object with the unique DSCv3 capability names.
#>
function Get-DscResourceCapability
{
    [CmdletBinding()]
    [OutputType([string[]])]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Language.MemberAst[]]
        $MemberAst
    )

    $capabilities = [System.Collections.Generic.List[string]]::new()
    $availableMethods = @('get', 'set', 'setHandlesExist', 'whatIf', 'test', 'delete', 'export')
    $methods = $MemberAst | Where-Object {
        $_ -is [System.Management.Automation.Language.FunctionMemberAst] -and $_.Name -in $availableMethods
    }

    foreach ($method in $methods)
    {
        switch ($method.Name)
        {
            'Get' { $capabilities.Add('get') }
            'Set' { $capabilities.Add('set') }
            'Test' { $capabilities.Add('test') }
            'WhatIf' { $capabilities.Add('setWhatIf') }
            'SetHandlesExist' { $capabilities.Add('setHandlesExist') }
            'Delete'
            {
                $className = if ($method.Parent -is [System.Management.Automation.Language.TypeDefinitionAst]) { $method.Parent.Name } else { 'The class' }
                Write-Warning "$className implements Delete(), but the PowerShell adapters cannot invoke it. The 'delete' capability is not emitted."
            }
            'Export'
            {
                if ($method.IsStatic)
                {
                    $capabilities.Add('export')
                }
            }
        }
    }

    return ($capabilities | Select-Object -Unique)
}
