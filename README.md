# Windows Server Automation Scripts

This repository contains 5 PowerShell scripts for automating common Windows Server tasks.

## Scripts

1. **ServerHealthChecker.ps1**: Monitors server health and generates HTML reports.
2. **UserProvisioning.ps1**: Automates Active Directory user creation.
3. **IISLogCleanup.ps1**: Cleans and archives old IIS logs.
4. **ScheduledTaskMonitor.ps1**: Monitors critical scheduled tasks.
5. **WSUSCleanup.ps1**: Performs maintenance on WSUS server.

## Requirements

- Windows Server 2012 R2 or higher.
- PowerShell 5.1 or higher.
- Appropriate permissions for each script (e.g., AD permissions for user provisioning).

## Usage

Each script includes detailed help. Use `Get-Help .\ScriptName.ps1 -Full` to view help.

## License

MIT License.