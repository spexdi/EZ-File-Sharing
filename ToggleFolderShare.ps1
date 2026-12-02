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
        Write-Host "Folder is currently shared as '$($existingShare.Name)'. Removing share..." -ForegroundColor Yellow
        try {
            Remove-SmbShare -Name $existingShare.Name -Force -ErrorAction Stop
            Write-Ok "Removed network share '\\$env:COMPUTERNAME\$($existingShare.Name)'."
        } catch {
            Write-Failed "Could not remove share: $_"
        }

        try {
            icacls $folderPath /remove:g "Everyone" /T /C /Q 2>$null | Out-Null
            Write-Ok "Removed explicit 'Everyone' folder permissions from '$folderPath'."
        } catch {
            Write-Failed "Could not clean up NTFS permissions: $_"
        }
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

# Mode 1: Folder was dragged directly onto ManageFolderShare.bat
if (-not [string]::IsNullOrWhiteSpace($TargetFolder)) {
    Write-Host "=== Drag & Drop Network Folder Share Manager ===" -ForegroundColor Cyan
    Invoke-ShareToggle $TargetFolder
    Read-Host "`nPress Enter to close this window"
    exit
}

# Mode 2: Double-clicked ManageFolderShare.bat directly (Interactive / Copy-Paste mode)
while ($true) {
    Clear-Host
    Write-Host "=== Network Folder Share Manager ===" -ForegroundColor Cyan

    $currentShares = Get-SmbShare | Where-Object { $_.Name -notlike "*$" }
    Write-Host "`nCurrently Shared Folders on \\$env:COMPUTERNAME`:" -ForegroundColor Yellow
    if ($currentShares) {
        foreach ($s in $currentShares) {
            Write-Host "  - $($s.Name) " -ForegroundColor White -NoNewline
            Write-Host "($($s.Path))" -ForegroundColor Gray
        }
    } else {
        Write-Host "  (None)" -ForegroundColor Gray
    }

    Write-Host "`n------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "Tip: Drag any folder directly onto ManageFolderShare.bat," -ForegroundColor Gray
    Write-Host "or paste a folder path below and press ENTER (type 'exit' to close):" -ForegroundColor White
    $manualInput = Read-Host "`nFolder Path"

    if ($manualInput -match '^(exit|quit)$') { break }
    if ([string]::IsNullOrWhiteSpace($manualInput)) { continue }

    Invoke-ShareToggle $manualInput
    Read-Host "`nPress Enter to continue"
}
