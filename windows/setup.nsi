Unicode True
!include "MUI2.nsh"
!include "x64.nsh"
!include "LogicLib.nsh"
Name "Timecode Sync"
OutFile "${OUTPUT}"
InstallDir "$PROGRAMFILES64\Timecode Sync"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
Icon "${STAGE}/app.ico"
VIProductVersion "0.5.2.0"
VIAddVersionKey "ProductName" "Timecode Sync"
VIAddVersionKey "FileDescription" "Installation de Timecode Sync pour Windows x64"
VIAddVersionKey "FileVersion" "0.5.2"
VIAddVersionKey "LegalCopyright" "Timecode Sync"
!define MUI_ABORTWARNING
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "conditions.txt"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "French"

Function .onInit
  ${IfNot} ${IsNativeAMD64}
    MessageBox MB_ICONSTOP "Ce programme nécessite Windows x64 sur processeur Intel ou AMD."
    Abort
  ${EndIf}
FunctionEnd

Section "Timecode Sync" App
  SectionIn RO
  SetRegView 64
  SetShellVarContext all
  SetOutPath "$INSTDIR"
  File "${STAGE}/TimecodeSync.exe"
  File /r "${STAGE}/art"
  File /r "${STAGE}/camera"
  File /r "${STAGE}/Notices"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Timecode Sync.lnk" "$INSTDIR\TimecodeSync.exe"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\TimecodeSync" "DisplayName" "Timecode Sync"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\TimecodeSync" "DisplayVersion" "0.5.2"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\TimecodeSync" "DisplayIcon" "$INSTDIR\TimecodeSync.exe"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\TimecodeSync" "UninstallString" '"$INSTDIR\Uninstall.exe"'
SectionEnd

Section "Pilote USB de la FX30" Driver
  SetOutPath "$INSTDIR"
  File /r "${STAGE}/Driver"
  ${DisableX64FSRedirection}
  nsExec::ExecToLog '"$SYSDIR\pnputil.exe" /add-driver "$INSTDIR\Driver\srcameradriver.inf" /install'
  Pop $0
  ${EnableX64FSRedirection}
  ${If} $0 == 3010
    SetRebootFlag true
  ${ElseIf} $0 != 0
    MessageBox MB_ICONEXCLAMATION "Windows a renvoyé le code $0 pour le pilote USB Sony. Vous pouvez relancer cet installateur pour réessayer." /SD IDOK
  ${EndIf}
SectionEnd

Section "Vérifier Visual C++ x64 pour le module caméra" VC
  SetRegView 64
  ReadRegDWORD $0 HKLM "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" "Installed"
  ReadRegDWORD $1 HKLM "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" "Minor"
  ${If} $0 != 1
  ${OrIf} $1 < 44
    MessageBox MB_YESNO|MB_ICONQUESTION "Le module caméra nécessite Microsoft Visual C++ x64 14.44 ou ultérieur. Ouvrir le téléchargement officiel Microsoft ?" /SD IDNO IDNO done
    ExecShell "open" "https://aka.ms/vs/17/release/vc_redist.x64.exe"
    done:
  ${EndIf}
SectionEnd

Section "Uninstall"
  SetShellVarContext all
  SetRegView 64
  Delete "$SMPROGRAMS\Timecode Sync.lnk"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\TimecodeSync"
  Delete "$INSTDIR\TimecodeSync.exe"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir /r "$INSTDIR\camera"
  RMDir /r "$INSTDIR\art"
  RMDir /r "$INSTDIR\Driver"
  RMDir /r "$INSTDIR\Notices"
  RMDir "$INSTDIR"
SectionEnd
