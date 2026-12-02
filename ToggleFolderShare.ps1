param (
    [string]$TargetFolder
)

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

function Remove-SelectedShare ($shareObj) {
    Write-Host "`nRemoving share '$($shareObj.Name)' ($($shareObj.Path))..." -ForegroundColor Yellow
    try {
        Remove-SmbShare -Name $shareObj.Name -Force -ErrorAction Stop
        Write-Ok "Removed network share '\\$env:COMPUTERNAME\$($shareObj.Name)'."
    } catch {
        Write-Failed "Could not remove share: $_"
    }

    # Avoid stripping Everyone permissions if it's the built-in Windows Public folder
    if ($shareObj.Path -ne $env:PUBLIC) {
        try {
            icacls $shareObj.Path /remove:g "Everyone" /T /C /Q 2>$null | Out-Null
            Write-Ok "Removed explicit 'Everyone' folder permissions from '$($shareObj.Path)'."
        } catch {
            Write-Failed "Could not clean up NTFS permissions: $_"
        }
    }
}

function Invoke-ShareToggle ($rawInput) {
    $folderPath = $rawInput.Trim().Trim('"').Trim("'")

    if (-not (Test-Path -Path $folderPath -PathType Container)) {
        Write-Host ""
        Write-Failed "'$folderPath' is not a valid folder."
        return
    }

    $folderPath = (Resolve-Path -Path $folderPath).Path
    $folderName = Split-Path -Path $folderPath -Leaf
    $existingShare = Get-SmbShare | Where-Object { $_.Path -eq $folderPath -and $_.Name -notlike "*$" }

    Write-Host ""
    if ($existingShare) {
        Remove-SelectedShare $existingShare
    } else {
        Write-Host "Sharing '$folderName' on the network..." -ForegroundColor Yellow

        $shareName = $folderName
        $counter = 2
        while (Get-SmbShare -Name $shareName -ErrorAction SilentlyContinue) {
            $shareName = "$folderName-$counter"
            $counter++
        }

        try {
            New-SmbShare -Name $shareName -Path $folderPath -FullAccess "Everyone" -ErrorAction Stop | Out-Null
            Write-Ok "Created network share '\\$env:COMPUTERNAME\$shareName'."
        } catch {
            Write-Failed "Could not create SMB share: $_"
            return
        }

        try {
            icacls $folderPath /grant "Everyone:(OI)(CI)F" /T /C /Q 2>$null | Out-Null
            Write-Ok "Granted 'Everyone' full access permissions to '$folderPath'."
        } catch {
            Write-Failed "Could not apply NTFS permissions: $_"
        }
    }
}

# Mode 1: Launched via Right-Click menu or Drag & Drop
if (-not [string]::IsNullOrWhiteSpace($TargetFolder)) {
    Write-Host "=== Drag & Drop Network Folder Share Manager ===" -ForegroundColor Cyan
    Invoke-ShareToggle $TargetFolder
    Read-Host "`nPress Enter to close this window"
    exit
}

# Mode 2: Interactive Dashboard
while ($true) {
    Clear-Host
    Write-Host "=== Network Folder Share Manager ===" -ForegroundColor Cyan

    # Force into an array @( ... ) so single items still index properly
    $currentShares = @(Get-SmbShare | Where-Object { $_.Name -notlike "*$" })

    Write-Host "`nCurrently Shared Folders on \\$env:COMPUTERNAME`:" -ForegroundColor Yellow
    if ($currentShares.Count -gt 0) {
        for ($i = 0; $i -lt $currentShares.Count; $i++) {
            $num = $i + 1
            $s = $currentShares[$i]
            Write-Host "  [$num] " -ForegroundColor Cyan -NoNewline
            Write-Host "$($s.Name) " -ForegroundColor White -NoNewline
            Write-Host "($($s.Path))" -ForegroundColor Gray
        }
    } else {
        Write-Host "  (None)" -ForegroundColor Gray
    }

    Write-Host "`n------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "Options:" -ForegroundColor White
    if ($currentShares.Count -gt 0) {
        Write-Host "  - Type a number (1-$($currentShares.Count)) to REMOVE that share" -ForegroundColor Gray
    }
    Write-Host "  - Paste a folder path to ADD a new share" -ForegroundColor Gray
    Write-Host "  - Type 'exit' to go back" -ForegroundColor Gray

    $manualInput = Read-Host "`nSelection"

    if ($manualInput -match '^(exit|quit)$') { break }
    if ([string]::IsNullOrWhiteSpace($manualInput)) { continue }

    # Check if user typed a valid share number
    $parsedNum = 0
    if ([int]::TryParse($manualInput.Trim(), [ref]$parsedNum)) {
        if ($parsedNum -ge 1 -and $parsedNum -le $currentShares.Count) {
            Remove-SelectedShare $currentShares[$parsedNum - 1]
        } else {
            Write-Host ""
            Write-Failed "Invalid number. Enter a number between 1 and $($currentShares.Count)."
        }
    } else {
        # Otherwise treat input as a folder path
        Invoke-ShareToggle $manualInput
    }

    Read-Host "`nPress Enter to continue"
}
