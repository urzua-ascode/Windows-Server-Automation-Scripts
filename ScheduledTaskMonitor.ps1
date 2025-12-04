<#
.SYNOPSIS
    Monitors critical scheduled tasks and sends alerts if they failed.

.DESCRIPTION
    This script checks the last run result of specified scheduled tasks and sends an email alert if any failed.

.PARAMETER TaskNames
    An array of scheduled task names to monitor. If not provided, it will monitor all tasks.

.PARAMETER SendAlert
    Switch to send an email alert on failure.

.PARAMETER EmailParameters
    Hashtable containing email parameters (From, To, SmtpServer, etc.)

.EXAMPLE
    .\ScheduledTaskMonitor.ps1 -TaskNames 'Backup', 'DiskCleanup' -SendAlert

.NOTES
    Author: Your Name
    Date:   $(Get-Date -Format 'yyyy-MM-dd')
#>

[CmdletBinding()]
param(
    [string[]]$TaskNames,
    [switch]$SendAlert,
    [hashtable]$EmailParameters
)

# Si no se especifican tareas, obtener todas las tareas
if (-not $TaskNames) {
    $tasks = Get-ScheduledTask
}
else {
    $tasks = @()
    foreach ($taskName in $TaskNames) {
        try {
            $task = Get-ScheduledTask -TaskName $taskName -ErrorAction Stop
            $tasks += $task
        }
        catch {
            Write-Host "Task $taskName not found." -ForegroundColor Red
        }
    }
}

$failedTasks = @()

foreach ($task in $tasks) {
    $taskInfo = $task | Get-ScheduledTaskInfo
    $lastRunResult = $taskInfo.LastTaskResult

    # Códigos de resultado: 0 es éxito, otros son errores.
    if ($lastRunResult -ne 0) {
        $failedTasks += [PSCustomObject]@{
            TaskName = $task.TaskName
            LastRunTime = $taskInfo.LastRunTime
            LastResult = $lastRunResult
        }
        Write-Host "Task $($task.TaskName) failed with result code $lastRunResult" -ForegroundColor Red
    }
    else {
        Write-Host "Task $($task.TaskName) succeeded." -ForegroundColor Green
    }
}

# Enviar alerta si hay tareas fallidas y se especificó SendAlert
if ($failedTasks.Count -gt 0 -and $SendAlert -and $EmailParameters) {
    $emailBody = "<h2>Scheduled Task Monitor Alert</h2>"
    $emailBody += "<p>The following scheduled tasks failed on $($env:COMPUTERNAME):</p>"
    $emailBody += $failedTasks | ConvertTo-Html -Property TaskName, LastRunTime, LastResult -Fragment
    $emailBody += "<p>Please investigate.</p>"

    try {
        Send-MailMessage @EmailParameters -Body $emailBody -BodyAsHtml -Subject "Scheduled Task Alert - $($env:COMPUTERNAME)"
        Write-Host "Alert email sent." -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to send alert email: $($_.Exception.Message)" -ForegroundColor Red
    }
}
elseif ($failedTasks.Count -eq 0) {
    Write-Host "All monitored tasks succeeded." -ForegroundColor Green
}