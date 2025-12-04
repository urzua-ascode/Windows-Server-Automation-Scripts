<#
.SYNOPSIS
    Checks the health of a Windows Server and generates an HTML report.

.DESCRIPTION
    This script checks disk space, memory and CPU usage, critical services, and recent error events.
    It generates an HTML report and can send it via email.

.PARAMETER CriticalServices
    An array of service names considered critical. Default: 'Spooler', 'EventLog', 'LanmanServer'

.PARAMETER DiskThreshold
    The disk space threshold percentage for warning. Default: 80 (if usage is above 80%, it's a warning).

.PARAMETER EventLogDays
    Number of days to look back for error events. Default: 1

.PARAMETER SendEmail
    Switch to send the report via email.

.PARAMETER EmailParameters
    Hashtable containing email parameters (From, To, SmtpServer, etc.)

.EXAMPLE
    .\ServerHealthChecker.ps1 -CriticalServices 'DNS', 'DHCP' -DiskThreshold 90

.NOTES
    Author: Your Name
    Date:   $(Get-Date -Format 'yyyy-MM-dd')
#>

[CmdletBinding()]
param(
    [string[]]$CriticalServices = @('Spooler', 'EventLog', 'LanmanServer'),
    [int]$DiskThreshold = 80,
    [int]$EventLogDays = 1,
    [switch]$SendEmail,
    [hashtable]$EmailParameters
)

# Inicializar variables
$report = @()
$errors = @()
$warnings = @()
$server = $env:COMPUTERNAME
$checkTime = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'

# Función para agregar errores
function Add-Error {
    param([string]$Message)
    $errors += [PSCustomObject]@{
        Type   = 'Error'
        Message = $Message
    }
}

# Función para agregar advertencias
function Add-Warning {
    param([string]$Message)
    $warnings += [PSCustomObject]@{
        Type   = 'Warning'
        Message = $Message
    }
}

# 1. Verificar espacio en disco
try {
    $disks = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3"
    foreach ($disk in $disks) {
        $freeSpace = ($disk.FreeSpace / $disk.Size) * 100
        if ($freeSpace -lt (100 - $DiskThreshold)) {
            Add-Warning "Disk $($disk.DeviceID) has only $([math]::Round($freeSpace,2))% free space (below $((100 - $DiskThreshold))%)"
        }
        $report += [PSCustomObject]@{
            Check   = "Disk $($disk.DeviceID)"
            Status  = if ($freeSpace -lt (100 - $DiskThreshold)) { 'Warning' } else { 'OK' }
            Details = "Free: $([math]::Round($freeSpace,2))%"
        }
    }
}
catch {
    Add-Error "Failed to check disk space: $($_.Exception.Message)"
}

# 2. Verificar memoria y CPU
try {
    $memory = Get-CimInstance -ClassName Win32_OperatingSystem
    $totalMemory = [math]::Round($memory.TotalVisibleMemorySize / 1MB, 2)
    $freeMemory = [math]::Round($memory.FreePhysicalMemory / 1MB, 2)
    $memoryUsage = (($totalMemory - $freeMemory) / $totalMemory) * 100

    $cpu = Get-CimInstance -ClassName Win32_Processor
    $cpuLoad = $cpu.LoadPercentage

    if ($memoryUsage -gt $DiskThreshold) {
        Add-Warning "Memory usage is at $([math]::Round($memoryUsage,2))% (above $DiskThreshold%)"
    }
    if ($cpuLoad -gt $DiskThreshold) {
        Add-Warning "CPU usage is at $cpuLoad% (above $DiskThreshold%)"
    }

    $report += [PSCustomObject]@{
        Check   = 'Memory'
        Status  = if ($memoryUsage -gt $DiskThreshold) { 'Warning' } else { 'OK' }
        Details = "Usage: $([math]::Round($memoryUsage,2))%"
    }

    $report += [PSCustomObject]@{
        Check   = 'CPU'
        Status  = if ($cpuLoad -gt $DiskThreshold) { 'Warning' } else { 'OK' }
        Details = "Load: $cpuLoad%"
    }
}
catch {
    Add-Error "Failed to check memory/CPU: $($_.Exception.Message)"
}

# 3. Verificar servicios críticos
foreach ($service in $CriticalServices) {
    try {
        $svc = Get-Service -Name $service -ErrorAction Stop
        $status = $svc.Status
        if ($status -ne 'Running') {
            Add-Warning "Service $service is not running (status: $status)"
        }
        $report += [PSCustomObject]@{
            Check   = "Service $service"
            Status  = if ($status -eq 'Running') { 'OK' } else { 'Warning' }
            Details = "Status: $status"
        }
    }
    catch {
        Add-Error "Service $service not found or error: $($_.Exception.Message)"
    }
}

# 4. Verificar eventos de error recientes
try {
    $errorEvents = Get-WinEvent -FilterHashtable @{
        LogName   = 'System', 'Application'
        Level     = 2  # Error level
        StartTime = (Get-Date).AddDays(-$EventLogDays)
    } -MaxEvents 10 -ErrorAction Stop

    if ($errorEvents) {
        Add-Warning "Found $($errorEvents.Count) error events in the last $EventLogDays day(s)"
        $report += [PSCustomObject]@{
            Check   = 'Error Events'
            Status  = 'Warning'
            Details = "Count: $($errorEvents.Count)"
        }
    }
    else {
        $report += [PSCustomObject]@{
            Check   = 'Error Events'
            Status  = 'OK'
            Details = 'No errors found'
        }
    }
}
catch {
    Add-Error "Failed to retrieve error events: $($_.Exception.Message)"
}

# Generar reporte HTML
$htmlHead = @"
<!DOCTYPE html>
<html>
<head>
    <title>Server Health Report - $server</title>
    <style>
        body { font-family: Arial, sans-serif; }
        h1 { color: #333; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f2f2f2; }
        .OK { background-color: #d4edda; }
        .Warning { background-color: #fff3cd; }
        .Error { background-color: #f8d7da; }
    </style>
</head>
<body>
    <h1>Server Health Report - $server</h1>
    <p>Generated on: $checkTime</p>
"@

$htmlBody = $report | ConvertTo-Html -Property Check, Status, Details -Fragment

$htmlAlerts = ""
if ($warnings -or $errors) {
    $htmlAlerts = "<h2>Alerts</h2><ul>"
    foreach ($warning in $warnings) {
        $htmlAlerts += "<li class='Warning'>$($warning.Message)</li>"
    }
    foreach ($error in $errors) {
        $htmlAlerts += "<li class='Error'>$($error.Message)</li>"
    }
    $htmlAlerts += "</ul>"
}

$htmlTail = @"
</body>
</html>
"@

$htmlReport = $htmlHead + $htmlBody + $htmlAlerts + $htmlTail

# Guardar reporte en disco
$reportPath = "C:\HealthReports\ServerHealth_$server_$(Get-Date -Format 'yyyyMMdd_HHmmss').html"
$htmlReport | Out-File -FilePath $reportPath -Encoding UTF8

Write-Host "Report generated at $reportPath" -ForegroundColor Green

# Enviar por correo si se especifica
if ($SendEmail -and $EmailParameters) {
    try {
        $emailBody = $htmlReport
        Send-MailMessage @EmailParameters -Body $emailBody -BodyAsHtml
        Write-Host "Email sent successfully." -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to send email: $($_.Exception.Message)" -ForegroundColor Red
    }
}