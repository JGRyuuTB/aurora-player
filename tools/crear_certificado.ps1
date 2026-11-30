# Ejecutar UNA sola vez. Crea el certificado con el que se firma el MSIX y
# lo guarda como secretos del repositorio (MSIX_PFX_BASE64 y MSIX_PFX_PASSWORD).
# Requiere GitHub CLI (gh) con sesión iniciada: gh auth login
param([string]$Repo = 'JGRyuuTB/aurora-player')
$ErrorActionPreference = 'Stop'
$pass = -join ((48..57 + 65..90 + 97..122) | Get-Random -Count 24 | ForEach-Object { [char]$_ })
$cert = New-SelfSignedCertificate -Type Custom -Subject 'CN=JGRyuuTB' `
  -KeyUsage DigitalSignature -FriendlyName 'XLC M3 Player' `
  -CertStoreLocation 'Cert:\CurrentUser\My' `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}') `
  -NotAfter (Get-Date).AddYears(10)
$pfx = Join-Path $env:TEMP 'xlc_m3_player.pfx'
Export-PfxCertificate -Cert $cert -FilePath $pfx -Password (ConvertTo-SecureString $pass -AsPlainText -Force) | Out-Null
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($pfx))
$b64 | gh secret set MSIX_PFX_BASE64 --repo $Repo
$pass | gh secret set MSIX_PFX_PASSWORD --repo $Repo
Remove-Item $pfx -Force
Remove-Item ("Cert:\CurrentUser\My\" + $cert.Thumbprint) -Force
Write-Host 'Listo: secretos MSIX_PFX_BASE64 y MSIX_PFX_PASSWORD creados en' $Repo -ForegroundColor Green
