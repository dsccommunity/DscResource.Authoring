BeforeAll {
    $script:dscModuleName = 'DscResource.Authoring'

    Import-Module -Name $script:dscModuleName -Force
}

AfterAll {
    Get-Module -Name $script:dscModuleName -All | Remove-Module -Force
}

Describe 'ConvertTo-CanonicalPropertyName' {

    Context 'Names of letters and digits' {

        It 'Converts <Name> to <Expected>' -ForEach @(
            @{ Name = 'Name'; Expected = 'name' }
            @{ Name = 'KeySize'; Expected = 'keySize' }
            @{ Name = 'IPAddress'; Expected = 'ipAddress' }
            @{ Name = 'DNSServer2'; Expected = 'dnsServer2' }
            @{ Name = 'URL'; Expected = 'url' }
            @{ Name = 'ID'; Expected = 'id' }
            @{ Name = 'Id'; Expected = 'id' }
            @{ Name = 'X509Certificate'; Expected = 'x509Certificate' }
            @{ Name = 'A'; Expected = 'a' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name; Expected = $Expected } {
                ConvertTo-CanonicalPropertyName -Name $Name | Should -BeExactly $Expected
            }
        }

        It 'Keeps a name that already starts with a lowercase letter' {
            InModuleScope 'DscResource.Authoring' {
                ConvertTo-CanonicalPropertyName -Name 'alreadyCamel' | Should -BeExactly 'alreadyCamel'
            }
        }
    }

    Context 'Names with other characters' {

        It 'Returns <Name> unchanged' -ForEach @(
            @{ Name = '_exist' }
            @{ Name = '_inDesiredState' }
            @{ Name = 'My_Property' }
        ) {
            InModuleScope 'DscResource.Authoring' -Parameters @{ Name = $Name } {
                ConvertTo-CanonicalPropertyName -Name $Name | Should -BeExactly $Name
            }
        }
    }
}
