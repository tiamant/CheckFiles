<# :
@echo off
REM Guarda la ruta completa de este archivo para que PowerShell lo lea y ejecute
set "SELF=%~f0"
title Reparacion y Mantenimiento del Sistema - Windows 11

REM Verifica privilegios de administrador antes de lanzar PowerShell
net session >nul 2>&1
if errorlevel 1 (
    color 0C
    echo.
    echo  [ERROR] Este script debe ejecutarse como ADMINISTRADOR.
    echo  Hace clic derecho sobre el archivo ^> "Ejecutar como administrador".
    echo.
    pause
    exit /b 1
)

REM Ejecuta el contenido de este mismo archivo como script PowerShell
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex (Get-Content -LiteralPath $env:SELF -Raw)"
exit /b %errorlevel%
#>

# ===================== A partir de aca es PowerShell =====================

# Habilita salida UTF-8 en consola para renderizar kaomoji y simbolos japoneses sin errores
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# Simbolos Unicode seguros (inmunes a la codificacion con la que se guarde el .bat)
$S_STAR1 = [char]0x2605  # Estrella llena
$S_STAR2 = [char]0x2606  # Estrella vacia
$S_NOTE  = [char]0x266A  # Nota musical
$S_OMEGA = [char]0x03C9  # Boca de gato/kaomoji (w)
$S_NO    = [char]0x30CE  # Brazo katakana (no)
$S_DOT   = [char]0x30FB  # Punto medio japones

# Archivos temporales para capturar salida estandar y errores de procesos en vivo
$Log    = Join-Path $env:TEMP 'win11_maint_last.log'
$LogErr = Join-Path $env:TEMP 'win11_maint_last.err'
$Ancho  = 64

# ---------------------------- Animaciones --------------------------------

# Genera el cuadro i-esimo de las animaciones estilo japones (dance, neko, magic)
function Get-Cuadro([string]$Tipo, [int]$i) {
    switch ($Tipo) {
        'dance' {
            # Kaomoji bailando con notas musicales y estrellas
            $frames = @(
                "$S_NOTE \($S_DOT$S_OMEGA$S_DOT)/ $S_STAR2   ",
                " $S_STAR1 /($S_DOT$S_OMEGA$S_DOT)\ $S_NOTE  ",
                "  $S_NOTE ~($S_DOT$S_OMEGA$S_DOT)~ $S_STAR2 ",
                "   $S_STAR1 ($S_NO^o^)$S_NO $S_NOTE"
            )
            return $frames[[Math]::Floor($i / 2) % $frames.Count].PadRight(24)
        }
        'neko' {
            # Gatito kaomoji persiguiendo una estrella por la barra
            $w = 24
            $gatito = "(=^$S_OMEGA^=)"
            $maxX = $w - $gatito.Length - 2
            $p = [Math]::Floor($i / 2) % ($maxX + 1)
            $estrella = if ($i % 2 -eq 0) { $S_STAR1 } else { $S_STAR2 }
            $linea = (' ' * $p) + $gatito + (' ' * ($maxX - $p)) + " $estrella"
            return $linea.PadRight($w)
        }
        'magic' {
            # Kaomoji lanzando chispas magicas por la barra
            $w = 24
            $base = "($S_NO^o^)$S_NO"
            $pista = $w - $base.Length
            $pos = $i % $pista
            $chars = (' ' * $pista).ToCharArray()
            $chars[$pos] = $S_STAR1
            if ($pos -gt 0) { $chars[$pos - 1] = $S_STAR2 }
            if ($pos -gt 1) { $chars[$pos - 2] = '.' }
            return ($base + (-join $chars))
        }
        default {
            # Respaldo simple con estrellas
            $frames = @("$S_STAR2 $S_STAR2 $S_STAR2", "$S_STAR1 $S_STAR2 $S_STAR2", "$S_STAR1 $S_STAR1 $S_STAR2", "$S_STAR1 $S_STAR1 $S_STAR1")
            return $frames[$i % $frames.Count].PadRight(24)
        }
    }
}

# Gatito/personaje japones caminando por la pantalla (3 lineas). Se usa en tareas largas.
function Show-Caminante([int]$i, [string]$Estado, [int]$Top) {
    $cuadros = @(
        @(" /\_/\   $S_NOTE", "( ^$S_OMEGA^ )  ", " /   \   "),
        @(" /\_/\  $S_STAR2 ", "( ^$S_OMEGA^ )  ", "  | |    "),
        @(" /\_/\   $S_NOTE", "( -$S_OMEGA- )  ", " /   \   "),
        @(" /\_/\  $S_STAR1 ", "( ^$S_OMEGA^ )  ", "  / \    ")
    )
    $f = $cuadros[[Math]::Floor($i / 2) % 4]
    $x = [Math]::Floor($i / 2) % 42
    [Console]::SetCursorPosition(0, $Top)
    foreach ($l in $f) { Write-Host ('    ' + (' ' * $x) + $l).PadRight($Ancho) -ForegroundColor Yellow }
    Write-Host ('    ' + ('_' * 52)) -ForegroundColor DarkGray
    Write-Host $Estado.PadRight($Ancho) -NoNewline -ForegroundColor Green
}

# Lee un archivo de log aunque el proceso siga escribiendo (detecta UTF-16LE de sfc)
function Read-Salida([string]$Ruta = $Log) {
    try {
        if (-not (Test-Path -LiteralPath $Ruta)) { return '' }
        $fs = New-Object IO.FileStream($Ruta, 'Open', 'Read', 'ReadWrite')
        $ms = New-Object IO.MemoryStream
        $fs.CopyTo($ms); $fs.Close()
        $b = $ms.ToArray()
        if ($b.Length -eq 0) { return '' }
        if ($b -contains 0) { return [Text.Encoding]::Unicode.GetString($b) }
        $oem = [Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
        return [Text.Encoding]::GetEncoding($oem).GetString($b)
    } catch { return '' }
}

# Ejecuta un programa mostrando animacion, tiempo y porcentaje. Devuelve el codigo de salida.
function Invoke-Animado([string]$Exe, [string]$Argumentos, [string]$Titulo, [string]$Tipo, [switch]$SinCaptura) {
    Remove-Item $Log, $LogErr -ErrorAction SilentlyContinue
    $op = @{ FilePath = $Exe; ArgumentList = $Argumentos; PassThru = $true }
    if (-not $SinCaptura) {
        $op.NoNewWindow = $true
        $op.RedirectStandardOutput = $Log
        $op.RedirectStandardError  = $LogErr
    }
    Write-Host "  $S_STAR1 $Titulo" -ForegroundColor Cyan
    try { $p = Start-Process @op -ErrorAction Stop }
    catch { Write-Host "  (>_<) No se pudo iniciar $Exe" -ForegroundColor Red; return 1 }

    # Forzar acceso a Handle garantiza que ExitCode quede disponible al terminar
    $null = $p.Handle
    $reloj = [Diagnostics.Stopwatch]::StartNew()
    $i = 0; $pct = ''

    # El caminante ocupa 5 lineas: se reservan antes para que el scroll no lo rompa
    $camina = ($Tipo -eq 'walk')
    if ($camina) {
        1..5 | ForEach-Object { Write-Host '' }
        $top = [Math]::Max(0, [Console]::CursorTop - 5)
    }

    # Bucle de animacion mientras el proceso siga en ejecucion
    while (-not $p.HasExited) {
        if (-not $SinCaptura -and ($i % 8) -eq 0) {
            $m = [regex]::Matches((Read-Salida), '(\d{1,3}(?:[.,]\d)?)\s?%')
            if ($m.Count) { $pct = $m[$m.Count - 1].Groups[1].Value + '%' }
        }
        if ($camina) {
            Show-Caminante $i ("    Ganbatte...  {0:mm\:ss}  {1}" -f $reloj.Elapsed, $pct) $top
        } else {
            $linea = "    [{0}]  {1:mm\:ss}  {2}" -f (Get-Cuadro $Tipo $i), $reloj.Elapsed, $pct
            Write-Host ("`r" + $linea.PadRight($Ancho)) -NoNewline -ForegroundColor Green
        }
        Start-Sleep -Milliseconds 110
        $i++
    }
    $p.WaitForExit()

    # 0 = exito, 3010 = exito con reinicio pendiente (comun en DISM)
    $ok = ($p.ExitCode -eq 0 -or $p.ExitCode -eq 3010)
    if ($ok) { $marca = '(^o^)b LISTO'; $col = 'Green' } else { $marca = "(>_<) ERROR (codigo $($p.ExitCode))"; $col = 'Red' }
    if ($p.ExitCode -eq 3010) { $marca = '\(^o^)/ LISTO (reiniciar)'; $col = 'Yellow' }
    $fin = "    {0} en {1:mm\:ss}" -f $marca, $reloj.Elapsed
    Write-Host ("`r" + $fin.PadRight($Ancho)) -ForegroundColor $col

    # Si hubo error y se capturo salida, muestra las ultimas 10 lineas para diagnostico
    if (-not $ok -and -not $SinCaptura) {
        $outTxt = ((Read-Salida $Log) -split '[\r\n]+' | Where-Object { $_.Trim() } | Select-Object -Last 10) -join "`n"
        $errTxt = ((Read-Salida $LogErr) -split '[\r\n]+' | Where-Object { $_.Trim() } | Select-Object -Last 10) -join "`n"
        if ($outTxt) { Write-Host "    --- Detalle ---`n$outTxt" -ForegroundColor DarkGray }
        if ($errTxt) { Write-Host "    --- Error ---`n$errTxt" -ForegroundColor DarkRed }
    }

    Write-Host ''
    return $p.ExitCode
}

# ------------------------------ Interfaz ---------------------------------

# Limpia teclas pendientes en el buffer para evitar que se coman o dupliquen opciones
function Clear-Teclado {
    try { while ([Console]::KeyAvailable) { $null = [Console]::ReadKey($true) } } catch {}
}

function Write-Titulo([string]$Texto, [string]$Color = 'Cyan') {
    Write-Host ''
    Write-Host ('  ' + ('=' * $Ancho)) -ForegroundColor DarkCyan
    Write-Host "   $S_STAR2 $Texto $S_STAR2" -ForegroundColor $Color
    Write-Host ('  ' + ('=' * $Ancho)) -ForegroundColor DarkCyan
    Write-Host ''
}

function Wait-Enter { Write-Host ''; Clear-Teclado; $null = Read-Host '  Enter para volver al menu' }

function Write-Estado([string]$Nombre, [string]$Estado) {
    switch -Wildcard ($Estado) {
        'OK*'       { $col = 'Green' }
        'REPARADO*' { $col = 'Yellow' }
        default     { $col = 'Red' }
    }
    Write-Host ('   {0,-26}' -f $Nombre) -NoNewline
    Write-Host $Estado -ForegroundColor $col
}

function Show-Intro {
    Clear-Host
    $texto = "Calentando motores... $S_NOTE"
    for ($i = 0; $i -lt 22; $i++) {
        Write-Host ("`r   [{0}]  {1}" -f (Get-Cuadro 'magic' $i), $texto) -NoNewline -ForegroundColor Green
        Start-Sleep -Milliseconds 55
    }
    Clear-Teclado
}

function Write-Opcion([string]$Num, [string]$Nombre, [string]$Detalle) {
    Write-Host "   [$Num] " -NoNewline -ForegroundColor Yellow
    Write-Host $Nombre.PadRight(26) -NoNewline -ForegroundColor White
    Write-Host $Detalle -ForegroundColor DarkGray
}

function Show-Menu {
    Clear-Host
    Write-Host ''
    Write-Host "      /\_/\     $S_STAR1 MANTENIMIENTO WINDOWS 11 $S_STAR1" -ForegroundColor Cyan
    Write-Host "     ( ^$S_OMEGA^ )    Konnichiwa! Que arreglamos hoy?" -ForegroundColor Cyan
    Write-Host "      > ^ <     (=^$S_OMEGA^=)$S_NO $S_NOTE" -ForegroundColor Cyan
    Write-Host ''
    Write-Host '   REPARAR' -ForegroundColor Magenta
    Write-Opcion 1 'Imagen de Windows' 'DISM: chequea y repara'
    Write-Opcion 2 'Archivos del sistema' 'SFC /scannow'
    Write-Host ''
    Write-Host '   LIMPIAR' -ForegroundColor Magenta
    Write-Opcion 3 'Componentes viejos' 'DISM Cleanup'
    Write-Opcion 4 'Limpieza de disco' 'cleanmgr, perfil 1'
    Write-Opcion 5 'Configurar limpieza' 'elegir que borra la [4]'
    Write-Host ''
    Write-Host '   DISCOS Y PROGRAMAS' -ForegroundColor Magenta
    Write-Opcion 6 'Salud de discos' 'solo lectura'
    Write-Opcion 7 'TRIM SSD / NVMe' 'no toca los HDD'
    Write-Opcion 8 'Actualizar programas' 'winget'
    Write-Host ''
    Write-Host ('  ' + ('-' * $Ancho)) -ForegroundColor DarkCyan
    Write-Opcion 9 'HACER TODO' 'opciones 1 + 2 + 3 + 4'
    Write-Opcion 0 'Salir' ''
    Write-Host ''
}

# ------------------------------- Tareas ----------------------------------

# [1] CheckHealth + ScanHealth (independiente del idioma) + RestoreHealth si hace falta
function Invoke-Dism {
    Write-Titulo 'DISM - Diagnostico y reparacion de imagen'
    $null = Invoke-Animado 'dism.exe' '/Online /Cleanup-Image /CheckHealth' 'CheckHealth (1/3)' 'dance'
    $cod = Invoke-Animado 'powershell.exe' '-NoProfile -Command "$ErrorActionPreference=''Stop''; (Repair-WindowsImage -Online -ScanHealth).ImageHealthState"' 'ScanHealth (2/3)' 'neko'
    $salud = Read-Salida
    if ($cod -eq 0 -and $salud -match '\bHealthy\b') { return 'OK - sin danos (^o^)b' }
    if ($salud -match 'NonRepairable') { return 'ERROR - no reparable (;_;)' }
    if ($cod -ne 0) { Write-Host '  No se pudo diagnosticar, intento reparar igual.' -ForegroundColor Yellow }
    else { Write-Host '  Se detectaron danos. Reparando...' -ForegroundColor Yellow }
    $cod = Invoke-Animado 'dism.exe' '/Online /Cleanup-Image /RestoreHealth' 'RestoreHealth (3/3)' 'walk'
    if ($cod -eq 0 -or $cod -eq 3010) { return 'REPARADO \(^o^)/' }
    return 'ERROR - reinicia y reintenta (>_<)'
}

# [2] Verificacion y reparacion de archivos protegidos de Windows
function Invoke-Sfc {
    Write-Titulo 'SFC - Integridad de archivos (no lo interrumpas)'
    $null = Invoke-Animado 'sfc.exe' '/scannow' 'sfc /scannow' 'walk'
    $t = (Read-Salida) -replace '\s+', ' '
    if ($t -match 'did not find any integrity|no encontr. ninguna') { return 'OK - sin problemas (^o^)b' }
    if ($t -match 'successfully repaired|los repar') { return 'REPARADO - reinicia la PC \(^o^)/' }
    if ($t -match 'repair pending|reparaci.n del sistema pendiente') { return 'ERROR - reinicia y reintenta (>_<)' }
    return 'ERROR - revisar CBS.log (;_;)'
}

# [3] Limpieza de versiones obsoletas en WinSxS
function Invoke-Componentes {
    Write-Titulo 'Limpieza de componentes viejos'
    $cod = Invoke-Animado 'dism.exe' '/Online /Cleanup-Image /StartComponentCleanup' 'StartComponentCleanup' 'magic'
    if ($cod -eq 0 -or $cod -eq 3010) { return 'OK (^o^)b' }
    return 'ERROR (>_<)'
}

# [4] Ejecuta cleanmgr con el perfil 1 guardado
function Invoke-LimpiezaDisco {
    Write-Titulo 'Limpieza de disco (perfil 1)'
    Write-Host '  Si nunca configuraste el perfil, usa primero la opcion [5].' -ForegroundColor DarkGray
    $cod = Invoke-Animado 'cleanmgr.exe' '/sagerun:1' 'cleanmgr /sagerun:1' 'dance' -SinCaptura
    if ($cod -eq 0) { return 'OK (^o^)b' }
    return 'ERROR (>_<)'
}

# [5] Abre el asistente grafico para definir el perfil 1 de cleanmgr
function Set-PerfilLimpieza {
    Write-Titulo 'Configurar el perfil 1'
    Write-Host '  Marca las casillas y presiona Aceptar.'
    Start-Process cleanmgr.exe -ArgumentList '/sageset:1' -Wait
    Write-Host "  (^o^)b Listo!" -ForegroundColor Green
}

# [6] Consulta estado de salud de todos los discos fisicos en modo solo lectura
function Show-Discos {
    Write-Titulo 'Salud de discos fisicos (solo lectura)'
    Get-PhysicalDisk |
        Select-Object DeviceId, FriendlyName, MediaType, HealthStatus, OperationalStatus,
            @{N='GB'; E={[math]::Round($_.Size / 1GB, 1)}} |
        Format-Table -AutoSize | Out-Host
}

# [7] Ejecuta ReTrim unicamente en volumenes montados sobre SSD / NVMe
function Invoke-Trim {
    Write-Titulo 'ReTrim en SSD / NVMe (los HDD no se tocan)'
    $hechos = 0
    foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' })) {
        $part = Get-Partition -DriveLetter $v.DriveLetter -ErrorAction SilentlyContinue
        if (-not $part) { continue }
        $pd = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq $part.DiskNumber }
        if ($pd -and $pd.MediaType -eq 'SSD') {
            $arg = "-NoProfile -Command `"`$ErrorActionPreference='Stop'; Optimize-Volume -DriveLetter $($v.DriveLetter) -ReTrim`""
            $null = Invoke-Animado 'powershell.exe' $arg "Unidad $($v.DriveLetter): ($($pd.FriendlyName))" 'magic'
            $hechos++
        }
    }
    if ($hechos -eq 0) { Write-Host "  ($S_DOT`_$S_DOT?) No se encontraron unidades SSD." -ForegroundColor Yellow }
}

# [8] Lista actualizaciones disponibles en winget y solo pregunta (S/N) si hay algo para actualizar
function Update-Programas {
    Write-Titulo 'Winget - Actualizar programas'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host '  (>_<) Winget no esta disponible.' -ForegroundColor Red
        return
    }
    Write-Host "  Buscando actualizaciones... $S_STAR2" -ForegroundColor DarkGray
    $salida = winget upgrade --accept-source-agreements 2>&1 | Out-String
    if ($salida -match 'No installed package found|No se encontr.') {
        Write-Host '  (^o^)b Todos tus programas ya estan actualizados (no hay pendientes).' -ForegroundColor Green
        return
    }
    Write-Host $salida.TrimEnd()
    Write-Host ''
    Clear-Teclado
    if ((Read-Host '  Actualizar todos los listados? (S/N)').Trim() -eq 'S') {
        winget upgrade --all --accept-source-agreements --accept-package-agreements | Out-Host
    }
}

# [9] Ejecuta en secuencia las fases 1 a 4 y muestra el resumen consolidado
function Invoke-Todo {
    Clear-Teclado
    if ((Read-Host '  Ejecutar las fases 1 a 4? (S/N)').Trim() -ne 'S') { return }
    $reloj = [Diagnostics.Stopwatch]::StartNew()
    $r1 = Invoke-Dism
    $r2 = Invoke-Sfc
    $r3 = Invoke-Componentes
    $r4 = Invoke-LimpiezaDisco
    Write-Titulo 'RESUMEN FINAL' 'White'
    Write-Estado 'Imagen (DISM)' $r1
    Write-Estado 'Archivos (SFC)' $r2
    Write-Estado 'Componentes' $r3
    Write-Estado 'Limpieza de disco' $r4
    Write-Host ''
    Write-Host ('   Tiempo total: {0:hh\:mm\:ss}' -f $reloj.Elapsed) -ForegroundColor Cyan
    Wait-Enter
}

# ------------------------------- Principal -------------------------------

Show-Intro
while ($true) {
    Show-Menu
    Clear-Teclado
    $op = (Read-Host '   Elegi una opcion').Trim()
    switch ($op) {
        '1' { $r = Invoke-Dism;          Write-Estado 'Resultado DISM' $r; Wait-Enter }
        '2' { $r = Invoke-Sfc;           Write-Estado 'Resultado SFC' $r;  Wait-Enter }
        '3' { $r = Invoke-Componentes;   Write-Estado 'Resultado' $r;      Wait-Enter }
        '4' { $r = Invoke-LimpiezaDisco; Write-Estado 'Resultado' $r;      Wait-Enter }
        '5' { Set-PerfilLimpieza; Wait-Enter }
        '6' { Show-Discos;        Wait-Enter }
        '7' { Invoke-Trim;        Wait-Enter }
        '8' { Update-Programas;   Wait-Enter }
        '9' { Invoke-Todo }
        '0' {
            # Limpia los logs temporales de la ultima ejecucion antes de cerrar
            Remove-Item $Log, $LogErr -ErrorAction SilentlyContinue
            Write-Host ''
            Write-Host "   (=^$S_OMEGA^=)$S_NO  Mata ne! Tu PC te lo agradece! $S_STAR1" -ForegroundColor Green
            Start-Sleep -Seconds 2
            exit 0
        }
        default { Write-Host "   ($S_DOT`_$S_DOT?)  Esa opcion no existe." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
}
