# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

enum Protocol
{
    Http
    Https
}

[Flags()]
enum Rights
{
    Read = 1
    Write = 2
}

class Endpoint
{
    [DscProperty()]
    [string] $HostName

    [DscProperty()]
    [ValidateRange(1, 65535)]
    [int] $Port

    [DscProperty()]
    [Protocol] $Protocol

    [DscProperty()]
    [Rights] $Rights

    [DscProperty()]
    [ValidateSet('Low', 'High')]
    [string] $Priority

    [DscProperty()]
    [string[]] $Aliases

    [DscProperty()]
    [Endpoint] $Fallback
}

[DscResource()]
class ValidationResource
{
    [DscProperty(Key)]
    [ValidateLength(1, 64)]
    [string] $Name

    [DscProperty(Key = $false, Mandatory = $true)]
    [System.Management.Automation.ValidateRangeAttribute(1, 65535)]
    [int] $Port

    [DscProperty()]
    [byte] $Level

    [DscProperty()]
    [uint64] $Quota

    [DscProperty()]
    [ValidateRange(0, [int]::MaxValue)]
    [long] $Offset

    [DscProperty()]
    [ValidateRange(0.5, 1.5)]
    [double] $Ratio

    [DscProperty()]
    [ValidateRange(1, 10)]
    [double] $Weight

    [DscProperty()]
    [ValidateRange(1, 10)]
    [decimal] $Amount

    [DscProperty()]
    [char] $Drive

    [DscProperty()]
    [ValidateLength(3, 10)]
    [string] $Code

    [DscProperty()]
    [ValidateCount(1, 5)]
    [ValidateLength(1, 20)]
    [string[]] $Tags

    [DscProperty()]
    [ValidateRange(1, 100)]
    [int[]] $Ports

    [DscProperty()]
    [ValidateSet('1', '2', '3')]
    [int] $Tier

    [DscProperty()]
    [securestring] $Secret

    [DscProperty()]
    [pscredential] $Credential

    [DscProperty()]
    [pscredential[]] $Credentials

    [DscProperty()]
    [AllowNull()]
    [string] $Comment

    [DscProperty()]
    [AllowNull()]
    [ValidateRange(1, 10)]
    [int] $Retries = 3

    [DscProperty()]
    [AllowNull()]
    [ValidateSet('', 'Daily', 'Weekly')]
    [string] $Schedule

    [DscProperty()]
    [AllowNull()]
    [Protocol] $Protocol = [Protocol]::Https

    [DscProperty()]
    [AllowNull()]
    [string[]] $Owners

    [DscProperty()]
    [AllowNull()]
    [Endpoint] $Primary

    [DscProperty(Mandatory)]
    [Nullable[int]] $Limit

    [DscProperty()]
    [Nullable[int]] $Burst

    [DscProperty()]
    [Nullable[int][]] $Thresholds

    [DscProperty()]
    [string] $Ensure = 'Present'

    [DscProperty()]
    [bool] $Enabled = $true

    [DscProperty()]
    [double] $Factor = 1.5

    [DscProperty()]
    [string[]] $Scopes = @('user', 'machine')

    [DscProperty()]
    [string] $Stamp = (Get-Date).ToString('o')

    [DscProperty()]
    [int] $Mismatch = '5'

    [DscProperty()]
    [securestring] $Token = $null

    [DscProperty()]
    [Endpoint[]] $Endpoints

    [DscProperty(NotConfigurable)]
    [string] $Status = 'Unknown'

    [ValidationResource] Get()
    {
        return $this
    }

    [bool] Test()
    {
        return $true
    }

    [void] Set()
    {
    }

    static [ValidationResource[]] Export()
    {
        $endpoint = [Endpoint]::new()
        $endpoint.HostName = 'localhost'
        $endpoint.Port = 443

        $instance = [ValidationResource]::new()
        $instance.Name = 'exported'
        $instance.Port = 8080
        $instance.Limit = 5
        $instance.Primary = $endpoint
        $instance.Endpoints = @($endpoint)

        return @($instance)
    }
}

[DscResource()]
class ExactResource
{
    [DscProperty(Key)]
    [string] $Name

    [DscProperty()]
    [ValidateRange(1, 65535)]
    [int] $Port

    [DscProperty()]
    [AllowNull()]
    [ValidateLength(1, 10)]
    [string] $Code

    [DscProperty()]
    [ValidateSet('1', '2', '3')]
    [int] $Tier

    [DscProperty()]
    [Endpoint] $Primary

    [ExactResource] Get()
    {
        return $this
    }

    [bool] Test()
    {
        return $true
    }

    [void] Set()
    {
    }
}
