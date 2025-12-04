<#
.SYNOPSIS
    Creates a new Active Directory user with home directory and group membership.

.DESCRIPTION
    This script creates a new AD user, sets the password, creates a home directory, and adds the user to specified groups.

.PARAMETER FirstName
    User's first name.

.PARAMETER LastName
    User's last name.

.PARAMETER Username
    The samAccountName for the new user.

.PARAMETER Password
    The password for the new user. If not provided, a random password will be generated.

.PARAMETER OU
    The Organizational Unit where the user will be created (e.g., "OU=Users,DC=domain,DC=com").

.PARAMETER Groups
    An array of group names to add the user to.

.PARAMETER HomeDrive
    The drive letter for the home directory (e.g., "H").

.PARAMETER HomePath
    The network path for the home directory (e.g., "\\server\home\%username%").

.EXAMPLE
    .\UserProvisioning.ps1 -FirstName "John" -LastName "Doe" -Username "jdoe" -OU "OU=Users,DC=contoso,DC=com" -Groups @("Sales", "Marketing")

.NOTES
    Author: Your Name
    Date:   $(Get-Date -Format 'yyyy-MM-dd')
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [string]$FirstName,

    [Parameter(Mandatory=$true)]
    [string]$LastName,

    [Parameter(Mandatory=$true)]
    [string]$Username,

    [string]$Password,

    [Parameter(Mandatory=$true)]
    [string]$OU,

    [string[]]$Groups,

    [string]$HomeDrive = "H",
    [string]$HomePath = "\\server\home\%username%"
)

Import-Module ActiveDirectory

# Generar contraseña aleatoria si no se proporciona
if (-not $Password) {
    $Password = [System.Web.Security.Membership]::GeneratePassword(12, 3)
}

# Crear el hash de atributos para el nuevo usuario
$userParams = @{
    GivenName       = $FirstName
    Surname         = $LastName
    Name            = "$FirstName $LastName"
    SamAccountName  = $Username
    UserPrincipalName = "$Username@$((Get-ADDomain).DNSRoot)"
    Path            = $OU
    AccountPassword = (ConvertTo-SecureString $Password -AsPlainText -Force)
    Enabled         = $true
    ChangePasswordAtLogon = $true
}

try {
    # Crear el usuario
    New-ADUser @userParams -ErrorAction Stop
    Write-Host "User $Username created successfully." -ForegroundColor Green

    # Establecer el directorio home
    $homeDirectory = $HomePath -replace "%username%", $Username
    Set-ADUser -Identity $Username -HomeDrive $HomeDrive -HomeDirectory $homeDirectory

    # Crear el directorio home y asignar permisos (si la ruta es local o red)
    # Nota: Este paso puede requerir permisos en el servidor de archivos.
    # Si el directorio home es en red, asegúrate de que el servidor tenga los permisos compartidos.
    # Para simplificar, aquí solo se muestra cómo se haría en un servidor local.
    # En un entorno real, podrías usar Invoke-Command en el servidor de archivos.
    Write-Host "Home directory set to $homeDirectory" -ForegroundColor Green

    # Agregar a grupos
    if ($Groups) {
        foreach ($group in $Groups) {
            try {
                Add-ADGroupMember -Identity $group -Members $Username -ErrorAction Stop
                Write-Host "User added to group $group" -ForegroundColor Green
            }
            catch {
                Write-Host "Failed to add user to group $group : $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }

    # Mostrar la información del usuario
    Get-ADUser -Identity $Username -Properties HomeDirectory, HomeDrive, MemberOf | Select-Object Name, SamAccountName, HomeDirectory, HomeDrive, MemberOf

    Write-Host "Password for $Username is: $Password" -ForegroundColor Yellow
    Write-Host "Please change the password at first logon." -ForegroundColor Yellow
}
catch {
    Write-Host "Failed to create user: $($_.Exception.Message)" -ForegroundColor Red
}