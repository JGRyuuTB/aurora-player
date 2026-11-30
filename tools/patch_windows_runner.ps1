# Parchea el runner nativo de Windows (generado por `flutter create`):
#  - nombre de la ventana / recursos
#  - sin pantallazo blanco: fondo nativo #121212 y la ventana no se muestra hasta
#    que Flutter dibuja el primer frame (la muestra Dart con windowManager.show()).
# Es idempotente: se puede ejecutar varias veces.
$ErrorActionPreference = 'Stop'
$runner = 'windows\runner'

function Patch($file, $scriptBlock) {
  $path = Join-Path $runner $file
  if (-not (Test-Path $path)) { Write-Host "::warning::No existe $path"; return }
  $text = Get-Content $path -Raw
  $new = & $scriptBlock $text
  if ($new -ne $text) { Set-Content -Path $path -Value $new -NoNewline -Encoding utf8 }
}

# main.cpp: titulo de la ventana y ventana oculta (SW_HIDE) hasta el primer frame
Patch 'main.cpp' {
  param($t)
  $t = $t -replace 'L"xlc_m3_player"', 'L"XLC M3 Player"'
  if ($t -notmatch 'SW_HIDE') {
    $t = $t -replace '(window\.SetQuitOnClose\(true\);)', ('$1' + [Environment]::NewLine + '  ::ShowWindow(window.GetHandle(), SW_HIDE);')
  }
  $t
}

# win32_window.cpp: brocha de fondo oscura (#121212) en lugar del blanco del sistema
# y la ventana se crea oculta (sin WS_VISIBLE).
Patch 'win32_window.cpp' {
  param($t)
  $t = $t -replace 'window_class\.hbrBackground\s*=\s*[^;]+;', 'window_class.hbrBackground = CreateSolidBrush(RGB(18, 18, 18));'
  $t -replace 'WS_OVERLAPPEDWINDOW\s*\|\s*WS_VISIBLE', 'WS_OVERLAPPEDWINDOW'
}

# flutter_window.cpp: no mostrar la ventana en el primer frame del motor;
# Dart la muestra (windowManager.show) cuando el primer frame ya esta pintado.
Patch 'flutter_window.cpp' {
  param($t)
  $t -replace 'this->Show\(\);', '/* La ventana se muestra desde Dart tras el primer frame (sin pantallazo blanco). */'
}

# Recursos: icono y metadatos
$rc = Join-Path $runner 'Runner.rc'
if (Test-Path $rc) {
  $t = Get-Content $rc -Raw
  $n = $t -replace '"FileDescription", "[^"]*"', '"FileDescription", "XLC M3 Player"' `
          -replace '"ProductName", "[^"]*"', '"ProductName", "XLC M3 Player"'
  if ($n -ne $t) { Set-Content -Path $rc -Value $n -NoNewline -Encoding utf8 }
}
Copy-Item assets\icon\app_icon.ico (Join-Path $runner 'resources\app_icon.ico') -Force
Write-Host 'Runner de Windows parcheado.'
