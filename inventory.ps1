# ============================================================
# EQUIPMENT INVENTORY REPORT
# ============================================================

$ErrorActionPreference = "SilentlyContinue"

# ============================================================
# PROGRAM SETTINGS
# ============================================================

$ProgramName    = "Equipment Inventory Report"
$ProgramVersion = "1.0.0"

# ============================================================
# START
# ============================================================

Clear-Host

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " $ProgramName" -ForegroundColor Cyan
Write-Host " Version: $ProgramVersion" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Report generating..." -ForegroundColor Yellow
Write-Host "Please wait..." -ForegroundColor DarkGray
Write-Host ""

# ============================================================
# ADDITIONAL INFORMATION
# ============================================================

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " ADDITIONAL INFORMATION" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$ResponsiblePerson = Read-Host "Responsible person (Full Name)"
$ResponsiblePhone  = Read-Host "Phone"
$UnitName          = Read-Host "Unit / Department"
$Location          = Read-Host "Location"
$InventoryNumber   = Read-Host "Inventory number"
$ExtraSoftware     = Read-Host "Additional software"
$Notes             = Read-Host "Notes"

Write-Host ""
Write-Host "Information collected." -ForegroundColor Green
Write-Host ""
Write-Host "Starting hardware inventory..." -ForegroundColor Yellow
Write-Host ""

# ============================================================
# PATHS
# ============================================================

if ($MyInvocation.MyCommand.Path) {
    $BaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
}
else {
    $BaseDir = (Get-Location).Path
}

$ReportDir = Join-Path $BaseDir "Reports"

if (!(Test-Path $ReportDir)) {
    New-Item -ItemType Directory -Path $ReportDir -Force | Out-Null
}

$ComputerName = $env:COMPUTERNAME

$SafeComputerName = $ComputerName -replace '[\\/:*?"<>|]', '_'

$DateStamp = Get-Date -Format "yyyyMMdd_HHmmss"

$ReportFile = Join-Path `
    $ReportDir `
    ("Inventory_{0}_{1}.txt" -f $SafeComputerName, $DateStamp)

$Report = New-Object System.Collections.Generic.List[string]

# ============================================================
# FUNCTIONS
# ============================================================

function Add-Line {
    param(
        [string]$Text
    )
    $Report.Add($Text)
}

function Add-Section {
    param(
        [string]$Title
    )
    Add-Line ""
    Add-Line "============================================================"
    Add-Line $Title
    Add-Line "============================================================"
}

function Show-Progress {
    param(
        [string]$Text
    )
    Write-Host ("[+] {0}" -f $Text) -ForegroundColor DarkGray
}

function Get-SafeValue {
    param(
        $Value,
        [string]$Default = "no data"
    )

    if ($null -eq $Value) {
        return $Default
    }

    $Text = [string]$Value

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return $Default
    }

    return $Text.Trim()
}

function Get-IPv4 {
    param(
        [int]$InterfaceIndex
    )

    $IPs = Get-NetIPAddress `
        -InterfaceIndex $InterfaceIndex `
        -AddressFamily IPv4 `
        -ErrorAction SilentlyContinue |
        Where-Object {
            $_.IPAddress -notmatch '^127\.' -and
            $_.IPAddress -notmatch '^169\.254\.'
        } |
        Select-Object -ExpandProperty IPAddress

    if ($IPs) {
        return ($IPs -join ", ")
    }

    return "none"
}

# ============================================================
# HEADER
# ============================================================

Add-Line "============================================================"
Add-Line "EQUIPMENT INVENTORY REPORT"
Add-Line ("Computer Name : {0}" -f $ComputerName)
Add-Line ("Date          : {0}" -f (Get-Date))
Add-Line "============================================================"

Add-Section "RESPONSIBLE INFORMATION"

Add-Line ("Responsible Person : {0}" -f $ResponsiblePerson)
Add-Line ("Phone              : {0}" -f $ResponsiblePhone)
Add-Line ("Unit / Department  : {0}" -f $UnitName)
Add-Line ("Location           : {0}" -f $Location)
Add-Line ("Inventory Number   : {0}" -f $InventoryNumber)
Add-Line ("Additional Software: {0}" -f $ExtraSoftware)
Add-Line ("Notes              : {0}" -f $Notes)

# ============================================================
# SYSTEM
# ============================================================

Show-Progress "Collecting system information..."

$Computer = Get-CimInstance Win32_ComputerSystem
$Product  = Get-CimInstance Win32_ComputerSystemProduct

Add-Section "SYSTEM"

Add-Line ("Computer Name : {0}" -f $ComputerName)
Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $Computer.Manufacturer))
Add-Line ("Model         : {0}" -f (Get-SafeValue $Computer.Model))
Add-Line ("Serial        : {0}" -f (Get-SafeValue $Product.IdentifyingNumber))
Add-Line ("UUID          : {0}" -f (Get-SafeValue $Product.UUID))
Add-Line ("Domain        : {0}" -f (Get-SafeValue $Computer.Domain))
Add-Line ("Domain Role   : {0}" -f $Computer.DomainRole)
Add-Line ("Current User  : {0}" -f $env:USERNAME)

# ============================================================
# WINDOWS
# ============================================================

Show-Progress "Collecting Windows information..."

$OS = Get-CimInstance Win32_OperatingSystem

Add-Section "WINDOWS"

Add-Line ("Edition       : {0}" -f (Get-SafeValue $OS.Caption))
Add-Line ("Version       : {0}" -f (Get-SafeValue $OS.Version))
Add-Line ("Build         : {0}" -f (Get-SafeValue $OS.BuildNumber))
Add-Line ("OS Version    : {0}" -f (Get-SafeValue $OS.Version))

if ($OS.OSArchitecture) {
    Add-Line ("Architecture  : {0}" -f $OS.OSArchitecture)
}

if ($OS.InstallDate) {
    Add-Line ("Install Date  : {0}" -f $OS.InstallDate)
}

try {
    $LastBoot = Get-CimInstance Win32_OperatingSystem

    if ($LastBoot.LastBootUpTime) {
        Add-Line ("Last Boot     : {0}" -f $LastBoot.LastBootUpTime)
    }
}
catch {}

# ============================================================
# WINDOWS LICENSE
# ============================================================

Show-Progress "Collecting Windows license information..."

Add-Section "WINDOWS LICENSE"

try {

    $LicService = Get-CimInstance SoftwareLicensingService

    $OemKey = $LicService.OA3xOriginalProductKey

    if (![string]::IsNullOrWhiteSpace($OemKey)) {

        Add-Line "OEM Key found in UEFI/BIOS"
        Add-Line ("Product Key   : {0}" -f $OemKey)

    }
    else {
        Add-Line "OEM Key not found in UEFI/BIOS"

        $WinLic = Get-CimInstance SoftwareLicensingProduct |
            Where-Object {
                $_.Name -match "Windows" -and
                $_.PartialProductKey
            } |
            Select-Object -First 1

        if ($WinLic) {
            Add-Line ("Installed Key : *****-*****-*****-*****-{0}" -f $WinLic.PartialProductKey)
        }
        else {
            Add-Line "Installed Key : no data"
        }
    }

}
catch {
    Add-Line "Unable to read licensing information"
}

# ============================================================
# ACTIVE USERS
# ============================================================

Show-Progress "Collecting active users information..."

Add-Section "ACTIVE USERS"

try {

    # --------------------------------------------------------
    # Current user
    # --------------------------------------------------------

    $CurrentUser = (Get-CimInstance Win32_ComputerSystem).UserName

    if ([string]::IsNullOrWhiteSpace($CurrentUser)) {
        $CurrentUser = $env:USERNAME
    }

    # --------------------------------------------------------
    # Get local Administrators group
    # --------------------------------------------------------

    $AdminMembers = @()

    try {

        $AdminMembers = Get-LocalGroupMember `
            -SID "S-1-5-32-544" `
            -ErrorAction Stop |
            Select-Object -ExpandProperty Name

    }
    catch {}

    # --------------------------------------------------------
    # Current user
    # --------------------------------------------------------

    $CurrentIsAdmin = $false

    foreach ($Admin in $AdminMembers) {

        if ($Admin -ieq $CurrentUser) {
            $CurrentIsAdmin = $true
            break
        }

        if ($Admin -match '\\') {

            $AdminUser = ($Admin -split '\\')[-1]

            if ($AdminUser -ieq $CurrentUser) {
                $CurrentIsAdmin = $true
                break
            }
        }
    }

    if ($CurrentIsAdmin) {
        Add-Line ("Current User : {0} (Administrator)" -f $CurrentUser)
    }
    else {
        Add-Line ("Current User : {0}" -f $CurrentUser)
    }

    # --------------------------------------------------------
    # Active local users
    # --------------------------------------------------------

    Add-Line ""
    Add-Line "Active Users:"

    $LocalUsers = Get-LocalUser |
        Where-Object {
            $_.Enabled -eq $true
        } |
        Sort-Object Name

    if ($LocalUsers) {

        foreach ($User in $LocalUsers) {

            $UserName = $User.Name
            $IsAdmin  = $false

            foreach ($Admin in $AdminMembers) {

                if ($Admin -match '\\') {
                    $AdminUser = ($Admin -split '\\')[-1]
                }
                else {
                    $AdminUser = $Admin
                }

                if ($AdminUser -ieq $UserName) {
                    $IsAdmin = $true
                    break
                }
            }

            # Current user is already shown separately
            if ($UserName -ieq ($CurrentUser -split '\\')[-1]) {
                continue
            }

            if ($IsAdmin) {
                Add-Line ("  {0} (Administrator)" -f $UserName)
            }
            else {
                Add-Line ("  {0}" -f $UserName)
            }
        }
    }
    else {
        Add-Line "  No active local users found"
    }

}
catch {
    Add-Line "Unable to collect users information"
}

# ============================================================
# MOTHERBOARD
# ============================================================

Show-Progress "Collecting motherboard information..."

$Board = Get-CimInstance Win32_BaseBoard

Add-Section "MOTHERBOARD"

Add-Line ("Model         : {0}" -f (Get-SafeValue $Board.Product))
Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $Board.Manufacturer))
Add-Line ("Serial        : {0}" -f (Get-SafeValue $Board.SerialNumber))

# ============================================================
# BIOS
# ============================================================

Show-Progress "Collecting BIOS information..."

$Bios = Get-CimInstance Win32_BIOS

Add-Section "BIOS"

Add-Line ("Vendor        : {0}" -f (Get-SafeValue $Bios.Manufacturer))
Add-Line ("Version       : {0}" -f (Get-SafeValue $Bios.SMBIOSBIOSVersion))

if ($Bios.ReleaseDate) {
    Add-Line ("Release Date  : {0}" -f $Bios.ReleaseDate)
}

Add-Line ("Serial        : {0}" -f (Get-SafeValue $Bios.SerialNumber))

# ============================================================
# CPU
# ============================================================

Show-Progress "Collecting CPU information..."

Add-Section "CPU"

Get-CimInstance Win32_Processor | ForEach-Object {

    Add-Line ("Name          : {0}" -f (Get-SafeValue $_.Name))
    Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $_.Manufacturer))
    Add-Line ("Processor ID  : {0}" -f (Get-SafeValue $_.ProcessorId))
    Add-Line ("Cores         : {0}" -f $_.NumberOfCores)
    Add-Line ("Logical CPUs  : {0}" -f $_.NumberOfLogicalProcessors)
    Add-Line ("Max Clock     : {0} MHz" -f $_.MaxClockSpeed)
    Add-Line ""
}

# ============================================================
# RAM
# ============================================================

Show-Progress "Collecting RAM information..."

Add-Section "RAM"

$RAMModules = Get-CimInstance Win32_PhysicalMemory

$totalRAM = 0

foreach ($RAM in $RAMModules) {

    $SizeGB = [math]::Round($RAM.Capacity / 1GB, 0)

    $totalRAM += $RAM.Capacity

    Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $RAM.Manufacturer "Unknown"))
    Add-Line ("Model         : {0}" -f (Get-SafeValue $RAM.PartNumber.Trim()))
    Add-Line ("Size          : {0} GB" -f $SizeGB)
    Add-Line ("Speed         : {0} MHz" -f $RAM.Speed)
    Add-Line ("Serial        : {0}" -f (Get-SafeValue $RAM.SerialNumber))
    Add-Line ""
}

Add-Line ("Total RAM     : {0} GB" -f [math]::Round($totalRAM / 1GB, 0))
Add-Line ("Modules       : {0}" -f $RAMModules.Count)

# ============================================================
# STORAGE
# ============================================================

Show-Progress "Collecting physical disk information..."

Add-Section "STORAGE - PHYSICAL DISKS"

$Disks = Get-CimInstance Win32_DiskDrive

foreach ($Disk in $Disks) {

    $SizeGB = [math]::Round($Disk.Size / 1GB, 2)
    $SizeGiB = [math]::Round($Disk.Size / 1GB, 2)

    $Interface = Get-SafeValue $Disk.InterfaceType

    $MediaType = Get-SafeValue $Disk.MediaType

    Add-Line ("Model              : {0}" -f (Get-SafeValue $Disk.Model))
    Add-Line ("Capacity           : {0} GB" -f $SizeGB)
    Add-Line ("Windows Size       : {0} GiB" -f $SizeGiB)
    Add-Line ("Serial             : {0}" -f (Get-SafeValue $Disk.SerialNumber))
    Add-Line ("Interface          : {0}" -f $Interface)
    Add-Line ("Media Type         : {0}" -f $MediaType)
    Add-Line ("Device ID          : {0}" -f (Get-SafeValue $Disk.DeviceID))
    Add-Line ""
}

# ============================================================
# BITLOCKER
# ============================================================

Show-Progress "Collecting BitLocker information..."

Add-Section "BITLOCKER"

try {
    $BitLockerOutput = manage-bde -status 2>&1 | Out-String
    if ([string]::IsNullOrWhiteSpace($BitLockerOutput)) {
        Add-Line "BitLocker information not available."
    }
    else {
        # ----------------------------------------------------
        # Get volumes
        # ----------------------------------------------------
        $Volumes = @()
        foreach ($Line in ($BitLockerOutput -split "`r?`n")) {
            if ($Line -match '^\s*Volume\s+([A-Z]:)') {
                $Volumes += $Matches[1]
            }
        }

        $Volumes = $Volumes | Select-Object -Unique
        if (-not $Volumes) {
            Add-Line "BitLocker volumes not found."
        }
        else {

            $EncryptedVolumes   = @()
            $UnencryptedVolumes = @()
            $InProgressVolumes  = @()

            # ------------------------------------------------
            # Process each volume
            # ------------------------------------------------

            foreach ($Drive in $Volumes) {

                $StatusOutput = manage-bde -status $Drive 2>&1 |
                    Out-String

                # --------------------------------------------
                # Encryption percentage
                # --------------------------------------------

                $Percentage = "unknown"

                if ($StatusOutput -match `
                    'Percentage Encrypted:\s*([0-9]+(?:\.[0-9]+)?)%') {

                    $Percentage = $Matches[1]
                }

                # --------------------------------------------
                # Volume status
                # --------------------------------------------

                $Status = "Unknown"

                if ($StatusOutput -match `
                    'Conversion Status:\s*Fully Encrypted') {
                    $Status = "Fully Encrypted"
                    $EncryptedVolumes += $Drive
                }
                elseif ($StatusOutput -match `
                    'Conversion Status:\s*Encryption in Progress') {
                    $Status = "Encryption in Progress"
                    $InProgressVolumes += "$Drive ($Percentage%)"
                }
                elseif ($StatusOutput -match `
                    'Conversion Status:\s*Fully Decrypted') {
                    $Status = "Fully Decrypted"
                    $UnencryptedVolumes += $Drive
                }

                # --------------------------------------------
                # Protection status
                # --------------------------------------------

                $Protection = "Unknown"

                if ($StatusOutput -match `
                    'Protection Status:\s*Protection On') {
                    $Protection = "On"
                }
                elseif ($StatusOutput -match `
                    'Protection Status:\s*Protection Off') {
                    $Protection = "Off"
                }

                # --------------------------------------------
                # Output
                # --------------------------------------------

                Add-Line ("Volume            : {0}" -f $Drive)
                Add-Line ("Status            : {0}" -f $Status)
                Add-Line ("Encryption        : {0}%" -f $Percentage)
                Add-Line ("Protection        : {0}" -f $Protection)
                Add-Line ""
            }

            # =================================================
            # SUMMARY
            # =================================================

            if ($EncryptedVolumes.Count -gt 0) {
                Add-Line (
                    "Encrypted volumes : {0}" -f
                    ($EncryptedVolumes -join ", ")
                )
            }
            else {
                Add-Line "Encrypted volumes : none"
            }

            if ($InProgressVolumes.Count -gt 0) {
                Add-Line (
                    "Encryption in progress : {0}" -f
                    ($InProgressVolumes -join ", ")
                )
            }

            if ($UnencryptedVolumes.Count -gt 0) {
                Add-Line (
                    "Unencrypted volumes : {0}" -f
                    ($UnencryptedVolumes -join ", ")
                )
            }
            else {
                Add-Line "Unencrypted volumes : none"
            }
        }
    }

}
catch {

    Add-Line "Unable to collect BitLocker information."
}

# ============================================================
# VIDEO ADAPTERS
# ============================================================

Show-Progress "Collecting video adapter information..."

Add-Section "VIDEO ADAPTERS"

Get-CimInstance Win32_VideoController |
ForEach-Object {

    Add-Line ("Model         : {0}" -f (Get-SafeValue $_.Name))
    Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $_.AdapterCompatibility))

    if ($_.AdapterRAM) {
        $VRAM = [math]::Round($_.AdapterRAM / 1GB, 2)
        Add-Line ("Memory        : {0} GB" -f $VRAM)
    }

    Add-Line ("Driver        : {0}" -f (Get-SafeValue $_.DriverVersion))
    Add-Line ""
}

# ============================================================
# MONITORS
# ============================================================

Show-Progress "Collecting monitor information..."

Add-Section "MONITORS"

$Monitors = Get-CimInstance `
    -Namespace root\wmi `
    WmiMonitorID

if ($Monitors) {

    foreach ($M in $Monitors) {
        $Name = (
            $M.UserFriendlyName |
            Where-Object { $_ -ne 0 } |
            ForEach-Object { [char]$_ }
        ) -join ""

        $Serial = (
            $M.SerialNumberID |
            Where-Object { $_ -ne 0 } |
            ForEach-Object { [char]$_ }
        ) -join ""

        if ([string]::IsNullOrWhiteSpace($Name)) {
            $Name = "Unknown Monitor"
        }

        if ([string]::IsNullOrWhiteSpace($Serial)) {
            $Serial = "no data"
        }

        Add-Line ("Model         : {0}" -f $Name)
        Add-Line ("Serial        : {0}" -f $Serial)
        Add-Line ""
    }

}
else {
    Add-Line "Monitor information not available."

}

# ============================================================
# PRIMARY IP ADDRESS
# ============================================================

Show-Progress "Determining primary IP address..."

$ipAddress = "N/A"

$vpn = Get-NetAdapter |
    Where-Object {
        $_.Status -eq 'Up' -and
        $_.InterfaceDescription -match 'OpenVPN|TAP|TUN'
    } |
    Select-Object -First 1

if ($vpn) {
    $vpnIP = Get-NetIPAddress `
        -InterfaceIndex $vpn.ifIndex `
        -AddressFamily IPv4 `
        -ErrorAction SilentlyContinue

    if ($vpnIP) {
        $ipAddress = $vpnIP.IPAddress
    }

}
else {

    $localIP = Get-NetIPAddress -AddressFamily IPv4 |
        Where-Object {
            $_.IPAddress -notmatch '^(127|169)'
        } |
        Select-Object -First 1

    if ($localIP) {
        $ipAddress = $localIP.IPAddress
    }
}

Add-Section "NETWORK"

Add-Line ("Primary IP    : {0}" -f $ipAddress)

# ============================================================
# ETHERNET
# ============================================================

Show-Progress "Collecting Ethernet information..."

Add-Section "ETHERNET"

$EthernetAdapters = Get-NetAdapter |
    Where-Object {
        $_.HardwareInterface -eq $true -and
        $_.InterfaceDescription -notmatch 'Wireless|Wi-Fi|802.11|Bluetooth'
    }

if ($EthernetAdapters) {

    foreach ($Adapter in $EthernetAdapters) {
        $IPv4 = Get-NetIPAddress `
            -InterfaceIndex $Adapter.ifIndex `
            -AddressFamily IPv4 `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.IPAddress -notmatch '^(127\.|169\.254\.)'
            } |
            Select-Object -ExpandProperty IPAddress

        if (-not $IPv4) {
            $IPv4 = "none"
        }
        else {
            $IPv4 = $IPv4 -join ", "
        }

        Add-Line ("Model         : {0}" -f $Adapter.InterfaceDescription)
        Add-Line ("Status        : {0}" -f $Adapter.Status)
        Add-Line ("MAC           : {0}" -f $Adapter.MacAddress)
        Add-Line ("IPv4          : {0}" -f $IPv4)
        Add-Line ""
    }

}
else {
    Add-Line "Physical Ethernet adapter not found."
}

# ============================================================
# WI-FI
# ============================================================

Show-Progress "Collecting Wi-Fi information..."

Add-Section "WI-FI"

$WiFiAdapters = Get-NetAdapter |
    Where-Object {
        $_.HardwareInterface -eq $true -and
        $_.InterfaceDescription -match 'Wireless|Wi-Fi|802.11|WLAN' -and
        $_.InterfaceDescription -notmatch 'Wi-Fi Direct'
    }

if ($WiFiAdapters) {

    foreach ($Adapter in $WiFiAdapters) {
        $IPv4 = Get-NetIPAddress `
            -InterfaceIndex $Adapter.ifIndex `
            -AddressFamily IPv4 `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.IPAddress -notmatch '^(127\.|169\.254\.)'
            } |
            Select-Object -ExpandProperty IPAddress

        if (-not $IPv4) {
            $IPv4 = "none"
        }
        else {
            $IPv4 = $IPv4 -join ", "
        }

        Add-Line ("Model         : {0}" -f $Adapter.InterfaceDescription)
        Add-Line ("Status        : {0}" -f $Adapter.Status)
        Add-Line ("MAC           : {0}" -f $Adapter.MacAddress)
        Add-Line ("IPv4          : {0}" -f $IPv4)
        Add-Line ""
    }

}
else {
    Add-Line "Physical Wi-Fi adapter not found."
}

# ============================================================
# BLUETOOTH
# ============================================================

Show-Progress "Collecting Bluetooth information..."

Add-Section "BLUETOOTH"

$BluetoothRadio = Get-PnpDevice -PresentOnly |
    Where-Object {
        $_.InstanceId -match '^SWD\\RADIO\\BLUETOOTH_[0-9A-Fa-f]{12}$'
    } |
    Select-Object -First 1

if ($BluetoothRadio) {
    $BTMac = $null
    if ($BluetoothRadio.InstanceId -match 'BLUETOOTH_([0-9A-Fa-f]{12})$') {
        $BTMacRaw = $Matches[1]
        $BTMac = ($BTMacRaw -replace '(.{2})(?=.)', '$1-').ToUpper()
    }

    # Find physical Bluetooth controller
    $BTController = Get-PnpDevice -PresentOnly |
        Where-Object {
            $_.Class -eq "Bluetooth" -and
            $_.FriendlyName -notmatch "Microsoft Bluetooth Enumerator|RFCOMM"
        } |
        Select-Object -First 1

    if ($BTController) {
        Add-Line ("Device        : {0}" -f (Get-SafeValue $BTController.FriendlyName))
        Add-Line ("Status        : {0}" -f (Get-SafeValue $BTController.Status))
        Add-Line ("MAC           : {0}" -f $(if ($BTMac) { $BTMac } else { "no data" }))
        Add-Line ""

    }
    else {
        Add-Line "Bluetooth radio found, physical controller not identified."
        Add-Line ("MAC           : {0}" -f $(if ($BTMac) { $BTMac } else { "no data" }))
        Add-Line ""

    }
}
else {
    Add-Line "Bluetooth adapter not found."
}

# ============================================================
# WEB CAMERAS
# ============================================================

Show-Progress "Collecting camera information..."

Add-Section "WEB CAMERAS"

$Cameras = Get-PnpDevice |
Where-Object {
    $_.Class -eq "Camera" -or
    $_.FriendlyName -match "Camera|Webcam|Integrated Camera"

}

if ($Cameras) {
    foreach ($Camera in $Cameras) {
        Add-Line ("Device        : {0}" -f (Get-SafeValue $Camera.FriendlyName))
        Add-Line ("Status        : {0}" -f (Get-SafeValue $Camera.Status))
        Add-Line ""
    }

}
else {
    Add-Line "Cameras not found."

}

# ============================================================
# MICROPHONES
# ============================================================

Show-Progress "Collecting microphone information..."

Add-Section "MICROPHONES"

$Microphones = Get-CimInstance Win32_SoundDevice |
Where-Object {
    $_.Name -match "Microphone|Mic|Array"
}

if ($Microphones) {
    foreach ($Mic in $Microphones) {
        Add-Line ("Device        : {0}" -f (Get-SafeValue $Mic.Name))
        Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $Mic.Manufacturer))
        Add-Line ("Status        : {0}" -f (Get-SafeValue $Mic.Status))
        Add-Line ""
    }

}
else {
    Add-Line "Microphones not found."

}

# ============================================================
# AUDIO DEVICES
# ============================================================

Show-Progress "Collecting audio device information..."

Add-Section "AUDIO DEVICES"

$AudioDevices = Get-CimInstance Win32_SoundDevice

foreach ($Audio in $AudioDevices) {
    Add-Line ("Device        : {0}" -f (Get-SafeValue $Audio.Name))
    Add-Line ("Manufacturer  : {0}" -f (Get-SafeValue $Audio.Manufacturer))
    Add-Line ("Status        : {0}" -f (Get-SafeValue $Audio.Status))
    Add-Line ""
}

# ============================================================
# BATTERY
# ============================================================

Show-Progress "Collecting battery information..."

$Battery = Get-CimInstance Win32_Battery

if ($Battery) {
    Add-Section "BATTERY"
    foreach ($B in $Battery) {
        Add-Line ("Name          : {0}" -f (Get-SafeValue $B.Name))
        Add-Line ("Device ID     : {0}" -f (Get-SafeValue $B.DeviceID))
        Add-Line ("Status        : {0}" -f (Get-SafeValue $B.Status))

        if ($null -ne $B.EstimatedChargeRemaining) {
            Add-Line ("Charge        : {0} %" -f $B.EstimatedChargeRemaining)
        }

        Add-Line ""
    }
}

# ============================================================
# ESET
# ============================================================

Show-Progress "Collecting ESET information..."

Add-Section "ESET"

# ============================================================
# ESET INSTALLATION CHECK
# ============================================================

$ESET_Installed = $false
$ESET_Product   = "N/A"
$ESET_Version   = "N/A"

$uninstallPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

foreach ($path in $uninstallPaths) {
    $apps = Get-ItemProperty `
        -Path $path `
        -ErrorAction SilentlyContinue |
        Where-Object {
            $_.DisplayName -like "ESET*"
        }

    foreach ($app in $apps) {
        $ESET_Installed = $true
        if ($ESET_Product -eq "N/A") {
            $ESET_Product = $app.DisplayName
            $ESET_Version = $app.DisplayVersion
        }
    }
}

if ($ESET_Installed) {
    Add-Line "ESET Installed : Yes"
    Add-Line ("ESET Product   : {0}" -f $ESET_Product)
    Add-Line ("ESET Version   : {0}" -f $ESET_Version)
}
else {

    Add-Line "ESET Installed : No"

}

# ============================================================
# ESET PRODUCT INSTANCE ID
# ============================================================

$ESET_PID = "N/A"

$reg = "HKLM:\SOFTWARE\ESET\RemoteAdministrator\Agent\CurrentVersion\Info"

if (Test-Path $reg) {
    $ESET_PID = Get-ItemPropertyValue `
        -Path $reg `
        -Name "ProductInstanceID" `
        -ErrorAction SilentlyContinue
    if ([string]::IsNullOrWhiteSpace($ESET_PID)) {
        $ESET_PID = "N/A"
    }
}

Add-Line ("ProductInstanceID : {0}" -f $ESET_PID)

# ============================================================
# ESET OFFLINE BASE
# ============================================================

$offlinePath = "C:\ESETBase\dll"

if (Test-Path $offlinePath) {
    $hasFiles = Get-ChildItem `
        -Path $offlinePath `
        -File `
        -Recurse `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($hasFiles) {
        Add-Line "Offline ESET Base : found"
        Add-Line "Offline Base Path : C:\ESETBase\dll"

    }
    else {
        Add-Line "Offline ESET Base : folder exists, files not found"
    }

}
else {
    Add-Line "Offline ESET Base : not found"
}
# ============================================================
# END
# ============================================================

Add-Line ""
Add-Line "============================================================"
Add-Line "END OF REPORT"
Add-Line "============================================================"

# ============================================================
# SAVE
# ============================================================

Show-Progress "Saving report..."

$Report |
Out-File `
    -FilePath $ReportFile `
    -Encoding UTF8 `
    -Force

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " REPORT GENERATED" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host $ReportFile -ForegroundColor Yellow
Write-Host ""

Pause