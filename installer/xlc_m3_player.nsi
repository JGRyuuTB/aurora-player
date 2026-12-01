; Instalador clasico de XLC M3 Player (NSIS, sin Inno Setup ni MSIX).
; Compilar:  makensis /DVERSION=1.5.9 /DSRC=<carpeta Release> /DICON=<app_icon.ico> /DOUT=<salida.exe> xlc_m3_player.nsi
; Instala por usuario (sin UAC) para que la actualizacion OTA sea silenciosa:  Setup.exe /S /RUN

Unicode true
SetCompressor /SOLID lzma
ManifestDPIAware true
RequestExecutionLevel user

!ifndef VERSION
  !define VERSION "1.5.9"
!endif
!ifndef SRC
  !error "Falta /DSRC=<carpeta con la compilacion Release>"
!endif
!ifndef ICON
  !error "Falta /DICON=<ruta a app_icon.ico>"
!endif
!ifndef OUT
  !define OUT "XLC-M3-Player-Setup.exe"
!endif

!define APPNAME "XLC M3 Player"
!define EXENAME "xlc_m3_player.exe"
!define PUBLISHER "JGRyuuTB"
!define UNINSTKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\XLCM3Player"
!define PROGID "XLC.M3Player.Media"

Name "${APPNAME}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\${APPNAME}"
InstallDirRegKey HKCU "Software\${APPNAME}" "InstallDir"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APPNAME}"
VIAddVersionKey "FileDescription" "Instalador de ${APPNAME}"
VIAddVersionKey "CompanyName" "${PUBLISHER}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "${PUBLISHER}"

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "FileFunc.nsh"
!insertmacro GetParameters
!insertmacro GetOptions
!insertmacro GetSize

!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXENAME}"
!define MUI_FINISHPAGE_RUN_TEXT "Ejecutar ${APPNAME}"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "Spanish"
!insertmacro MUI_LANGUAGE "English"

!macro AssocExt EXT
  WriteRegStr HKCU "Software\Classes\Applications\${EXENAME}\SupportedTypes" "${EXT}" ""
  WriteRegStr HKCU "Software\${APPNAME}\Capabilities\FileAssociations" "${EXT}" "${PROGID}"
  WriteRegStr HKCU "Software\Classes\${EXT}\OpenWithProgids" "${PROGID}" ""
!macroend

!macro UnAssocExt EXT
  DeleteRegValue HKCU "Software\Classes\${EXT}\OpenWithProgids" "${PROGID}"
!macroend

Function CloseRunningApp
  nsExec::Exec 'taskkill /F /IM ${EXENAME}'
  Pop $0
  Sleep 800
FunctionEnd

Function un.CloseRunningApp
  nsExec::Exec 'taskkill /F /IM ${EXENAME}'
  Pop $0
  Sleep 800
FunctionEnd

Section "Install"
  Call CloseRunningApp
  SetOutPath "$INSTDIR"
  SetOverwrite on
  File /r "${SRC}\*.*"
  File "/oname=app_icon.ico" "${ICON}"
  ; Marca de instalación nueva: la app la usa para volver a mostrar la bienvenida.
  ; Se conserva en actualizaciones OTA (el archivo ya existe) y se borra al desinstalar.
  ${IfNot} ${FileExists} "$INSTDIR\install.id"
    System::Call 'kernel32::GetSystemTimeAsFileTime(*l .r1)'
    FileOpen $2 "$INSTDIR\install.id" w
    FileWrite $2 "$1"
    FileClose $2
  ${EndIf}
  WriteUninstaller "$INSTDIR\Uninstall.exe"

  ; Accesos directos (Escritorio y Menu Inicio)
  SetShellVarContext current
  CreateDirectory "$SMPROGRAMS\${APPNAME}"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\${EXENAME}" "" "$INSTDIR\app_icon.ico"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\Desinstalar ${APPNAME}.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\${APPNAME}.lnk" "$INSTDIR\${EXENAME}" "" "$INSTDIR\app_icon.ico"

  ; Registro del desinstalador en Windows (Configuracion > Aplicaciones)
  WriteRegStr HKCU "Software\${APPNAME}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTKEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayIcon" "$INSTDIR\app_icon.ico"
  WriteRegStr HKCU "${UNINSTKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${UNINSTKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${UNINSTKEY}" "EstimatedSize" "$0"

  ; "Abrir con" y Aplicaciones predeterminadas
  WriteRegStr HKCU "Software\Classes\${PROGID}" "" "${APPNAME}"
  WriteRegStr HKCU "Software\Classes\${PROGID}\DefaultIcon" "" "$INSTDIR\app_icon.ico"
  WriteRegStr HKCU "Software\Classes\${PROGID}\shell\open\command" "" '"$INSTDIR\${EXENAME}" "%1"'
  WriteRegStr HKCU "Software\Classes\Applications\${EXENAME}" "FriendlyAppName" "${APPNAME}"
  WriteRegStr HKCU "Software\Classes\Applications\${EXENAME}\shell\open\command" "" '"$INSTDIR\${EXENAME}" "%1"'
  WriteRegStr HKCU "Software\${APPNAME}\Capabilities" "ApplicationName" "${APPNAME}"
  WriteRegStr HKCU "Software\${APPNAME}\Capabilities" "ApplicationDescription" "Reproductor de video con Material Design 3"
  WriteRegStr HKCU "Software\RegisteredApplications" "${APPNAME}" "Software\${APPNAME}\Capabilities"
  !insertmacro AssocExt ".mp4"
  !insertmacro AssocExt ".mkv"
  !insertmacro AssocExt ".avi"
  !insertmacro AssocExt ".webm"
  !insertmacro AssocExt ".mov"
  !insertmacro AssocExt ".flv"
  !insertmacro AssocExt ".wmv"
  !insertmacro AssocExt ".m4v"
  !insertmacro AssocExt ".mpg"
  !insertmacro AssocExt ".mpeg"
  !insertmacro AssocExt ".ts"
  !insertmacro AssocExt ".m2ts"
  !insertmacro AssocExt ".3gp"
  !insertmacro AssocExt ".ogv"
  !insertmacro AssocExt ".mp3"
  !insertmacro AssocExt ".flac"
  !insertmacro AssocExt ".wav"
  !insertmacro AssocExt ".ogg"
  !insertmacro AssocExt ".m4a"
  !insertmacro AssocExt ".aac"
  !insertmacro AssocExt ".opus"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd

; Modo silencioso (actualizacion OTA): "/S /RUN" vuelve a abrir la app al terminar.
Function .onInstSuccess
  ${If} ${Silent}
    ${GetParameters} $R0
    ClearErrors
    ${GetOptions} $R0 "/RUN" $R1
    ${IfNot} ${Errors}
      Exec '"$INSTDIR\${EXENAME}"'
    ${EndIf}
  ${EndIf}
FunctionEnd

Section "Uninstall"
  Call un.CloseRunningApp
  SetShellVarContext current
  Delete "$DESKTOP\${APPNAME}.lnk"
  RMDir /r "$SMPROGRAMS\${APPNAME}"
  DeleteRegKey HKCU "${UNINSTKEY}"
  DeleteRegKey HKCU "Software\Classes\${PROGID}"
  DeleteRegKey HKCU "Software\Classes\Applications\${EXENAME}"
  DeleteRegValue HKCU "Software\RegisteredApplications" "${APPNAME}"
  DeleteRegKey HKCU "Software\${APPNAME}"
  ; Elimina exclusivamente preferencias, caché y temporales de Aurora Player.
  ; Nunca elimina bibliotecas ni archivos multimedia personales.
  RMDir /r "$APPDATA\com.aurora\xlc_m3_player"
  RMDir /r "$LOCALAPPDATA\com.aurora\xlc_m3_player"
  RMDir /r "$APPDATA\XLC M3 Player"
  RMDir /r "$LOCALAPPDATA\XLC M3 Player"
  ; Carpeta real de shared_preferences: %APPDATA%\<CompanyName>\<ProductName>
  RMDir /r "$APPDATA\com.aurora\XLC M3 Player"
  RMDir /r "$LOCALAPPDATA\com.aurora\XLC M3 Player"
  RMDir "$APPDATA\com.aurora"
  RMDir "$LOCALAPPDATA\com.aurora"
  !insertmacro UnAssocExt ".mp4"
  !insertmacro UnAssocExt ".mkv"
  !insertmacro UnAssocExt ".avi"
  !insertmacro UnAssocExt ".webm"
  !insertmacro UnAssocExt ".mov"
  !insertmacro UnAssocExt ".flv"
  !insertmacro UnAssocExt ".wmv"
  !insertmacro UnAssocExt ".m4v"
  !insertmacro UnAssocExt ".mpg"
  !insertmacro UnAssocExt ".mpeg"
  !insertmacro UnAssocExt ".ts"
  !insertmacro UnAssocExt ".m2ts"
  !insertmacro UnAssocExt ".3gp"
  !insertmacro UnAssocExt ".ogv"
  !insertmacro UnAssocExt ".mp3"
  !insertmacro UnAssocExt ".flac"
  !insertmacro UnAssocExt ".wav"
  !insertmacro UnAssocExt ".ogg"
  !insertmacro UnAssocExt ".m4a"
  !insertmacro UnAssocExt ".aac"
  !insertmacro UnAssocExt ".opus"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
  RMDir /r "$INSTDIR"
SectionEnd
