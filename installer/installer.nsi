; Made by package.sh: makensis -DFILES=folder with the DLL and texts -DOUT=setup.exe installer.nsi
Unicode true
Target amd64-unicode
!include MUI2.nsh
!include LogicLib.nsh
!include FileFunc.nsh
!define NAME "Chromecast subtitles plugin for VLC"
!define DLL "plugins\stream_out\libcast_subtitles_plugin.dll"
!define HOME "$PROGRAMFILES64\VLC Chromecast subtitles plugin"
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\VLC-ChromecastSubtitlesPlugin"
Name "${NAME}"
OutFile "${OUT}"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
ManifestDPIAware true
ManifestSupportedOS all
SpaceTexts none ; that line is used for the VLC that is in the folder
VIProductVersion 1.1.0.0
VIAddVersionKey ProductName "${NAME}"
VIAddVersionKey CompanyName "Unofficial, not from VideoLAN"
VIAddVersionKey FileDescription "Installer: ${NAME}"
VIAddVersionKey FileVersion 1.1
VIAddVersionKey LegalCopyright "VideoLAN and VLC authors, GNU LGPL v2.1 or later"
!define MUI_WELCOMEPAGE_TITLE "${NAME}"
!define MUI_WELCOMEPAGE_TEXT "This adds one file to your VLC, so that the subtitles you select are drawn on videos sent to a Chromecast.$\r$\n$\r$\nVLC's own files are not changed. You can remove the plugin in Windows Settings, under Apps.$\r$\n$\r$\nIt is unofficial and not made by VideoLAN.$\r$\n$\r$\nClose VLC, then click Next."
!insertmacro MUI_PAGE_WELCOME

; page where the VLC folder is chosen
Var Found  ; what the search for VLC found, shown above the folder
!define MUI_PAGE_HEADER_TEXT "Choose your VLC folder"
!define MUI_PAGE_HEADER_SUBTEXT "The plugin is added to the VLC in this folder."
!define MUI_DIRECTORYPAGE_TEXT_TOP "$Found"
!define MUI_DIRECTORYPAGE_TEXT_DESTINATION "VLC folder"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ShowPage
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE CheckPage
!define MUI_FINISHPAGE_TEXT "The plugin was added. Open VLC, play a video, choose the subtitle, then pick your Chromecast under Playback > Renderer."
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
Var PluginIn ; the VLC folder that the plugin was added to
!define MUI_UNCONFIRMPAGE_VARIABLE $PluginIn
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE English
; text of the window that Browse opens
LangString ^DirBrowseText ${LANG_ENGLISH} "Choose the folder where VLC is:"

; Looks at the VLC in $INSTDIR. $0: what is wrong, or empty. $6: its version, or empty.
Function LookAtVlc
  StrCpy $0 ""
  StrCpy $6 ""
  ${If} $INSTDIR == ""
    StrCpy $0 "Choose the folder where VLC is."
    Return
  ${EndIf}
  ${IfNot} ${FileExists} "$INSTDIR\libvlccore.dll"
    StrCpy $0 "VLC is not in this folder. Choose the one that has vlc.exe and libvlccore.dll in it."
    Return
  ${EndIf}
  ; 64-bit? (machine field of the PE header)
  FileOpen $1 "$INSTDIR\libvlccore.dll" r
  FileSeek $1 60
  FileReadByte $1 $2
  FileReadByte $1 $3
  IntOp $3 $3 << 8
  IntOp $2 $2 + $3
  IntOp $2 $2 + 4
  FileSeek $1 $2
  FileReadByte $1 $2
  FileReadByte $1 $3
  FileClose $1
  ${If} "$2,$3" != "100,134"
    StrCpy $0 "This is not the 64-bit VLC for Intel and AMD computers. The plugin only works with that one."
    Return
  ${EndIf}
  GetDLLVersion "$INSTDIR\libvlccore.dll" $1 $2
  IntOp $3 $1 >> 16
  IntOp $4 $1 & 0xFFFF
  IntOp $5 $2 >> 16
  IntOp $5 $5 & 0xFFFF
  StrCpy $6 "$3.$4.$5"
  ${If} $3 != 3
  ${OrIf} $4 != 0
    StrCpy $0 "This is VLC $6. The plugin only works with VLC 3.0."
  ${ElseIf} $5 < 8
    StrCpy $0 "This is VLC $6. The plugin needs VLC 3.0.8 or newer. Please update VLC first."
  ${EndIf}
FunctionEnd

; The same, and VLC must not be running
Function CheckVlc
  Call LookAtVlc
  ${If} $0 == ""
  ${AndIf} ${FileExists} "$INSTDIR\vlc.exe"
    ; a running program can't be opened for writing
    ClearErrors
    FileOpen $1 "$INSTDIR\vlc.exe" a
    ${If} ${Errors}
      StrCpy $0 "VLC is open. Please close it and try again."
      Return
    ${EndIf}
    FileClose $1
  ${EndIf}
FunctionEnd

; Where the search for VLC looks, best first: folder number $R0 in $INSTDIR.
; $R0 is set to "end" after the last one.
Function Place
  StrCpy $INSTDIR ""
  SetRegView 64
  ${Select} $R0
    ${Case} 1 ; where this plugin was added before
      ReadRegStr $INSTDIR HKLM "${KEY}" "VlcDir"
    ${Case} 2 ; written by VLC's installer
      ReadRegStr $INSTDIR HKLM "Software\VideoLAN\VLC" "InstallDir"
    ${Case} 3
      ReadRegStr $R2 HKLM "Software\Microsoft\Windows\CurrentVersion\App Paths\vlc.exe" ""
      Call FolderOfProgram
    ${Case} 4
      ReadRegStr $R2 HKCU "Software\Microsoft\Windows\CurrentVersion\App Paths\vlc.exe" ""
      Call FolderOfProgram
    ${Case} 5
      ReadRegStr $INSTDIR HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\VLC media player" "InstallLocation"
    ${Case} 6 ; VLC that opens files, a portable one too
      ReadRegStr $R2 HKCR "Applications\vlc.exe\shell\Open\command" ""
      Call FolderOfProgram
    ${Case} 7
      SearchPath $R2 "vlc.exe"
      Call FolderOfProgram
    ${Case} 8
      StrCpy $INSTDIR "$PROGRAMFILES64\VideoLAN\VLC"
    ${Case} 9 ; 32-bit VLC: can't be used, but it explains what is wrong
      SetRegView 32
      ReadRegStr $INSTDIR HKLM "Software\VideoLAN\VLC" "InstallDir"
      SetRegView 64
    ${Case} 10
      StrCpy $INSTDIR "$PROGRAMFILES32\VideoLAN\VLC"
    ${Default}
      StrCpy $R0 "end"
  ${EndSelect}
FunctionEnd

; $INSTDIR: folder of the program in $R2, which is a path or a command line.
; (Not worked out in $INSTDIR itself: NSIS drops quotes from that one.)
Function FolderOfProgram
  StrCpy $1 $R2 1
  ${If} $1 == '"'
    StrCpy $R2 $R2 "" 1
    StrCpy $2 0
    ${Do}
      StrCpy $1 $R2 1 $2
      ${If} $1 == '"'
      ${OrIf} $1 == ""
        ${ExitDo}
      ${EndIf}
      IntOp $2 $2 + 1
    ${Loop}
    StrCpy $R2 $R2 $2
  ${EndIf}
  ${GetParent} "$R2" $INSTDIR
FunctionEnd

; Sets $INSTDIR to the first VLC that the plugin works with, and $Found
Function FindVlc
  StrCpy $R1 "" ; a VLC that the plugin doesn't work with
  StrCpy $R0 1
  ${Do}
    Call Place
    ${If} $R0 == "end"
      ${ExitDo}
    ${EndIf}
    ${If} $INSTDIR != ""
    ${AndIf} ${FileExists} "$INSTDIR\libvlccore.dll"
      Call LookAtVlc
      ${If} $0 == ""
        StrCpy $Found "VLC was found on this computer, and its folder is filled in below.$\r$\n$\r$\nTo add the plugin to another VLC, click Browse and choose its folder."
        Return
      ${EndIf}
      ${If} $R1 == ""
        StrCpy $R1 $INSTDIR
      ${EndIf}
    ${EndIf}
    IntOp $R0 $R0 + 1
  ${Loop}
  StrCpy $INSTDIR $R1
  ${If} $R1 == ""
    StrCpy $Found "VLC was not found on this computer.$\r$\n$\r$\nIf you have it, for example a portable copy, click Browse and choose its folder. Otherwise install the 64-bit VLC 3.0 first."
  ${Else}
    StrCpy $Found "A VLC was found on this computer, but the plugin does not work with it. The reason is below its folder.$\r$\n$\r$\nIf you have another VLC, click Browse and choose its folder."
  ${EndIf}
FunctionEnd

Function .onInit
  SetShellVarContext all
  SetRegView 64
  ${If} $INSTDIR == "" ; not given with /D=
    Call FindVlc
  ${Else}
    StrCpy $Found "To add the plugin to another VLC, click Browse and choose its folder."
  ${EndIf}
FunctionEnd

; The line under the folder says what is in it, and follows what is typed or chosen
Var Status
Function ShowPage
  ; the unused label of the disk space that is needed, made wider and higher
  StrCpy $Status $mui.DirectoryPage.SpaceRequired
  ShowWindow $Status 5
  System::Call '*(i,i,i,i)p.r1'
  System::Call 'user32::GetWindowRect(p $mui.DirectoryPage.DirectoryBox, p r1)'
  System::Call '*$1(i,i,i.r2,i)'
  System::Call 'user32::GetWindowRect(p $Status, p r1)'
  System::Call '*$1(i.r3,i.r4,i,i.r5)'
  System::Free $1
  IntOp $2 $2 - $3
  IntOp $5 $5 - $4
  IntOp $5 $5 * 3
  System::Call 'user32::SetWindowPos(p $Status, p 0, i 0, i 0, i r2, i r5, i 0x16)'
  Call .onVerifyInstDir
FunctionEnd

Function .onVerifyInstDir
  ${If} $Status == ""
    Return
  ${EndIf}
  Call LookAtVlc
  ${If} $0 == ""
    StrCpy $0 "VLC $6 (64-bit) is in this folder. The plugin works with it."
  ${EndIf}
  SendMessage $Status ${WM_SETTEXT} 0 "STR:$0"
FunctionEnd

Function CheckPage
  Call CheckVlc
  ${If} $0 != ""
    MessageBox MB_ICONEXCLAMATION|MB_OK "$0"
    Abort
  ${EndIf}
  ReadRegStr $1 HKLM "${KEY}" "VlcDir"
  ${If} $1 != ""
  ${AndIf} $1 != $INSTDIR
  ${AndIf} ${FileExists} "$1\${DLL}"
    MessageBox MB_ICONQUESTION|MB_OKCANCEL "The plugin is now in another VLC folder:$\r$\n$1$\r$\n$\r$\nIt will be moved to:$\r$\n$INSTDIR" IDOK +2
    Abort
  ${EndIf}
FunctionEnd

Section
  Call CheckVlc
  ${If} $0 != ""
    MessageBox MB_ICONSTOP|MB_OK "$0" /SD IDOK
    SetErrorLevel 2
    Abort "$0"
  ${EndIf}
  ClearErrors
  SetOutPath "$INSTDIR\plugins\stream_out"
  File "${FILES}\libcast_subtitles_plugin.dll"
  ${If} ${Errors}
    SetErrorLevel 2
    Abort "The plugin could not be copied to the VLC folder."
  ${EndIf}
  ; added to another VLC folder before: it moves
  ReadRegStr $1 HKLM "${KEY}" "VlcDir"
  ${If} $1 != ""
  ${AndIf} $1 != $INSTDIR
    Delete "$1\${DLL}"
    ${If} ${FileExists} "$1\${DLL}"
      MessageBox MB_ICONEXCLAMATION|MB_OK "The plugin was added, but its old copy is in use and was not removed. Close that VLC, then delete this file:$\r$\n$1\${DLL}" /SD IDOK
    ${EndIf}
  ${EndIf}
  SetOutPath "${HOME}"
  File "${FILES}\README.txt"
  File "${FILES}\COPYING.txt"
  File "${FILES}\COPYING.LIB.txt"
  File "${FILES}\THIRD-PARTY.txt"
  WriteUninstaller "${HOME}\uninstall.exe"
  WriteRegStr HKLM "${KEY}" DisplayName "${NAME}"
  WriteRegStr HKLM "${KEY}" DisplayVersion "1.1"
  WriteRegStr HKLM "${KEY}" Publisher "Unofficial, not from VideoLAN"
  WriteRegStr HKLM "${KEY}" InstallLocation "${HOME}"
  WriteRegStr HKLM "${KEY}" VlcDir "$INSTDIR"
  WriteRegStr HKLM "${KEY}" UninstallString '"${HOME}\uninstall.exe"'
  WriteRegStr HKLM "${KEY}" QuietUninstallString '"${HOME}\uninstall.exe" /S'
  WriteRegDWORD HKLM "${KEY}" EstimatedSize 1600
  WriteRegDWORD HKLM "${KEY}" NoModify 1
  WriteRegDWORD HKLM "${KEY}" NoRepair 1
SectionEnd

Function un.onInit
  SetShellVarContext all
  SetRegView 64
  ReadRegStr $PluginIn HKLM "${KEY}" "VlcDir"
FunctionEnd

Section Uninstall
  ${If} $PluginIn != ""
  retry:
    ClearErrors
    Delete "$PluginIn\${DLL}"
    ${If} ${Errors}
    ${OrIf} ${FileExists} "$PluginIn\${DLL}"
      MessageBox MB_ICONEXCLAMATION|MB_RETRYCANCEL "The plugin is in use. Please close VLC and try again." /SD IDCANCEL IDRETRY retry
      SetErrorLevel 2
      Abort "The plugin was not removed, because VLC is open."
    ${EndIf}
  ${EndIf}
  SetOutPath "$TEMP" ; so that Windows lets the folder go
  Delete "${HOME}\README.txt"
  Delete "${HOME}\COPYING.txt"
  Delete "${HOME}\COPYING.LIB.txt"
  Delete "${HOME}\THIRD-PARTY.txt"
  Delete "${HOME}\uninstall.exe"
  RMDir "${HOME}"
  DeleteRegKey HKLM "${KEY}"
SectionEnd
