🚀 Windows System Repair Tool v2.0
💡 ¿Qué es esto?
Utilidad híbrida (.bat con bloque PowerShell embebido) diseñada para automatizar herramientas nativas de diagnóstico, limpieza y mantenimiento en Windows 11 sin instalar software de terceros. Incluye verificación de privilegios de administrador, animaciones en consola (UTF-8), medición de tiempos, extracción de porcentajes cuando el comando lo expone y captura de las últimas líneas de salida/error en caso de fallo (%TEMP%\win11_maint_last.log y .err).

🛠️ Funcionalidades Principales
Opción	Herramienta / Comando	Descripción Técnica Real
[1]	DISM + Repair-WindowsImage	Ejecuta DISM /CheckHealth, Repair-WindowsImage -Online -ScanHealth (leyendo ImageHealthState) y, si corresponde, DISM /RestoreHealth.
[2]	SFC	Ejecuta sfc /scannow y evalúa la salida capturada (detectando UTF-16LE) para reportar estado o derivar a CBS.log.
[3]	DISM Cleanup	Ejecuta DISM /Online /Cleanup-Image /StartComponentCleanup para depurar versiones obsoletas en WinSxS.
[4]	Disk Mgr (Perfil 1)	Ejecuta cleanmgr.exe /sagerun:1 sin captura de salida (-SinCaptura). Requiere haber configurado el perfil antes.
[5]	Configurar limpieza	Abre cleanmgr.exe /sageset:1 para seleccionar de forma interactiva qué categorías borrará la opción [4].
[6]	Salud de discos	Consulta Get-PhysicalDisk en modo solo lectura (DeviceId, FriendlyName, MediaType, HealthStatus, OperationalStatus y tamaño en GB).
[7]	TRIM SSD / NVMe	Recorre volúmenes fijos (Fixed) y ejecuta Optimize-Volume -ReTrim únicamente en discos con MediaType -eq 'SSD'; omite HDD.
[8]	Winget	Verifica winget upgrade, muestra pendientes si existen y pide confirmación (S/N) antes de ejecutar winget upgrade --all.
[9]	Hacer todo (Fases 1–4)	Pide confirmación (S/N) y corre en secuencia [1] → [2] → [3] → [4], mostrando resumen de estados y tiempo total.
[0]	Salir	Limpia los logs temporales del último ciclo y cierra el script.
🚀 Guía de Uso
Guardar/Descargar: Conserva el archivo con extensión .bat (la cabecera usa el truco <# : ... #> para que cmd.exe ejecute el bloque inicial y luego invoque PowerShell sobre %~f0).

Ejecución: Haz clic derecho sobre el .bat y selecciona Ejecutar como administrador (el script valida privilegios con net session y aborta si no los tiene).

Selección: Tras la intro, elige una opción del 0 al 9 en el menú interactivo.

Perfil de limpieza: Si es la primera vez, ejecuta [5] antes de usar [4] o [9].

🛡️ Ventajas y Alcance Real
Diagnóstico con contexto: Combina comprobación de imagen, verificación de archivos protegidos y reporte de códigos de salida (incluyendo 3010 para reinicio pendiente).

Seguridad de disco en TRIM: Filtra explícitamente por MediaType -eq 'SSD' para no lanzar ReTrim sobre unidades mecánicas.

Logs acotados: Guarda salida/error de la última ejecución en %TEMP% y los elimina al salir con [0].

⚠️ Consideraciones
Reinicio: Conviene reiniciar tras [1] o [2] si se aplican reparaciones o si el código de salida es 3010 (reinicio pendiente).

Alcance de seguridad (corrección del borrador): Aunque el núcleo de mantenimiento usa binarios del sistema (dism.exe, sfc.exe, cleanmgr.exe, winget), el archivo no es un .bat puro: utiliza powershell -NoProfile -ExecutionPolicy Bypass -Command "iex (Get-Content -LiteralPath $env:SELF -Raw)" para auto-ejecutarse como PowerShell. En entornos corporativos o con políticas EDR/AppLocker estrictas, Bypass + iex puede disparar alertas o bloquearse.

Confirmaciones sensibles a mayúsculas: En el código actual, las opciones [8] y [9] comparan la respuesta con 'S' (tras .Trim()), por lo que 's' minúscula no dispara la acción.

Limitación de captura en [4]: cleanmgr /sagerun:1 corre con -SinCaptura, por lo que si falla no mostrará las últimas líneas de log en pantalla.

Desarrollado para quienes buscan eficiencia y control sobre su sistema Windows.
