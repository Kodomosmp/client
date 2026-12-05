@echo off
rem Signs Zenith Launcher.exe once you have a code-signing certificate.
rem 1) Install the Windows SDK (it contains signtool.exe).
rem 2) Plug in the certificate token / install the certificate as its seller explains.
rem 3) Put this file next to "Zenith Launcher.exe" and run it.
signtool sign /a /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 /d "Zenith Launcher" "Zenith Launcher.exe"
signtool verify /pa /v "Zenith Launcher.exe"
pause
