# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

class Cors
{
    [DscProperty()]
    [System.ComponentModel.Description('The allowed origins.')]
    [System.String[]] $AllowedOrigins

    [DscProperty()]
    [System.ComponentModel.Description('Whether credentials are allowed.')]
    [System.Boolean] $AllowCredentials
}

class Segment
{
    [DscProperty(Key)]
    [System.ComponentModel.Description('The segment name.')]
    [System.String] $Name

    [DscProperty()]
    [System.ComponentModel.Description('The CORS settings of the segment.')]
    [Cors] $Cors

    [DscProperty()]
    [System.ComponentModel.Description('The nested segments.')]
    [Segment[]] $Children
}

class PlainSettings
{
    [System.String] $Region

    [System.Int32] $Retries

    hidden [System.String] $Internal

    static [System.String] $Shared
}

[DscResource()]
class TypedResource
{
    [DscProperty(Key)]
    [System.ComponentModel.Description('The unique name of the resource.')]
    [System.String] $Name

    [DscProperty()]
    [System.ComponentModel.Description('Whether the resource is enabled.')]
    [System.Boolean] $Enabled

    [DscProperty()]
    [System.ComponentModel.Description('The number of items.')]
    [System.Int32] $Count

    [DscProperty()]
    [System.ComponentModel.Description('The port to listen on.')]
    [System.UInt16] $Port

    [DscProperty()]
    [System.ComponentModel.Description('An optional flag.')]
    [System.Nullable[System.Boolean]] $Optional

    [DscProperty()]
    [System.ComponentModel.Description('An optional limit.')]
    [Nullable[System.Int32]] $Limit

    [DscProperty()]
    [System.ComponentModel.Description('The allowed protocols.')]
    [ValidateSet('Http', 'Https')]
    [System.String[]] $Protocols

    [DscProperty()]
    [System.ComponentModel.Description('The key size in bits.')]
    [ValidateSet('1024', '2048')]
    [System.Nullable[System.UInt16]] $KeySize

    [DscProperty()]
    [System.ComponentModel.Description('The day of the week.')]
    [System.DayOfWeek] $Day

    [DscProperty()]
    [System.ComponentModel.Description('The credential used to connect.')]
    [System.Management.Automation.PSCredential] $Credential

    [DscProperty()]
    [System.ComponentModel.Description('Arbitrary settings.')]
    [System.Collections.Hashtable] $Settings

    [DscProperty()]
    [System.ComponentModel.Description('When the resource expires.')]
    [System.DateTime] $Expires

    [DscProperty()]
    [System.ComponentModel.Description('The primary segment.')]
    [Segment] $Primary

    [DscProperty()]
    [System.ComponentModel.Description('All segments.')]
    [Segment[]] $Segments

    [DscProperty()]
    [System.ComponentModel.Description('Settings described by a class without DSC attributes.')]
    [PlainSettings] $Plain

    [DscProperty(NotConfigurable)]
    [System.ComponentModel.Description('The last known state.')]
    [System.String] $State

    [TypedResource] Get()
    {
        return $this
    }

    [System.Boolean] Test()
    {
        return $true
    }

    [void] Set()
    {
    }

    [System.String] Export()
    {
        return ''
    }
}
