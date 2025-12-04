<#
.SYNOPSIS
    Performs cleanup tasks on WSUS server.

.DESCRIPTION
    This script declines unapproved updates, removes obsolete updates, and cleans up unused update files.

.PARAMETER DeclineUnapproved
    Switch to decline unapproved updates older than specified days.

.PARAMETER UnapprovedDays
    Number of days old unapproved updates to decline. Default: 30

.PARAMETER CleanupObsolete
    Switch to remove obsolete updates.

.PARAMETER CleanupUnused
    Switch to cleanup unused update files.

.PARAMETER CompressUpdates
    Switch to compress update files.

.EXAMPLE
    .\WSUSCleanup.ps1 -DeclineUnapproved -CleanupObsolete -CleanupUnused

.NOTES
    Author: Your Name
    Date:   $(Get-Date -Format 'yyyy-MM-dd')
    This script requires administrative privileges and must be run on the WSUS server.
#>

[CmdletBinding()]
param(
    [switch]$DeclineUnapproved,
    [int]$UnapprovedDays = 30,
    [switch]$CleanupObsolete,
    [switch]$CleanupUnused,
    [switch]$CompressUpdates
)

# Cargar el ensamblado de WSUS
[reflection.assembly]::LoadWithPartialName("Microsoft.UpdateServices.Administration") | Out-Null

# Conectar al servidor WSUS
$wsusServer = [Microsoft.UpdateServices.Administration.AdminProxy]::GetUpdateServer()

if ($DeclineUnapproved) {
    Write-Host "Declining unapproved updates older than $UnapprovedDays days..." -ForegroundColor Green
    $unapprovedUpdates = $wsusServer.GetUpdates() | Where-Object {
        $_.IsApproved -eq $false -and $_.CreationDate -lt (Get-Date).AddDays(-$UnapprovedDays)
    }
    foreach ($update in $unapprovedUpdates) {
        try {
            $update.Decline()
            Write-Host "Declined update: $($update.Title)" -ForegroundColor Yellow
        }
        catch {
            Write-Host "Failed to decline update $($update.Title): $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

if ($CleanupObsolete) {
    Write-Host "Cleaning up obsolete updates..." -ForegroundColor Green
    $cleanupScope = New-Object Microsoft.UpdateServices.Administration.CleanupScope
    $cleanupScope.CleanupObsoleteUpdates = $true
    $cleanupManager = $wsusServer.GetCleanupManager()
    try {
        $cleanupResults = $cleanupManager.PerformCleanup($cleanupScope)
        Write-Host "Obsolete updates cleanup completed. Freed $($cleanupResults.DiskSpaceFreed) bytes." -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to cleanup obsolete updates: $($_.Exception.Message)" -ForegroundColor Red
    }
}

if ($CleanupUnused) {
    Write-Host "Cleaning up unused update files..." -ForegroundColor Green
    $cleanupScope = New-Object Microsoft.UpdateServices.Administration.CleanupScope
    $cleanupScope.CleanupUnusedUpdates = $true
    $cleanupManager = $wsusServer.GetCleanupManager()
    try {
        $cleanupResults = $cleanupManager.PerformCleanup($cleanupScope)
        Write-Host "Unused updates cleanup completed. Freed $($cleanupResults.DiskSpaceFreed) bytes." -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to cleanup unused updates: $($_.Exception.Message)" -ForegroundColor Red
    }
}

if ($CompressUpdates) {
    Write-Host "Compressing update files..." -ForegroundColor Green
    $cleanupScope = New-Object Microsoft.UpdateServices.Administration.CleanupScope
    $cleanupScope.CompressUpdates = $true
    $cleanupManager = $wsusServer.GetCleanupManager()
    try {
        $cleanupResults = $cleanupManager.PerformCleanup($cleanupScope)
        Write-Host "Update compression completed. Freed $($cleanupResults.DiskSpaceFreed) bytes." -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to compress updates: $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "WSUS cleanup completed." -ForegroundColor Green