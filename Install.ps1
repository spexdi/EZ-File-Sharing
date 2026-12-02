# ============================================================
# CONFIGURATION: Change your preferred icon here!
# Examples:
#   "shell32.dll,-265"    (Classic Shared Folder)
#   "shell32.dll,-275"    (Folder with Globe / People)
#   "imageres.dll,-176"   (Modern Network Folder)
#   "imageres.dll,-145"   (Linked Network PCs)
#   "imageres.dll,-1022"  (Connected Home Network)
# ============================================================
$customIcon = "shell32.dll,-275"

function Write-Ok ($msg) {
    Write-Host "  " -NoNewline
    Write-Host "[OK]" -ForegroundColor Green -NoNewline
    Write-Host " $msg"
}

function Write-Failed ($msg) {
    Write-Host "  " -NoNewline
    Write-Host "[FAILED]" -ForegroundColor Red -NoNewline
    Write-Host " $msg"
}

Write-Host "=== Windows 11 Home Network Share & Manager Setup ===" -ForegroundColor Cyan

# 1. Set active network profiles to Private
Write-Host "`n[1/8] Setting network profile to Private..." -ForegroundColor Yellow
try {
    Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private -ErrorAction Stop
    Write-Ok "Network set to Private."
} catch {
    Write-Failed "Could not change network profile: $_"
}

# 2. Enable Network Discovery & File and Printer Sharing firewall rules
Write-Host "`n[2/8] Enabling firewall rules..." -ForegroundColor Yellow
try {
    Enable-NetFirewallRule -DisplayGroup "Network Discovery" -ErrorAction Stop
    Enable-NetFirewallRule -DisplayGroup "File and Printer Sharing" -ErrorAction Stop
    Write-Ok "Network Discovery and File & Printer Sharing firewall rules enabled."
} catch {
    Write-Failed "Firewall rule update failed: $_"
}

# 3. Start and set required discovery & SMB services to Automatic
Write-Host "`n[3/8] Starting discovery and SMB services..." -ForegroundColor Yellow
$services = @("LanmanServer", "LanmanWorkstation", "FDResPub", "fdPHost", "SSDPSRV", "upnphost")
foreach ($svc in $services) {
    try {
        Set-Service -Name $svc -StartupType Automatic -ErrorAction Stop
        Start-Service -Name $svc -ErrorAction Stop
        Write-Ok "$svc is running and set to Automatic."
    } catch {
        Write-Failed "$svc issue: $_"
    }
}

# 4. Configure SMB Client & Server settings (24H2+ guest access & Tailscale speed fix)
Write-Host "`n[4/8] Configuring SMB settings..." -ForegroundColor Yellow
try {
    Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force -ErrorAction Stop
    Write-Ok "Insecure guest logons enabled."
} catch {
    Write-Failed "Could not enable insecure guest logons: $_"
}

try {
    Set-SmbClientConfiguration -RequireSecuritySignature $false -Force -ErrorAction Stop
    Write-Ok "Mandatory SMB signing disabled."
} catch {
    Write-Failed "Could not disable mandatory SMB signing: $_"
}

try {
    Set-SmbServerConfiguration -EnableMultiChannel $false -Force -ErrorAction Stop
    Set-SmbClientConfiguration -EnableMultiChannel $false -Force -ErrorAction Stop
    Write-Ok "SMB Multichannel disabled (prevents Tailscale virtual NIC routing slowdowns)."
} catch {
    Write-Failed "Could not disable SMB Multichannel: $_"
}

# 5. Turn off Password Protected Sharing & enable Guest account
Write-Host "`n[5/8] Turning off Password Protected Sharing & enabling Guest..." -ForegroundColor Yellow
try {
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Lsa" -Name "everyoneincludeanonymous" -Value 1 -Type DWord -ErrorAction Stop
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Lsa" -Name "LimitBlankPasswordUse" -Value 0 -Type DWord -ErrorAction Stop
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters" -Name "restrictnullsessaccess" -Value 0 -Type DWord -ErrorAction Stop
    Write-Ok "Anonymous/passwordless sharing registry keys updated."
} catch {
    Write-Failed "Registry update failed: $_"
}

try {
    Enable-LocalUser -Name "Guest" -ErrorAction Stop
    Write-Ok "Guest account enabled."
} catch {
    Write-Failed "Could not enable Guest account: $_"
}

# 6. Hide the Guest account from the Windows login screen
Write-Host "`n[6/8] Hiding Guest account from the login screen..." -ForegroundColor Yellow
try {
    $userListPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList"
    if (-not (Test-Path $userListPath)) {
        New-Item -Path $userListPath -Force | Out-Null
    }
    Set-ItemProperty -Path $userListPath -Name "Guest" -Value 0 -Type DWord -ErrorAction Stop
    Write-Ok "Guest account hidden from login screen."
} catch {
    Write-Failed "Could not hide Guest account: $_"
}

# 7. Share $env:PUBLIC and grant Everyone full NTFS permissions
Write-Host "`n[7/8] Sharing Public folder ($env:PUBLIC)..." -ForegroundColor Yellow
$sharePath = $env:PUBLIC
$shareName = "Public"

try {
    if (-not (Get-SmbShare -Name $shareName -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $shareName -Path $sharePath -FullAccess "Everyone" -ErrorAction Stop | Out-Null
        Write-Ok "Created network share '\\$env:COMPUTERNAME\$shareName'."
    } else {
        Grant-SmbShareAccess -Name $shareName -AccountName "Everyone" -AccessRight Full -Force -ErrorAction Stop | Out-Null
        Write-Ok "Updated permissions on existing share '\\$env:COMPUTERNAME\$shareName'."
    }
} catch {
    Write-Failed "SMB share configuration failed: $_"
}

icacls $sharePath /grant "Everyone:(OI)(CI)F" /Q 2>$null | Out-Null
$subFolders = @("Documents", "Downloads", "Music", "Pictures", "Videos")
foreach ($folder in $subFolders) {
    $fullSubPath = Join-Path $sharePath $folder
    if (Test-Path $fullSubPath) {
        icacls $fullSubPath /grant "Everyone:(OI)(CI)F" /T /C /Q 2>$null | Out-Null
    }
}
Write-Ok "NTFS permissions applied to $sharePath and standard subfolders."

# 8. Install Network Share Manager to ProgramData, Right-Click Menu & Desktop
Write-Host "`n[8/8] Installing Network Share Manager..." -ForegroundColor Yellow
$sourceFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$destFolder = "$env:ProgramData\NetworkShareManager"
$filesToCopy = @("ManageFolderShare.bat", "ToggleFolderShare.ps1")
$missingFiles = $false

foreach ($file in $filesToCopy) {
    if (-not (Test-Path (Join-Path $sourceFolder $file))) {
        Write-Failed "Missing '$file' in $sourceFolder"
        $missingFiles = $true
    }
}

if (-not $missingFiles) {
    try {
        if (-not (Test-Path $destFolder)) {
            New-Item -Path $destFolder -ItemType Directory -Force -ErrorAction Stop | Out-Null
        }
        foreach ($file in $filesToCopy) {
            Copy-Item -Path (Join-Path $sourceFolder $file) -Destination $destFolder -Force -ErrorAction Stop
        }
        Write-Ok "Installed manager files to '$destFolder'."
    } catch {
        Write-Failed "Could not copy files to '$destFolder': $_"
    }

    $installedBat = Join-Path $destFolder "ManageFolderShare.bat"
    $regPath = "HKLM:\SOFTWARE\Classes\Directory\shell\ToggleNetworkShare"
    $cmdPath = "$regPath\command"

    try {
        New-Item -Path $regPath -Force -ErrorAction Stop | Out-Null
        Set-ItemProperty -Path $regPath -Name "(Default)" -Value "Toggle Network Share" -ErrorAction Stop
        Set-ItemProperty -Path $regPath -Name "Icon" -Value $customIcon -ErrorAction Stop

        New-Item -Path $cmdPath -Force -ErrorAction Stop | Out-Null
        Set-ItemProperty -Path $cmdPath -Name "(Default)" -Value "`"$installedBat`" `"%1`"" -ErrorAction Stop
        Write-Ok "Registered 'Toggle Network Share' in the folder right-click menu."
    } catch {
        Write-Failed "Registry update failed: $_"
    }

    try {
        $wsh = New-Object -ComObject WScript.Shell
        $shortcutPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "Network Share Manager.lnk"
        $shortcut = $wsh.CreateShortcut($shortcutPath)
        $shortcut.TargetPath = $installedBat
        $shortcut.IconLocation = $customIcon
        $shortcut.Save()
        Write-Ok "Created 'Network Share Manager' shortcut on your Desktop."
    } catch {
        Write-Failed "Could not create Desktop shortcut: $_"
    }
}

Write-Host "`n=== All Done! Reboot this laptop once to apply all changes. ===" -ForegroundColor Cyan
Write-Host "Other laptops can access your Public folder at: \\$env:COMPUTERNAME\$shareName" -ForegroundColor Green
Read-Host "`nPress Enter to close this window"
