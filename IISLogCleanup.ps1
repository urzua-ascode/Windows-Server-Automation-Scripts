<#
.SYNOPSIS
    Cleans up old IIS logs and archives them.

.DESCRIPTION
    This script compresses IIS logs older than a specified number of days and moves them to an archive directory.
    It can also delete archived logs after a certain period.

.PARAMETER LogPath
    The path to the IIS logs. Default: 'C:\inetpub\logs\LogFiles'

.PARAMETER ArchivePath
    The path where archived logs will be stored. Default: 'C:\IISLogArchive'

.PARAMETER DaysToKeep
    Logs older than this number of days will be archived. Default: 30

.PARAMETER DaysToKeepArchive
    Archived logs older than this number of days will be deleted. Default: 365

.PARAMETER Compress
    Switch to compress the logs before archiving.

.EXAMPLE
    .\IISLogCleanup.ps1 -DaysToKeep 7 -Compress

.NOTES
    Author: Your Name
    Date:   $(Get-Date -Format 'yyyy-MM-dd')
#>

[CmdletBinding()]
param(
    [string]$LogPath = 'C:\inetpub\logs\LogFiles',
    [string]$ArchivePath = 'C:\IISLogArchive',
    [int]$DaysToKeep = 30,
    [int]$DaysToKeepArchive = 365,
    [switch]$Compress
)

# Crear el directorio de archivo si no existe
if (-not (Test-Path $ArchivePath)) {
    New-Item -ItemType Directory -Path $ArchivePath -Force | Out-Null
}

# Obtener la fecha de corte
$cutoffDate = (Get-Date).AddDays(-$DaysToKeep)
$archiveCutoffDate = (Get-Date).AddDays(-$DaysToKeepArchive)

Write-Host "Cleaning up IIS logs older than $DaysToKeep days from $LogPath" -ForegroundColor Green

# Obtener todos los archivos de log antiguos
$oldLogs = Get-ChildItem -Path $LogPath -Recurse -File | Where-Object { $_.LastWriteTime -lt $cutoffDate }

if ($oldLogs.Count -eq 0) {
    Write-Host "No old logs found." -ForegroundColor Yellow
    exit
}

foreach ($log in $oldLogs) {
    try {
        # Determinar la ruta de destino manteniendo la estructura de carpetas
        $relativePath = $log.FullName.Substring($LogPath.Length)
        $destinationDir = Join-Path $ArchivePath (Split-Path $relativePath -Parent)
        if (-not (Test-Path $destinationDir)) {
            New-Item -ItemType Directory -Path $destinationDir -Force | Out-Null
        }

        if ($Compress) {
            # Comprimir el archivo
            $zipFileName = "$($log.BaseName).zip"
            $zipPath = Join-Path $destinationDir $zipFileName
            Compress-Archive -Path $log.FullName -DestinationPath $zipPath -CompressionLevel Optimal
            Write-Host "Compressed and archived: $($log.Name) to $zipPath" -ForegroundColor Green
        }
        else {
            # Mover el archivo sin comprimir
            $destinationPath = Join-Path $destinationDir $log.Name
            Move-Item -Path $log.FullName -Destination $destinationPath -Force
            Write-Host "Archived: $($log.Name) to $destinationPath" -ForegroundColor Green
        }

        # Eliminar el archivo original
        Remove-Item -Path $log.FullName -Force
    }
    catch {
        Write-Host "Failed to process $($log.Name): $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Limpiar archivos archivados antiguos
Write-Host "Cleaning up archived logs older than $DaysToKeepArchive days from $ArchivePath" -ForegroundColor Green
$oldArchives = Get-ChildItem -Path $ArchivePath -Recurse -File | Where-Object { $_.LastWriteTime -lt $archiveCutoffDate }
foreach ($archive in $oldArchives) {
    try {
        Remove-Item -Path $archive.FullName -Force
        Write-Host "Deleted old archive: $($archive.Name)" -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to delete $($archive.Name): $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "IIS log cleanup completed." -ForegroundColor Green