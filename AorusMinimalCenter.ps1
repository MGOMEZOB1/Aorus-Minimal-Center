#Requires -Version 5.1
# Aorus Minimal Center (Replica Ligera Estilo Original - Sin GPU NVIDIA)

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Management

[System.Windows.Forms.Application]::EnableVisualStyles()

# --- Conexion WMI (Gigabyte ACPI) ---
$script:scope = $null; $script:setInst = $null; $script:getInst = $null

function Connect-Wmi {
    try {
        if ($null -eq $script:scope -or -not $script:scope.IsConnected -or $null -eq $script:setInst -or $null -eq $script:getInst) {
            $co = New-Object System.Management.ConnectionOptions
            $co.EnablePrivileges = $true
            $co.Impersonation = [System.Management.ImpersonationLevel]::Impersonate
            $script:scope = New-Object System.Management.ManagementScope("root\WMI", $co)
            $script:scope.Connect()
            $mcSet = New-Object System.Management.ManagementClass($script:scope, (New-Object System.Management.ManagementPath("GB_WMIACPI_Set")), $null)
            $mcGet = New-Object System.Management.ManagementClass($script:scope, (New-Object System.Management.ManagementPath("GB_WMIACPI_Get")), $null)
            $script:setInst = $null; foreach ($i in $mcSet.GetInstances()) { $script:setInst = $i; break }
            $script:getInst = $null; foreach ($i in $mcGet.GetInstances()) { $script:getInst = $i; break }
        }
        return ($null -ne $script:setInst -and $null -ne $script:getInst)
    } catch { return $false }
}

function Invoke-WmiSet([string]$method, [byte]$val) {
    try {
        if (-not (Connect-Wmi)) { return $false }
        $inParams = $script:setInst.GetMethodParameters($method)
        $inParams["Data"] = $val
        $null = $script:setInst.InvokeMethod($method, $inParams, $null)
        return $true
    } catch { return $false }
}

function Invoke-WmiGet([string]$method) {
    try {
        if (-not (Connect-Wmi)) { return 0 }
        $outParams = $script:getInst.InvokeMethod($method, $null, $null)
        if ($null -ne $outParams -and $null -ne $outParams["Data"]) { return [uint32]$outParams["Data"] }
    } catch {}
    return 0
}

function Convert-Rpm([uint32]$raw) {
    if ($raw -eq 0) { return 0 }
    return ((($raw -band 0xFF) -shl 8) -bor (($raw -shr 8) -band 0xFF))
}

# --- Ventiladores ---
function Set-FanAuto {
    Invoke-WmiSet "SetFanSpeed" 0 | Out-Null; Invoke-WmiSet "SetTurboMode" 0 | Out-Null
    Invoke-WmiSet "SetSuperQuiet" 0 | Out-Null; Invoke-WmiSet "SetFixedFanStatus" 0 | Out-Null
    Invoke-WmiSet "SetStepFanStatus" 0 | Out-Null; Invoke-WmiSet "SetAutoFanStatus" 1 | Out-Null
}
function Set-FanQuiet {
    Set-FanFixed 20
}
function Set-FanTurbo {
    Invoke-WmiSet "SetAutoFanStatus" 0 | Out-Null; Invoke-WmiSet "SetStepFanStatus" 0 | Out-Null
    Invoke-WmiSet "SetFixedFanStatus" 0 | Out-Null; Invoke-WmiSet "SetSuperQuiet" 0 | Out-Null
    Invoke-WmiSet "SetTurboMode" 0 | Out-Null; Invoke-WmiSet "SetFixedFanSpeed" 229 | Out-Null
    Invoke-WmiSet "SetGPUFanDuty" 229 | Out-Null; Invoke-WmiSet "SetFanSpeed" 1 | Out-Null
}
function Set-FanFixed([int]$pct) {
    $reg = [byte][Math]::Max(0, [Math]::Min(229, [Math]::Round($pct * 229 / 100)))
    Invoke-WmiSet "SetFanSpeed" 0 | Out-Null; Invoke-WmiSet "SetTurboMode" 0 | Out-Null
    Invoke-WmiSet "SetSuperQuiet" 0 | Out-Null; Invoke-WmiSet "SetAutoFanStatus" 0 | Out-Null
    Invoke-WmiSet "SetStepFanStatus" 0 | Out-Null; Invoke-WmiSet "SetFixedFanStatus" 1 | Out-Null
    Invoke-WmiSet "SetFixedFanSpeed" $reg | Out-Null; Invoke-WmiSet "SetGPUFanDuty" $reg | Out-Null
}

# --- CPU Boost y Energia ---
$SUB_PROCESSOR   = "54533251-82be-4824-96c1-47b60b740d00"
$PERFBOOSTMODE   = "be337238-0d82-4146-a960-4f3749d470c7"
$PROCTHROTTLEMAX = "bc5038f7-23e0-4960-96da-33abaf5935ec"

function Set-CpuBoostMode([int]$mode, [int]$maxState) {
    powercfg -attributes $SUB_PROCESSOR $PERFBOOSTMODE -ATTRIB_HIDE 2>$null | Out-Null
    powercfg /setacvalueindex SCHEME_CURRENT $SUB_PROCESSOR $PERFBOOSTMODE $mode | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT $SUB_PROCESSOR $PERFBOOSTMODE $mode | Out-Null
    powercfg /setacvalueindex SCHEME_CURRENT $SUB_PROCESSOR $PROCTHROTTLEMAX $maxState | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT $SUB_PROCESSOR $PROCTHROTTLEMAX $maxState | Out-Null
    powercfg /setactive SCHEME_CURRENT | Out-Null
}
function Set-PowerPlan([string]$guid) { powercfg /setactive $guid | Out-Null }

function Get-ActivePowerPlanName {
    try { $out = (powercfg /getactivescheme) -join " "; if ($out -match '\(([^)]+)\)') { return $Matches[1] } } catch {}
    return "Desconocido"
}
function Get-CpuBoostCode {
    try {
        powercfg -attributes $SUB_PROCESSOR $PERFBOOSTMODE -ATTRIB_HIDE 2>$null | Out-Null
        $out = (powercfg /q SCHEME_CURRENT $SUB_PROCESSOR $PERFBOOSTMODE) -join "`n"
        if ($out -match '(?:corriente alterna actual|CA actual|AC Power Setting Index):\s*0x([0-9a-fA-F]+)') {
            return [Convert]::ToInt32($Matches[1], 16)
        }
    } catch {}
    return -1
}
function Set-Brightness([int]$pct) {
    try {
        $mon = Get-CimInstance -Namespace root\WMI -ClassName WmiMonitorBrightnessMethods -ErrorAction Stop
        $mon | Invoke-CimMethod -MethodName WmiSetBrightness -Arguments @{ Brightness = [byte]$pct; Timeout = [uint32]1 } | Out-Null
    } catch {}
}
function Get-Brightness {
    try { return [int](Get-CimInstance -Namespace root\WMI -ClassName WmiMonitorBrightness -ErrorAction Stop).CurrentBrightness } catch { return 80 }
}
function Set-BatteryLimit([int]$pct) {
    if ($pct -ge 100) { Invoke-WmiSet "SetChargePolicy" 0 | Out-Null; Invoke-WmiSet "SetChargeStop" 100 | Out-Null }
    else { Invoke-WmiSet "SetChargePolicy" 1 | Out-Null; Invoke-WmiSet "SetChargeStop" ([byte]$pct) | Out-Null }
}

# --- Info estatica de hardware ---
$script:cpuName = "Intel Core i7"
$script:ramSpec = "DDR4 32 GB"
$script:diskModel = "SSD NVMe"
$script:diskPct = 50
$script:diskText = "C: -- GB"
try {
    $c = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    $script:cpuName = ($c.Name -replace '\(R\)|\(TM\)', '').Trim()
} catch {}
try {
    $mems = Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop
    $gb = [Math]::Round((($mems | Measure-Object Capacity -Sum).Sum) / 1GB)
    $spd = ($mems | Select-Object -First 1).ConfiguredClockSpeed
    if (-not $spd) { $spd = ($mems | Select-Object -First 1).Speed }
    $script:ramSpec = "DDR4 $spd MHz $gb GB"
} catch {}
try {
    $d = Get-CimInstance Win32_DiskDrive -ErrorAction Stop | Select-Object -First 1
    if ($d) { $script:diskModel = "$($d.Model) $([Math]::Round($d.Size/1GB, 1)) GB" }
    $v = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction Stop
    if ($v -and $v.Size -gt 0) {
        $used = $v.Size - $v.FreeSpace
        $script:diskPct = [int][Math]::Round(($used / $v.Size) * 100)
        $script:diskText = "Usado: $([Math]::Round($used/1GB,0)) GB / $([Math]::Round($v.Size/1GB,0)) GB"
    }
} catch {}

# Contadores de CPU/RAM en vivo
$script:cpuCounter = $null
try { $script:cpuCounter = New-Object System.Diagnostics.PerformanceCounter("Processor", "% Processor Time", "_Total"); $null = $script:cpuCounter.NextValue() } catch {}

# Estado dinamico para gauges
$script:valCpuLoad = 0
$script:valCpuTemp = 0
$script:valRamLoad = 0
$script:valFan1    = 0
$script:valFan2    = 0
$script:valBatPct  = 100

# --- Paleta Aorus Minimal Center Original ---
$cBlack   = [System.Drawing.Color]::FromArgb(0, 0, 0)
$cTabBg   = [System.Drawing.Color]::FromArgb(20, 20, 22)
$cCard    = [System.Drawing.Color]::FromArgb(18, 19, 22)
$cBtn     = [System.Drawing.Color]::FromArgb(28, 30, 36)
$cOrange  = [System.Drawing.Color]::FromArgb(255, 102, 0)
$cWhite   = [System.Drawing.Color]::FromArgb(245, 245, 245)
$cMuted   = [System.Drawing.Color]::FromArgb(145, 145, 152)
$cLine    = [System.Drawing.Color]::FromArgb(55, 55, 62)

$form = New-Object System.Windows.Forms.Form
$form.Text = "Aorus Minimal Center"
$form.Size = New-Object System.Drawing.Size(960, 585)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.BackColor = $cBlack
$form.ForeColor = $cWhite
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)

$iconPath = "$PSScriptRoot\app.ico"
if (Test-Path $iconPath) { $form.Icon = New-Object System.Drawing.Icon($iconPath) }

# --- Barra superior AORUS ---
$pnlTop = New-Object System.Windows.Forms.Panel
$pnlTop.Location = New-Object System.Drawing.Point(0, 0)
$pnlTop.Size = New-Object System.Drawing.Size(960, 34)
$pnlTop.BackColor = [System.Drawing.Color]::FromArgb(12, 12, 14)
$pnlTop.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $pen = New-Object System.Drawing.Pen($cOrange, 2)
    $g.DrawLine($pen, 0, 32, 960, 32)
    $g.DrawLine($pen, 250, 0, 280, 32)
    $pen.Dispose()
})
$form.Controls.Add($pnlTop)

$lblTopTitle = New-Object System.Windows.Forms.Label
$lblTopTitle.Text = "Aorus Minimal Center"
$lblTopTitle.Font = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Bold)
$lblTopTitle.ForeColor = $cOrange
$lblTopTitle.Location = New-Object System.Drawing.Point(24, 6)
$lblTopTitle.AutoSize = $true
$pnlTop.Controls.Add($lblTopTitle)

# --- Barra de Pestanas ---
$pnlTabs = New-Object System.Windows.Forms.Panel
$pnlTabs.Location = New-Object System.Drawing.Point(0, 34)
$pnlTabs.Size = New-Object System.Drawing.Size(960, 48)
$pnlTabs.BackColor = $cTabBg
$form.Controls.Add($pnlTabs)

function New-TabBtn([string]$text, [int]$x, [int]$w) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, 0)
    $b.Size = New-Object System.Drawing.Size($w, 48)
    $b.FlatStyle = "Flat"
    $b.FlatAppearance.BorderSize = 0
    $b.BackColor = $cTabBg
    $b.ForeColor = $cMuted
    $b.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $b
}

$tabDash = New-TabBtn "Smart Dashboard" 10 232
$tabFan  = New-TabBtn "Fan Control" 244 232
$tabMgr  = New-TabBtn "Manager" 478 232
$tabUtil = New-TabBtn "Utilities" 712 232
$pnlTabs.Controls.AddRange(@($tabDash, $tabFan, $tabMgr, $tabUtil))

$tabIndicator = New-Object System.Windows.Forms.Panel
$tabIndicator.Location = New-Object System.Drawing.Point(10, 44)
$tabIndicator.Size = New-Object System.Drawing.Size(232, 4)
$tabIndicator.BackColor = $cOrange
$pnlTabs.Controls.Add($tabIndicator)
$tabIndicator.BringToFront()

# --- Contenedores de Pestanas ---
$pageDash = New-Object System.Windows.Forms.Panel; $pageDash.Location = New-Object System.Drawing.Point(0, 82); $pageDash.Size = New-Object System.Drawing.Size(960, 420); $pageDash.BackColor = $cBlack
$pageFan  = New-Object System.Windows.Forms.Panel; $pageFan.Location  = New-Object System.Drawing.Point(0, 82); $pageFan.Size  = New-Object System.Drawing.Size(960, 420); $pageFan.BackColor  = $cBlack; $pageFan.Visible = $false
$pageMgr  = New-Object System.Windows.Forms.Panel; $pageMgr.Location  = New-Object System.Drawing.Point(0, 82); $pageMgr.Size  = New-Object System.Drawing.Size(960, 420); $pageMgr.BackColor  = $cBlack; $pageMgr.Visible = $false
$pageUtil = New-Object System.Windows.Forms.Panel; $pageUtil.Location = New-Object System.Drawing.Point(0, 82); $pageUtil.Size = New-Object System.Drawing.Size(960, 420); $pageUtil.BackColor = $cBlack; $pageUtil.Visible = $false
$form.Controls.AddRange(@($pageDash, $pageFan, $pageMgr, $pageUtil))

# ==========================================================
# PAGE 1: SMART DASHBOARD (4 Gauges circulares + Info abajo)
# ==========================================================
$pnlGauges = New-Object System.Windows.Forms.Panel
$pnlGauges.Location = New-Object System.Drawing.Point(0, 0)
$pnlGauges.Size = New-Object System.Drawing.Size(960, 230)
$pnlGauges.BackColor = $cBlack
$pnlGauges.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic").SetValue($pnlGauges, $true, $null)
$pnlGauges.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

    $items = @(
        @{ Title = "CPU Loading";     Val = $script:valCpuLoad; Max = 100; Unit = "%";  X = 72  },
        @{ Title = "CPU Temp";        Val = $script:valCpuTemp; Max = 100; Unit = "°C"; X = 296 },
        @{ Title = "Memory Loading";  Val = $script:valRamLoad; Max = 100; Unit = "%";  X = 520 },
        @{ Title = "Disk Used Space"; Val = $script:diskPct;    Max = 100; Unit = "%";  X = 744 }
    )
    $fTitle = New-Object System.Drawing.Font("Segoe UI", 9.5)
    $fVal   = New-Object System.Drawing.Font("Segoe UI", 26, [System.Drawing.FontStyle]::Regular)
    $fUnit  = New-Object System.Drawing.Font("Segoe UI", 11)
    $bOrange = New-Object System.Drawing.SolidBrush($cOrange)
    $bWhite  = New-Object System.Drawing.SolidBrush($cWhite)
    $pRing   = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(70, 70, 75), 1.5)
    $pArc    = New-Object System.Drawing.Pen($cOrange, 6)

    foreach ($it in $items) {
        $rect = New-Object System.Drawing.Rectangle($it.X, 46, 142, 142)
        $arcRect = New-Object System.Drawing.Rectangle(($it.X + 7), 53, 128, 128)
        $szT = $g.MeasureString($it.Title, $fTitle)
        $g.DrawString($it.Title, $fTitle, $bOrange, ($it.X + 71 - $szT.Width / 2), 18)
        $g.DrawEllipse($pRing, $rect)
        $sweep = [Math]::Max(0, [Math]::Min(360, ($it.Val / $it.Max) * 360))
        if ($sweep -gt 0) { $g.DrawArc($pArc, $arcRect, -90, $sweep) }
        $vStr = "$($it.Val)"
        $szV = $g.MeasureString($vStr, $fVal)
        $szU = $g.MeasureString($it.Unit, $fUnit)
        $totW = $szV.Width + $szU.Width - 6
        $sx = $it.X + 71 - ($totW / 2)
        $g.DrawString($vStr, $fVal, $bWhite, $sx, 94)
        $g.DrawString($it.Unit, $fUnit, $bWhite, ($sx + $szV.Width - 6), 112)
    }

    # Linea divisoria inferior
    $pDiv = New-Object System.Drawing.Pen($cLine, 1)
    $g.DrawLine($pDiv, 30, 224, 930, 224)
    $fTitle.Dispose(); $fVal.Dispose(); $fUnit.Dispose(); $bOrange.Dispose(); $bWhite.Dispose(); $pRing.Dispose(); $pArc.Dispose(); $pDiv.Dispose()
})
$pageDash.Controls.Add($pnlGauges)

# --- Seccion inferior del Dashboard (3 columnas) ---
# Columna 1: Disk Information
$lblDiskH = New-Object System.Windows.Forms.Label; $lblDiskH.Text = "Disk Information"; $lblDiskH.ForeColor = $cOrange; $lblDiskH.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblDiskH.Location = New-Object System.Drawing.Point(34, 240); $lblDiskH.AutoSize = $true
$lblDiskM = New-Object System.Windows.Forms.Label; $lblDiskM.Text = $script:diskModel; $lblDiskM.ForeColor = $cOrange; $lblDiskM.Font = New-Object System.Drawing.Font("Segoe UI", 8.8); $lblDiskM.Location = New-Object System.Drawing.Point(34, 264); $lblDiskM.Size = New-Object System.Drawing.Size(260, 20)
$lblDiskS = New-Object System.Windows.Forms.Label; $lblDiskS.Text = "Health Status : OK (C:)`r`n$($script:diskText)"; $lblDiskS.ForeColor = $cWhite; $lblDiskS.Font = New-Object System.Drawing.Font("Segoe UI", 8.8); $lblDiskS.Location = New-Object System.Drawing.Point(34, 290); $lblDiskS.Size = New-Object System.Drawing.Size(250, 38)
$pnlDiskBar = New-Object System.Windows.Forms.Panel; $pnlDiskBar.Location = New-Object System.Drawing.Point(34, 338); $pnlDiskBar.Size = New-Object System.Drawing.Size(220, 7); $pnlDiskBar.BackColor = $cLine
$pnlDiskFill = New-Object System.Windows.Forms.Panel; $pnlDiskFill.Location = New-Object System.Drawing.Point(0, 0); $pnlDiskFill.Size = New-Object System.Drawing.Size([int](220 * $script:diskPct / 100), 7); $pnlDiskFill.BackColor = $cOrange
$pnlDiskBar.Controls.Add($pnlDiskFill)
$pageDash.Controls.AddRange(@($lblDiskH, $lblDiskM, $lblDiskS, $pnlDiskBar))

# Columna 2: Device Information & CPU Boost (bloques clickables estilo original)
$lblDevH = New-Object System.Windows.Forms.Label; $lblDevH.Text = "Device Information & CPU Boost"; $lblDevH.ForeColor = $cOrange; $lblDevH.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblDevH.Location = New-Object System.Drawing.Point(322, 240); $lblDevH.AutoSize = $true
$pageDash.Controls.Add($lblDevH)

function New-BoostBlock([string]$text, [int]$x) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = New-Object System.Drawing.Point($x, 268); $b.Size = New-Object System.Drawing.Size(88, 28)
    $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderColor = $cBlack; $b.BackColor = [System.Drawing.Color]::FromArgb(200, 200, 205); $b.ForeColor = $cBlack
    $b.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold); $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $b
}
$blkOff = New-BoostBlock "Boost OFF" 322
$blkEff = New-BoostBlock "Eficiente" 412
$blkMax = New-BoostBlock "Maximo" 502
$boostBlocks = @($blkOff, $blkEff, $blkMax)
$pageDash.Controls.AddRange($boostBlocks)

$lblCpuSpec = New-Object System.Windows.Forms.Label; $lblCpuSpec.Text = "CPU: $($script:cpuName)"; $lblCpuSpec.ForeColor = $cWhite; $lblCpuSpec.Font = New-Object System.Drawing.Font("Segoe UI", 8.8); $lblCpuSpec.Location = New-Object System.Drawing.Point(322, 306); $lblCpuSpec.Size = New-Object System.Drawing.Size(280, 22)
$lblRamSpec = New-Object System.Windows.Forms.Label; $lblRamSpec.Text = "RAM: $($script:ramSpec)"; $lblRamSpec.ForeColor = $cWhite; $lblRamSpec.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold); $lblRamSpec.Location = New-Object System.Drawing.Point(322, 336); $lblRamSpec.Size = New-Object System.Drawing.Size(280, 22)
$lblGpuNote = New-Object System.Windows.Forms.Label; $lblGpuNote.Text = "GPU: Intel UHD (Modo sin RTX)"; $lblGpuNote.ForeColor = $cMuted; $lblGpuNote.Font = New-Object System.Drawing.Font("Segoe UI", 8.5); $lblGpuNote.Location = New-Object System.Drawing.Point(322, 364); $lblGpuNote.Size = New-Object System.Drawing.Size(280, 20)
$pageDash.Controls.AddRange(@($lblCpuSpec, $lblRamSpec, $lblGpuNote))

# Columna 3: Battery, Power Plan & Fan Information
$lblBatH = New-Object System.Windows.Forms.Label; $lblBatH.Text = "Battery Information"; $lblBatH.ForeColor = $cOrange; $lblBatH.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblBatH.Location = New-Object System.Drawing.Point(626, 240); $lblBatH.AutoSize = $true
$lblBatV = New-Object System.Windows.Forms.Label; $lblBatV.Text = "Status: OK   |   --%"; $lblBatV.ForeColor = $cWhite; $lblBatV.Font = New-Object System.Drawing.Font("Segoe UI", 8.8); $lblBatV.Location = New-Object System.Drawing.Point(626, 264); $lblBatV.AutoSize = $true
$lblPlanH = New-Object System.Windows.Forms.Label; $lblPlanH.Text = "Power Plan"; $lblPlanH.ForeColor = $cOrange; $lblPlanH.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblPlanH.Location = New-Object System.Drawing.Point(804, 240); $lblPlanH.AutoSize = $true
$lblPlanV = New-Object System.Windows.Forms.Label; $lblPlanV.Text = "--"; $lblPlanV.ForeColor = $cWhite; $lblPlanV.Font = New-Object System.Drawing.Font("Segoe UI", 8.8); $lblPlanV.Location = New-Object System.Drawing.Point(804, 264); $lblPlanV.Size = New-Object System.Drawing.Size(140, 36)

$lblFanH = New-Object System.Windows.Forms.Label; $lblFanH.Text = "Fan Information"; $lblFanH.ForeColor = $cOrange; $lblFanH.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblFanH.Location = New-Object System.Drawing.Point(626, 322); $lblFanH.AutoSize = $true
$lblDashFan1 = New-Object System.Windows.Forms.Label; $lblDashFan1.Text = "Fan 1:   -- RPM"; $lblDashFan1.ForeColor = $cWhite; $lblDashFan1.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblDashFan1.Location = New-Object System.Drawing.Point(626, 348); $lblDashFan1.AutoSize = $true
$lblDashFan2 = New-Object System.Windows.Forms.Label; $lblDashFan2.Text = "Fan 2:   -- RPM"; $lblDashFan2.ForeColor = $cWhite; $lblDashFan2.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblDashFan2.Location = New-Object System.Drawing.Point(626, 374); $lblDashFan2.AutoSize = $true
$pageDash.Controls.AddRange(@($lblBatH, $lblBatV, $lblPlanH, $lblPlanV, $lblFanH, $lblDashFan1, $lblDashFan2))

# ==========================================================
# PAGE 2: FAN CONTROL
# ==========================================================
function New-ActionBtn([string]$text, [int]$x, [int]$y, [int]$w, [int]$h, [bool]$primary = $false) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = New-Object System.Drawing.Point($x, $y); $b.Size = New-Object System.Drawing.Size($w, $h)
    $b.FlatStyle = "Flat"; $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    if ($primary) { $b.BackColor = $cOrange; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderSize = 0; $b.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold) }
    else { $b.BackColor = $cBtn; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderColor = $cLine }
    return $b
}

$lblFanPageT = New-Object System.Windows.Forms.Label; $lblFanPageT.Text = "CONTROL DE VENTILADORES (AMBOS SINCRONIZADOS)"; $lblFanPageT.ForeColor = $cOrange; $lblFanPageT.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold); $lblFanPageT.Location = New-Object System.Drawing.Point(40, 28); $lblFanPageT.AutoSize = $true
$lblFanLive  = New-Object System.Windows.Forms.Label; $lblFanLive.Text = "CPU: -- °C    |    Fan 1: -- RPM    |    Fan 2: -- RPM"; $lblFanLive.ForeColor = $cWhite; $lblFanLive.Font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold); $lblFanLive.Location = New-Object System.Drawing.Point(40, 66); $lblFanLive.AutoSize = $true

$btnQuiet = New-ActionBtn "Silencioso" 40 124 260 46
$btnAuto  = New-ActionBtn "Normal (Auto)" 340 124 260 46
$btnTurbo = New-ActionBtn "Maximo (Turbo / Fn+Esc)" 640 124 260 46
$fanBtns  = @($btnQuiet, $btnAuto, $btnTurbo)

$lblSliderFan = New-Object System.Windows.Forms.Label; $lblSliderFan.Text = "Velocidad manual fija (ambos ventiladores): 60%"; $lblSliderFan.ForeColor = $cMuted; $lblSliderFan.Font = New-Object System.Drawing.Font("Segoe UI", 10); $lblSliderFan.Location = New-Object System.Drawing.Point(40, 210); $lblSliderFan.AutoSize = $true
$sliderFan = New-Object System.Windows.Forms.TrackBar; $sliderFan.Location = New-Object System.Drawing.Point(40, 240); $sliderFan.Size = New-Object System.Drawing.Size(560, 45); $sliderFan.Minimum = 20; $sliderFan.Maximum = 100; $sliderFan.TickFrequency = 10; $sliderFan.Value = 60; $sliderFan.BackColor = $cBlack
$btnApplyFan = New-ActionBtn "Aplicar %" 640 240 260 44 $true
$pageFan.Controls.AddRange(@($lblFanPageT, $lblFanLive, $btnQuiet, $btnAuto, $btnTurbo, $lblSliderFan, $sliderFan, $btnApplyFan))

# ==========================================================
# PAGE 3: MANAGER (Planes, Bateria, Pantalla y Hardware EC)
# ==========================================================
$lblMgr1 = New-Object System.Windows.Forms.Label; $lblMgr1.Text = "PLANES DE ENERGIA (WINDOWS)"; $lblMgr1.ForeColor = $cOrange; $lblMgr1.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold); $lblMgr1.Location = New-Object System.Drawing.Point(40, 18); $lblMgr1.AutoSize = $true
$btnPlanSaver = New-ActionBtn "Ahorro de energia" 40 42 270 36
$btnPlanBal   = New-ActionBtn "Equilibrado" 335 42 270 36
$btnPlanHigh  = New-ActionBtn "Alto rendimiento" 630 42 270 36
$planBtns = @($btnPlanSaver, $btnPlanBal, $btnPlanHigh)

$lblMgr2 = New-Object System.Windows.Forms.Label; $lblMgr2.Text = "BATERIA Y CARGA INTELIGENTE"; $lblMgr2.ForeColor = $cOrange; $lblMgr2.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold); $lblMgr2.Location = New-Object System.Drawing.Point(40, 96); $lblMgr2.AutoSize = $true
$btnBat60   = New-ActionBtn "Limite 60%" 40 120 202 36
$btnBat80   = New-ActionBtn "Limite 80%" 254 120 202 36
$btnBat100  = New-ActionBtn "Carga 100%" 468 120 202 36
$btnBatSmart = New-ActionBtn "Smart Charge" 682 120 218 36
$batBtns = @($btnBat60, $btnBat80, $btnBat100, $btnBatSmart)

$lblMgr3 = New-Object System.Windows.Forms.Label; $lblMgr3.Text = "PANTALLA"; $lblMgr3.ForeColor = $cOrange; $lblMgr3.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold); $lblMgr3.Location = New-Object System.Drawing.Point(40, 174); $lblMgr3.AutoSize = $true
$curBright = Get-Brightness
$lblBright = New-Object System.Windows.Forms.Label; $lblBright.Text = "Brillo de pantalla: $curBright%"; $lblBright.ForeColor = $cMuted; $lblBright.Location = New-Object System.Drawing.Point(40, 198); $lblBright.AutoSize = $true
$sliderBright = New-Object System.Windows.Forms.TrackBar; $sliderBright.Location = New-Object System.Drawing.Point(40, 220); $sliderBright.Size = New-Object System.Drawing.Size(560, 40); $sliderBright.Minimum = 10; $sliderBright.Maximum = 100; $sliderBright.TickFrequency = 10; $sliderBright.Value = [Math]::Max(10, [Math]::Min(100, $curBright)); $sliderBright.BackColor = $cBlack
$btnScreenOff = New-ActionBtn "Apagar Pantalla" 630 220 270 36

$lblMgr4 = New-Object System.Windows.Forms.Label; $lblMgr4.Text = "DISPOSITIVOS Y HARDWARE (EC)"; $lblMgr4.ForeColor = $cOrange; $lblMgr4.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold); $lblMgr4.Location = New-Object System.Drawing.Point(40, 276); $lblMgr4.AutoSize = $true
$chkWifi    = New-Object System.Windows.Forms.CheckBox; $chkWifi.Text    = "Wi-Fi";                $chkWifi.Checked    = $true;  $chkWifi.Location    = New-Object System.Drawing.Point(40, 306);  $chkWifi.AutoSize    = $true
$chkBt      = New-Object System.Windows.Forms.CheckBox; $chkBt.Text      = "Bluetooth";            $chkBt.Checked      = $true;  $chkBt.Location      = New-Object System.Drawing.Point(170, 306); $chkBt.AutoSize      = $true
$chkCam     = New-Object System.Windows.Forms.CheckBox; $chkCam.Text     = "Camara";               $chkCam.Checked     = $true;  $chkCam.Location     = New-Object System.Drawing.Point(320, 306); $chkCam.AutoSize     = $true
$chkTouch   = New-Object System.Windows.Forms.CheckBox; $chkTouch.Text   = "Touchpad";             $chkTouch.Checked   = $true;  $chkTouch.Location   = New-Object System.Drawing.Point(460, 306); $chkTouch.AutoSize   = $true
$chkMute    = New-Object System.Windows.Forms.CheckBox; $chkMute.Text    = "Silenciar Audio";      $chkMute.Checked    = $false; $chkMute.Location    = New-Object System.Drawing.Point(610, 306); $chkMute.AutoSize    = $true
$chkUsbSlp  = New-Object System.Windows.Forms.CheckBox; $chkUsbSlp.Text  = "Carga USB Suspension"; $chkUsbSlp.Checked  = $false; $chkUsbSlp.Location  = New-Object System.Drawing.Point(40, 344);  $chkUsbSlp.AutoSize  = $true
$chkUsbHib  = New-Object System.Windows.Forms.CheckBox; $chkUsbHib.Text  = "Carga USB Hibernacion";$chkUsbHib.Checked  = $false; $chkUsbHib.Location  = New-Object System.Drawing.Point(260, 344); $chkUsbHib.AutoSize  = $true
$chkCool    = New-Object System.Windows.Forms.CheckBox; $chkCool.Text    = "Smart Cool (EC)";      $chkCool.Checked    = $false; $chkCool.Location    = New-Object System.Drawing.Point(500, 344); $chkCool.AutoSize    = $true
$chkWinLock = New-Object System.Windows.Forms.CheckBox; $chkWinLock.Text = "Bloquear Tecla Win";   $chkWinLock.Checked = $false; $chkWinLock.Location = New-Object System.Drawing.Point(680, 344); $chkWinLock.AutoSize = $true
$pageMgr.Controls.AddRange(@($lblMgr1, $btnPlanSaver, $btnPlanBal, $btnPlanHigh, $lblMgr2, $btnBat60, $btnBat80, $btnBat100, $btnBatSmart, $lblMgr3, $lblBright, $sliderBright, $btnScreenOff, $lblMgr4, $chkWifi, $chkBt, $chkCam, $chkTouch, $chkMute, $chkUsbSlp, $chkUsbHib, $chkCool, $chkWinLock))

# ==========================================================
# PAGE 5: UTILITIES (HERRAMIENTAS DEL SISTEMA)
# ==========================================================
$lblUtl1 = New-Object System.Windows.Forms.Label; $lblUtl1.Text = "SMART UTILITIES — HERRAMIENTAS DEL SISTEMA"; $lblUtl1.ForeColor = $cOrange; $lblUtl1.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblUtl1.Location = New-Object System.Drawing.Point(40, 22); $lblUtl1.AutoSize = $true
$btnUtlTask   = New-ActionBtn "Administrador de Tareas" 40 52 270 40
$btnUtlDev    = New-ActionBtn "Administrador de Dispositivos" 335 52 270 40
$btnUtlPower  = New-ActionBtn "Opciones de Energia (Windows)" 630 52 270 40
$btnUtlMsInfo = New-ActionBtn "Informacion del Sistema" 40 104 270 40
$btnUtlClean  = New-ActionBtn "Liberador de Espacio en Disco" 335 104 270 40
$btnUtlEvent  = New-ActionBtn "Visor de Eventos" 630 104 270 40

$lblUtl2 = New-Object System.Windows.Forms.Label; $lblUtl2.Text = "ACTUALIZACIONES, DRIVERS Y PERFIL PANTONE"; $lblUtl2.ForeColor = $cOrange; $lblUtl2.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblUtl2.Location = New-Object System.Drawing.Point(40, 174); $lblUtl2.AutoSize = $true
$btnUtlWinUpd = New-ActionBtn "Windows Update (Drivers/SO)" 40 204 270 42
$btnUtlGigUpd = New-ActionBtn "Drivers Oficiales AORUS 17G" 335 204 270 42
$btnUtlWinget = New-ActionBtn "Buscar Updates Apps (Winget)" 630 204 270 42
$btnUtlColor  = New-ActionBtn "Calibracion Pantone (Color)" 40 260 270 42
$btnUtlIccDir = New-ActionBtn "Carpeta Perfiles Pantone" 335 260 270 42

$pageUtil.Controls.AddRange(@($lblUtl1, $btnUtlTask, $btnUtlDev, $btnUtlPower, $btnUtlMsInfo, $btnUtlClean, $btnUtlEvent, $lblUtl2, $btnUtlWinUpd, $btnUtlGigUpd, $btnUtlWinget, $btnUtlColor, $btnUtlIccDir))

# --- Footer con logo oficial AORUS centrado ---
$pnlFooter = New-Object System.Windows.Forms.Panel
$pnlFooter.Location = New-Object System.Drawing.Point(0, 502)
$pnlFooter.Size = New-Object System.Drawing.Size(960, 48)
$pnlFooter.BackColor = $cBlack
$pnlFooter.Add_Paint({
    param($s, $e)
    $p = New-Object System.Drawing.Pen($cOrange, 2)
    $e.Graphics.DrawLine($p, 350, 24, 445, 24)
    $e.Graphics.DrawLine($p, 515, 24, 610, 24)
    $p.Dispose()
})
$form.Controls.Add($pnlFooter)

if (Test-Path $iconPath) {
    $picFoot = New-Object System.Windows.Forms.PictureBox
    $picFoot.Location = New-Object System.Drawing.Point(460, 4)
    $picFoot.Size = New-Object System.Drawing.Size(40, 40)
    $picFoot.SizeMode = "Zoom"
    $picFoot.Image = (New-Object System.Drawing.Icon($iconPath, 48, 48)).ToBitmap()
    $pnlFooter.Controls.Add($picFoot)
}

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = "Conectado"
$lblStatus.ForeColor = $cMuted
$lblStatus.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblStatus.Location = New-Object System.Drawing.Point(24, 15)
$lblStatus.Size = New-Object System.Drawing.Size(310, 20)
$pnlFooter.Controls.Add($lblStatus)

# --- Helpers de estado y pestanas ---
function Switch-Tab($activeTab, $activePage) {
    foreach ($t in @($tabDash, $tabFan, $tabMgr, $tabUtil)) { $t.ForeColor = if ($t -eq $activeTab) { $cOrange } else { $cMuted } }
    $tabIndicator.Location = New-Object System.Drawing.Point($activeTab.Location.X, 44)
    $pageDash.Visible = ($activePage -eq $pageDash)
    $pageFan.Visible  = ($activePage -eq $pageFan)
    $pageMgr.Visible  = ($activePage -eq $pageMgr)
    $pageUtil.Visible = ($activePage -eq $pageUtil)
}
$tabDash.Add_Click({ Switch-Tab $tabDash $pageDash })
$tabFan.Add_Click({ Switch-Tab $tabFan $pageFan })
$tabMgr.Add_Click({ Switch-Tab $tabMgr $pageMgr })
$tabUtil.Add_Click({ Switch-Tab $tabUtil $pageUtil })
Switch-Tab $tabDash $pageDash

function Highlight-Btns($list, $active) {
    foreach ($b in $list) {
        if ($b -eq $active) { $b.BackColor = $cOrange; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderColor = $cOrange }
        else { $b.BackColor = $cBtn; $b.ForeColor = $cWhite; $b.FlatAppearance.BorderColor = $cLine }
    }
}

function Update-BoostBlocks {
    $code = Get-CpuBoostCode
    $active = if ($code -eq 0) { $blkOff } elseif ($code -eq 4 -or $code -eq 3) { $blkEff } elseif ($code -eq 2 -or $code -eq 1) { $blkMax } else { $null }
    foreach ($b in $boostBlocks) {
        if ($b -eq $active) { $b.BackColor = $cOrange; $b.ForeColor = $cWhite }
        else { $b.BackColor = [System.Drawing.Color]::FromArgb(205, 205, 210); $b.ForeColor = $cBlack }
    }
    $lblPlanV.Text = Get-ActivePowerPlanName
}
Update-BoostBlocks

# --- Eventos ---
$blkOff.Add_Click({ Set-CpuBoostMode 0 99; Update-BoostBlocks; $lblStatus.Text = "CPU Boost: Desactivado (Frio)" })
$blkEff.Add_Click({ Set-CpuBoostMode 4 100; Update-BoostBlocks; $lblStatus.Text = "CPU Boost: Eficiente Agresivo" })
$blkMax.Add_Click({ Set-CpuBoostMode 2 100; Update-BoostBlocks; $lblStatus.Text = "CPU Boost: Maximo (Agresivo)" })

$sliderFan.Add_Scroll({ $lblSliderFan.Text = "Velocidad manual fija (ambos ventiladores): $($sliderFan.Value)%" })
$btnQuiet.Add_Click({ Set-FanQuiet; Highlight-Btns $fanBtns $btnQuiet; $lblStatus.Text = "Ventiladores: Silencioso" })
$btnAuto.Add_Click({ Set-FanAuto; Highlight-Btns $fanBtns $btnAuto; $lblStatus.Text = "Ventiladores: Normal (Auto)" })
$btnTurbo.Add_Click({ Set-FanTurbo; Highlight-Btns $fanBtns $btnTurbo; $lblStatus.Text = "Ventiladores: Maximo (Turbo)" })
$btnApplyFan.Add_Click({ Set-FanFixed $sliderFan.Value; Highlight-Btns $fanBtns $null; $lblStatus.Text = "Ventiladores: Fijos al $($sliderFan.Value)%" })

$btnPlanSaver.Add_Click({ Set-PowerPlan "a1841308-3541-4fab-bc81-f71556f20b4a"; Highlight-Btns $planBtns $btnPlanSaver; Update-BoostBlocks; $lblStatus.Text = "Plan: Ahorro de energia" })
$btnPlanBal.Add_Click({ Set-PowerPlan "381b4222-f694-41f0-9685-ff5bb260df2e"; Highlight-Btns $planBtns $btnPlanBal; Update-BoostBlocks; $lblStatus.Text = "Plan: Equilibrado" })
$btnPlanHigh.Add_Click({ Set-PowerPlan "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"; Highlight-Btns $planBtns $btnPlanHigh; Update-BoostBlocks; $lblStatus.Text = "Plan: Alto rendimiento" })

$btnBat60.Add_Click({ Set-BatteryLimit 60; Highlight-Btns $batBtns $btnBat60; $lblStatus.Text = "Bateria: Limite 60%" })
$btnBat80.Add_Click({ Set-BatteryLimit 80; Highlight-Btns $batBtns $btnBat80; $lblStatus.Text = "Bateria: Limite 80%" })
$btnBat100.Add_Click({ Set-BatteryLimit 100; Highlight-Btns $batBtns $btnBat100; $lblStatus.Text = "Bateria: Carga 100%" })
$btnBatSmart.Add_Click({ Invoke-WmiSet "SetSmartCharge" 1 | Out-Null; Highlight-Btns $batBtns $btnBatSmart; $lblStatus.Text = "Bateria: Smart Charge activado" })

$sliderBright.Add_Scroll({ $lblBright.Text = "Brillo de pantalla: $($sliderBright.Value)%"; Set-Brightness $sliderBright.Value })
$btnScreenOff.Add_Click({ Invoke-WmiSet "SetBrightnessOff" 1 | Out-Null; $lblStatus.Text = "Pantalla apagada" })
$chkCam.Add_CheckedChanged({ Invoke-WmiSet "SetCamera" ([byte]($chkCam.Checked)) | Out-Null; $lblStatus.Text = "Camara actualizada" })
$chkBt.Add_CheckedChanged({ Invoke-WmiSet "SetBluetooth" ([byte]($chkBt.Checked)) | Out-Null; $lblStatus.Text = "Bluetooth actualizado" })
$chkWifi.Add_CheckedChanged({ Invoke-WmiSet "SetWiFi" ([byte]($chkWifi.Checked)) | Out-Null; $lblStatus.Text = "Wi-Fi actualizado" })
$chkTouch.Add_CheckedChanged({ Invoke-WmiSet "SetTouchPad" ([byte]($chkTouch.Checked)) | Out-Null; $lblStatus.Text = "Touchpad actualizado" })
$chkMute.Add_CheckedChanged({ Invoke-WmiSet "WMISetMuteStatus" ([byte]($chkMute.Checked)) | Out-Null; $lblStatus.Text = "Audio actualizado" })
$chkUsbSlp.Add_CheckedChanged({ Invoke-WmiSet "SetSleepUSBCharge" ([byte]($chkUsbSlp.Checked)) | Out-Null; $lblStatus.Text = "Carga USB Suspension actualizada" })
$chkUsbHib.Add_CheckedChanged({ Invoke-WmiSet "SetHibernationUSBCharge" ([byte]($chkUsbHib.Checked)) | Out-Null; $lblStatus.Text = "Carga USB Hibernacion actualizada" })
$chkCool.Add_CheckedChanged({ Invoke-WmiSet "SetSmartCool" ([byte]($chkCool.Checked)) | Out-Null; $lblStatus.Text = "Smart Cool actualizado" })

# Eventos Utilities
$btnUtlTask.Add_Click({ Start-Process "taskmgr.exe" })
$btnUtlDev.Add_Click({ Start-Process "devmgmt.msc" })
$btnUtlPower.Add_Click({ Start-Process "powercfg.cpl" })
$btnUtlMsInfo.Add_Click({ Start-Process "msinfo32.exe" })
$btnUtlClean.Add_Click({ Start-Process "cleanmgr.exe" })
$btnUtlEvent.Add_Click({ Start-Process "eventvwr.msc" })
$btnUtlWinUpd.Add_Click({ Start-Process "ms-settings:windowsupdate"; $lblStatus.Text = "Abriendo Windows Update..." })
$btnUtlGigUpd.Add_Click({ Start-Process "https://www.gigabyte.com/Laptop/AORUS-17G--RTX-30-Series/support#support-dl-driver"; $lblStatus.Text = "Abriendo soporte oficial AORUS 17G..." })
$btnUtlWinget.Add_Click({ Start-Process powershell.exe -ArgumentList '-NoExit -Command "winget upgrade"'; $lblStatus.Text = "Buscando actualizaciones con Winget..." })
$btnUtlColor.Add_Click({ Start-Process "colorcpl.exe"; $lblStatus.Text = "Abriendo Administracion de Color (Pantone)..." })
$btnUtlIccDir.Add_Click({
    $cDir = "C:\Program Files\ControlCenter\color"
    if (Test-Path $cDir) { Start-Process "explorer.exe" $cDir } else { $lblStatus.Text = "No se encontro la carpeta color" }
})

$chkWinLock.Add_CheckedChanged({
    Invoke-WmiSet "BlockWinkey" ([byte]($chkWinLock.Checked)) | Out-Null
    $lblStatus.Text = if ($chkWinLock.Checked) { "Tecla Windows: BLOQUEADA" } else { "Tecla Windows: Activa" }
})

# --- Timer de Telemetria en vivo ---
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1500
$timer.Add_Tick({
    try { if ($script:cpuCounter) { $script:valCpuLoad = [int][Math]::Round($script:cpuCounter.NextValue()) } } catch {}
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $script:valRamLoad = [int][Math]::Round((($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / $os.TotalVisibleMemorySize) * 100)
    } catch {}
    try {
        $b = Get-CimInstance Win32_Battery -ErrorAction Stop | Select-Object -First 1
        if ($b) { $script:valBatPct = [int]$b.EstimatedChargeRemaining; $lblBatV.Text = "Status: OK   |   $($script:valBatPct)%" }
    } catch {}
    if (Connect-Wmi) {
        $script:valCpuTemp = [int](Invoke-WmiGet "getCpuTemp")
        $script:valFan1    = Convert-Rpm (Invoke-WmiGet "getRpm1")
        $script:valFan2    = Convert-Rpm (Invoke-WmiGet "getRpm2")
        $lblDashFan1.Text  = "Fan 1:   $($script:valFan1) RPM"
        $lblDashFan2.Text  = "Fan 2:   $($script:valFan2) RPM"
        $lblFanLive.Text   = "CPU: $($script:valCpuTemp) °C    |    Fan 1: $($script:valFan1) RPM    |    Fan 2: $($script:valFan2) RPM"
    }
    $pnlGauges.Invalidate()
})
$timer.Start()

$form.Add_FormClosed({ $timer.Stop(); if ($script:cpuCounter) { $script:cpuCounter.Dispose() } })
[void]$form.ShowDialog()


