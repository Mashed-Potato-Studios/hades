; The Hades installer for Windows. Built by scripts/build-windows.ps1 with makensis.
; Installs for the person who runs it, under %LOCALAPPDATA%\Programs\Hades, so it needs no administrator.
!include "MUI2.nsh"

!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!ifndef SRC
  !error "SRC must name the folder holding the built files."
!endif
!ifndef OUTFILE
  !error "OUTFILE must name the installer to write."
!endif
!ifndef ICON
  !define ICON "${SRC}\hades.ico"
!endif

Name "Hades"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Programs\Hades"
InstallDirRegKey HKCU "Software\Hades" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
ShowUnInstDetails show
Icon "${ICON}"
UninstallIcon "${ICON}"

!define MUI_ABORTWARNING
!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_FINISHPAGE_RUN "$INSTDIR\hades.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Launch Hades"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "English"

Section "Hades" SecMain
    SectionIn RO
    SetShellVarContext current
    SetOutPath "$INSTDIR"
    File "${SRC}\hades.exe"
    File "${SRC}\hades-sandbox.exe"
    File "${SRC}\hades.ico"
    File "${SRC}\hades.png"
    File "${SRC}\LICENSE"
    File "${SRC}\licences.md"
    File "${SRC}\version"
    File "${SRC}\system"
    WriteUninstaller "$INSTDIR\uninstall.exe"

    CreateShortCut "$SMPROGRAMS\Hades.lnk" "$INSTDIR\hades.exe" "" "$INSTDIR\hades.ico" 0
    CreateShortCut "$DESKTOP\Hades.lnk" "$INSTDIR\hades.exe" "" "$INSTDIR\hades.ico" 0

    WriteRegStr HKCU "Software\Hades" "InstallDir" "$INSTDIR"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "DisplayName" "Hades"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "DisplayVersion" "${VERSION}"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "Publisher" "Mashed Potato Studios"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "DisplayIcon" "$INSTDIR\hades.ico"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "UninstallString" "$\"$INSTDIR\uninstall.exe$\""
    WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "NoModify" 1
    WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades" "NoRepair" 1
SectionEnd

Section "Uninstall"
    SetShellVarContext current
    Delete "$INSTDIR\hades.exe"
    Delete "$INSTDIR\hades-sandbox.exe"
    Delete "$INSTDIR\hades.ico"
    Delete "$INSTDIR\hades.png"
    Delete "$INSTDIR\LICENSE"
    Delete "$INSTDIR\licences.md"
    Delete "$INSTDIR\version"
    Delete "$INSTDIR\system"
    Delete "$INSTDIR\uninstall.exe"
    RMDir "$INSTDIR"

    Delete "$SMPROGRAMS\Hades.lnk"
    Delete "$DESKTOP\Hades.lnk"
    DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Hades"
    DeleteRegKey HKCU "Software\Hades"
SectionEnd
