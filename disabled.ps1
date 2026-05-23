Import-Module ActiveDirectory

Get-ADUser -Filter 'Enabled -eq $false' -Properties Enabled, Name, SamAccountName, DistinguishedName |
    Select-Object Name, SamAccountName, DistinguishedName, Enabled