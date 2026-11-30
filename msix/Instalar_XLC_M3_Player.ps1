# Instala el certificado de XLC M3 Player (Personas de confianza) y el paquete MSIX.
# Ejecuta Instalar_XLC_M3_Player.bat (pide permisos de administrador).
$ErrorActionPreference = 'Stop'
$dir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$cer  = Join-Path $dir 'XLC-M3-Player.cer'
$msix = Join-Path $dir 'XLC-M3-Player.msix'
try {
  Import-Certificate -FilePath $cer -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
  Add-AppxPackage -Path $msix
  Write-Host 'XLC M3 Player instalado correctamente.' -ForegroundColor Green
} catch {
  Write-Host ('Error: ' + $_.Exception.Message) -ForegroundColor Red
}
Read-Host 'Pulsa Enter para cerrar'
