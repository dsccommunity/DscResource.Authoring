class DscPropertyOverride
{
    [string] $Name
    [string] $Description
    [string] $Title
    [System.Collections.IDictionary] $JsonSchema
    [string[]] $RemoveKeys
    [object] $Required

    DscPropertyOverride()
    {
        $this.JsonSchema = @{}
        $this.RemoveKeys = @()
    }
}
