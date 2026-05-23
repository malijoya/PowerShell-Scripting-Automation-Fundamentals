# Script to find inactive users in Finance OU, disable them, and move to Archived Users OU
# Inactive = no login for 90+ days

# Define parameters
$financeOU = "OU=finance,DC=yourdomain,DC=com"  # Update with your domain
$archivedOU = "OU=Archived Users,DC=yourdomain,DC=com"  # Update with your domain
$daysInactive = 90
$logPath = "C:\Logs\DisabledUsers_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"

# Ensure log directory exists
if (!(Test-Path -Path (Split-Path $logPath))) {
    New-Item -ItemType Directory -Path (Split-Path $logPath) -Force | Out-Null
}

# Get the cutoff date
$cutoffDate = (Get-Date).AddDays(-$daysInactive)

# Find all users in Finance OU who haven't logged in for 90+ days
$inactiveUsers = Get-ADUser -Filter {LastLogonTimeStamp -lt $cutoffDate} `
    -SearchBase $financeOU `
    -Properties LastLogonTimeStamp, Name, SamAccountName, DistinguishedName

# Initialize log array
$logEntries = @()

# Process each inactive user
foreach ($user in $inactiveUsers) {
    try {
        $samAccountName = $user.SamAccountName
        $displayName = $user.Name
        $lastLogon = if ($user.LastLogonTimeStamp) { 
            [datetime]::FromFileTime($user.LastLogonTimeStamp) 
        } else { 
            "Never" 
        }
        
        # Disable the account
        Disable-ADAccount -Identity $user.DistinguishedName
        
        # Move to Archived Users OU
        Move-ADObject -Identity $user.DistinguishedName -TargetPath $archivedOU
        
        # Log the action
        $logEntries += [PSCustomObject]@{
            Timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            Action = "User Disabled and Moved"
            SamAccountName = $samAccountName
            DisplayName = $displayName
            LastLogonDate = $lastLogon
            Status = "Success"
        }
        
        Write-Host "Disabled and moved: $displayName ($samAccountName) - Last logon: $lastLogon"
    }
    catch {
        # Log the error
        $logEntries += [PSCustomObject]@{
            Timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            Action = "User Disable/Move Failed"
            SamAccountName = $user.SamAccountName
            DisplayName = $user.Name
            LastLogonDate = if ($user.LastLogonTimeStamp) { [datetime]::FromFileTime($user.LastLogonTimeStamp) } else { "Never" }
            Status = "Failed: $($_.Exception.Message)"
        }
        
        Write-Host "Error processing $($user.Name): $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Export log to CSV
if ($logEntries.Count -gt 0) {
    $logEntries | Export-Csv -Path $logPath -NoTypeInformation
    Write-Host "Log file created: $logPath" -ForegroundColor Green
    Write-Host "Total users processed: $($logEntries.Count)"
} else {
    Write-Host "No inactive users found in Finance OU." -ForegroundColor Yellow
}
