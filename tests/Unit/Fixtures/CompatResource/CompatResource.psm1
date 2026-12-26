# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

[Flags()]
enum Access
{
    Read = 1
    Write = 2
    Execute = 4
}

enum Mode
{
    Fast
    Slow
}

[DscResource()]
class CompatResource
{
    [DscProperty(Key)]
    [string] $IPAddress

    [DscProperty(Mandatory)]
    [string] $URL

    [DscProperty()]
    [Mode] $Mode

    [DscProperty()]
    [Access] $Access

    [DscProperty()]
    [System.IO.FileAttributes] $Attributes

    [DscProperty()]
    [ValidateSet('Small', 'Large', IgnoreCase = $false)]
    [string] $Size

    [DscProperty()]
    [ValidateSet('Not Configured', 'Enabled')]
    [string] $State

    [DscProperty()]
    [timespan] $Timeout

    [DscProperty()]
    [version] $MinimumVersion

    [DscProperty()]
    [securestring] $Secret

    [DscProperty()]
    [pscredential] $Credential

    [DscProperty()]
    [Nullable[int]] $Limit

    [DscProperty()]
    [System.Net.IPAddress] $Gateway

    [DscProperty()]
    [Mode[]] $Modes

    [DscProperty(NotConfigurable)]
    [string] $Status

    [CompatResource] Get()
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

    [void] Delete()
    {
    }

    [string] WhatIf()
    {
        return '{}'
    }
}
