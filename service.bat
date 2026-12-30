@echo off
set "LOCAL_VERSION=11.5"
chcp 65001 >nul

:: External commands for use in bat files
if "%~1"=="enable_tcp_timestamps" (
    netsh interface tcp set global timestamps=enabled >nul 2>&1
    exit /b
)

if "%~1"=="load_game_filter" (
    call :game_switch_status
    exit /b
)

if "%~1"=="status_zapret" (
    call :test_service zapret soft
    call :tcp_enable
    exit /b
)

if "%~1"=="check_updates" (
    if exist "%~dp0utils\check_updates.enabled" (
        if not "%~2"=="soft" (
            start /b service check_updates soft
        ) else (
            call :service_check_updates soft
        )
    )
    exit /b
)

:: Non-interactive preset install (used by quick setup / scripts)
if /i "%~1"=="install_preset" (
    if "%~2"=="" (
        echo Usage: service.bat install_preset "pre-configs\Preset.bat"
        exit /b 1
    )
    net session >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] install_preset requires admin rights.
        exit /b 1
    )
    set "INSTALL_PRESET=%~2"
    goto admin_ok
)

:: Check if admin
if "%1"=="admin" (
    call :check_command chcp
    call :check_command find
    call :check_command findstr
    call :check_command netsh
    echo Started with admin rights
) else (
    call :check_extracted
    call :check_command powershell
    echo Requesting admin rights...
    powershell -Command "Start-Process 'cmd.exe' -ArgumentList '/c \"\"%~f0\" admin\"' -Verb RunAs" 2>nul || (
        echo PowerShell not available, trying VBS elevation...
        cscript //nologo "%~dp0bin\tools\elevator.vbs" "%~f0" admin
    )
    exit
)

:admin_ok
:: MENU
setlocal EnableDelayedExpansion
if defined INSTALL_PRESET (
    set "selectedFile=!INSTALL_PRESET!"
    if not exist "!selectedFile!" (
        echo [ERROR] Preset not found: !selectedFile!
        exit /b 1
    )
    cd /d "%~dp0"
    set "BIN_PATH=%~dp0bin\"
    set "LISTS_PATH=%~dp0lists\"
    chcp 65001 >nul
    goto service_install_direct
)
:menu
cls
call :game_switch_status
call :check_updates_switch_status
call :ipset_switch_status

set "menu_choice=null"
echo =========  DiscordFix v%LOCAL_VERSION%  =========
echo:
echo 1. Install as Service
echo 2. Remove Services
echo 3. Check Status
echo 4. Run Diagnostics
echo 5. Check Updates
echo 6. Switch Check Updates (%CheckUpdatesStatus%)
echo 7. Switch Game Filter (%GameFilterStatus%)
echo 8. Switch ipset mode (%IPsetStatus%)
echo 9. Update IP Lists
echo 10. Cleanup WinDivert driver
echo 11. Run Tests
echo 12. Clear Discord Cache
echo 13. Auto-select strategy (beta)
echo 14. Quick setup (best for YouTube / Discord+voice / both)
echo 0. Exit
echo:
set /p menu_choice=Enter choice (0-14): 

if "%menu_choice%"=="1" goto service_install
if "%menu_choice%"=="2" goto service_remove
if "%menu_choice%"=="3" goto service_status
if "%menu_choice%"=="4" goto service_diagnostics
if "%menu_choice%"=="5" goto service_check_updates
if "%menu_choice%"=="6" goto check_updates_switch
if "%menu_choice%"=="7" goto game_switch
if "%menu_choice%"=="8" goto ipset_switch
if "%menu_choice%"=="9" goto update_ipset
if "%menu_choice%"=="10" goto windivert_cleanup
if "%menu_choice%"=="11" goto run_tests
if "%menu_choice%"=="12" goto clear_discord_cache
if "%menu_choice%"=="13" goto auto_select
if "%menu_choice%"=="14" goto quick_setup
if "%menu_choice%"=="0" exit /b
goto menu


:: TCP ENABLE
:tcp_enable
netsh interface tcp show global | findstr /i "timestamps" | findstr /i "enabled" > nul || netsh interface tcp set global timestamps=enabled > nul 2>&1
exit /b


:: STATUS
:service_status
cls
chcp 437 > nul

sc query "zapret" >nul 2>&1
if !errorlevel!==0 (
    for /f "tokens=2*" %%A in ('reg query "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discordfix 2^>nul') do echo Service strategy installed from "%%B"
)

call :test_service zapret
call :test_service WinDivert

set "BIN_PATH=%~dp0bin\"
if not exist "%BIN_PATH%\*.sys" (
    call :PrintRed "WinDivert64.sys file NOT found."
)
echo:

tasklist /FI "IMAGENAME eq winws.exe" | find /I "winws.exe" > nul
if !errorlevel!==0 (
    call :PrintGreen "Bypass (winws.exe) is RUNNING."
) else (
    tasklist /FI "IMAGENAME eq winws2.exe" | find /I "winws2.exe" > nul
    if !errorlevel!==0 (
        call :PrintGreen "Bypass (winws2.exe + Lua) is RUNNING."
    ) else (
        call :PrintRed "Bypass (winws.exe / winws2.exe) is NOT running."
    )
)

pause
goto menu

:test_service
set "ServiceName=%~1"
set "ServiceStatus="

for /f "tokens=3 delims=: " %%A in ('sc query "%ServiceName%" ^| findstr /i "STATE"') do set "ServiceStatus=%%A"
set "ServiceStatus=%ServiceStatus: =%"

if "%ServiceStatus%"=="RUNNING" (
    if "%~2"=="soft" (
        echo "%ServiceName%" is ALREADY RUNNING as service. Use "service.bat" and choose "Remove Services" first if you want to run standalone bat.
        pause
        exit /b
    ) else (
        echo "%ServiceName%" service is RUNNING.
    )
) else if "%ServiceStatus%"=="STOP_PENDING" (
    call :PrintYellow "!ServiceName! is STOP_PENDING. Run Diagnostics to try to fix conflicts"
) else if not "%~2"=="soft" (
    echo "%ServiceName%" service is NOT running.
)

exit /b


:: REMOVE
:service_remove
cls
chcp 65001 > nul

set SRVCNAME=zapret
sc query "!SRVCNAME!" >nul 2>&1
if !errorlevel!==0 (
    net stop %SRVCNAME%
    sc delete %SRVCNAME%
) else (
    echo Service "%SRVCNAME%" is not installed.
)

tasklist /FI "IMAGENAME eq winws.exe" | find /I "winws.exe" > nul
if !errorlevel!==0 (
    taskkill /IM winws.exe /F > nul
)
tasklist /FI "IMAGENAME eq winws2.exe" | find /I "winws2.exe" > nul
if !errorlevel!==0 (
    taskkill /IM winws2.exe /F > nul
)

sc query "WinDivert" >nul 2>&1
if !errorlevel!==0 (
    net stop "WinDivert"
    sc query "WinDivert" >nul 2>&1
    if !errorlevel!==0 (
        sc delete "WinDivert"
    )
)
net stop "WinDivert14" >nul 2>&1
sc delete "WinDivert14" >nul 2>&1

pause
goto menu


:: INSTALL
:service_install
cls
chcp 65001 > nul

cd /d "%~dp0"
set "BIN_PATH=%~dp0bin\"
set "LISTS_PATH=%~dp0lists\"

:: Search for .bat files in pre-configs
echo Pick one of the configurations:
set "count=0"
for %%f in (pre-configs\*.bat) do (
    set "filename=%%~nxf"
    if /i not "!filename:~0,7!"=="service" (
        set /a count+=1
        echo !count!. %%~nf
        set "file!count!=%%f"
    )
)

:: Choose file
set "choice="
set /p "choice=Input configuration number: "
if "!choice!"=="" goto :eof

set "selectedFile=!file%choice%!"
if not defined selectedFile (
    echo Invalid choice, exiting...
    pause
    goto menu
)

:service_install_direct
:: Detect engine: winws2 (Lua presets) or classic winws
set "ENGINE=winws.exe"
findstr /i /c:"winws2.exe" "!selectedFile!" >nul 2>&1 && set "ENGINE=winws2.exe"
if "!ENGINE!"=="winws2.exe" goto parse_winws2

:: Parse args (classic winws)
call :game_switch_status
set "args="
set "capture=0"
set "mergeargs=0"
set QUOTE="

for /f "tokens=*" %%a in ('type "!selectedFile!"') do (
    set "line=%%a"
    call set "line=%%line:^!=EXCL_MARK%%"
    set "line=!line:%%GameFilter%%=%GameFilter%!"

    echo !line! | findstr /i "winws.exe" >nul
    if not errorlevel 1 (
        set "capture=1"
    )

    if !capture!==1 (
        if not defined args (
            set "line=!line:*winws.exe"=!"
        )

        set "temp_args="
        for %%i in (!line!) do (
            set "arg=%%i"

            if not "!arg!"=="^" (
                if "!arg:~0,2!" EQU "--" if not !mergeargs!==0 (
                    set "mergeargs=0"
                )

                if "!arg:~0,1!" EQU "!QUOTE!" (
                    set "arg=!arg:~1,-1!"

                    echo !arg! | findstr ":" >nul
                    if !errorlevel!==0 (
                        set "arg=\!QUOTE!!arg!\!QUOTE!"
                    ) else if "!arg:~0,1!"=="@" (
                        set "arg=\!QUOTE!@%~dp0!arg:~1!\!QUOTE!"
                    ) else if "!arg:~0,5!"=="%%BIN%%" (
                        set "arg=\!QUOTE!!BIN_PATH!!arg:~5!\!QUOTE!"
                    ) else if "!arg:~0,7!"=="%%LISTS%%" (
                        set "arg=\!QUOTE!!LISTS_PATH!!arg:~7!\!QUOTE!"
                    ) else (
                        set "arg=\!QUOTE!%~dp0!arg!\!QUOTE!"
                    )
                ) else if "!arg:~0,12!" EQU "%%GModeRange%%" (
                    set "arg=%GModeRange%"
                )

                if !mergeargs!==1 (
                    set "temp_args=!temp_args!,!arg!"
                ) else if !mergeargs!==3 (
                    set "temp_args=!temp_args!=!arg!"
                    set "mergeargs=1"
                ) else (
                    set "temp_args=!temp_args! !arg!"
                )

                if "!arg:~0,2!" EQU "--" (
                    set "mergeargs=2"
                ) else if !mergeargs! GEQ 1 (
                    if !mergeargs!==2 set "mergeargs=1"
                )
            )
        )

        if not "!temp_args!"=="" (
            set "args=!args! !temp_args!"
        )
    )
)

call :tcp_enable
set ARGS=%args%
call set "ARGS=%%ARGS:EXCL_MARK=^!%%"
goto do_create_service

:parse_winws2
:: Parse args (winws2 + Lua): capture the start line and following ^-continued lines
call :game_switch_status
set "args=--chdir"
set "capture=0"
set QUOTE="

for /f "usebackq tokens=*" %%a in ("!selectedFile!") do (
    set "line=%%a"
    if !capture!==0 if /i "!line:~0,6!"=="start " (
        set "tail=!line:*winws2.exe"=!"
        if not "!tail!"=="!line!" (
            set "line=!tail!"
            set "capture=1"
        )
    )

    if !capture!==1 (
        if "!line:~-1!"=="^" (
            set "line=!line:~0,-1!"
        ) else (
            set "capture=2"
        )
        if "!line:~0,1!"==" " set "line=!line:~1!"
        if "!line:~-1!"==" " set "line=!line:~0,-1!"

        set "line=!line:%%BIN%%=.\!"
        set "line=!line:%%LISTS%%=..\lists\!"
        set "line=!line:%%LUA%%=..\lua\!"
        set "line=!line:%%GameFilter%%=%GameFilter%!"
        set "args=!args! !line!"
    )
)

if not !capture!==2 (
    echo Could not read the winws2 command from "!selectedFile!".
    if defined INSTALL_PRESET exit /b 1
    pause
    goto menu
)
set "ARGS=!args:%QUOTE%=\%QUOTE%!"
call :tcp_enable

:do_create_service
echo Final args: !ARGS!
set SRVCNAME=zapret

net stop %SRVCNAME% >nul 2>&1
sc delete %SRVCNAME% >nul 2>&1
sc create %SRVCNAME% binPath= "\"%BIN_PATH%!ENGINE!\" !ARGS!" DisplayName= "zapret" start= auto
sc description %SRVCNAME% "Zapret DPI bypass (DiscordFix)"
sc start %SRVCNAME%
for %%F in ("!selectedFile!") do (
    set "filename=%%~nF"
)
reg add "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discordfix /t REG_SZ /d "!filename!" /f

if not defined INSTALL_PRESET (
    pause
    goto menu
)
sc query %SRVCNAME% | findstr /i "RUNNING" >nul
if errorlevel 1 (
    echo [ERROR] Service failed to start. See messages above.
    exit /b 1
)
echo [OK] Service installed: preset will start with Windows.
exit /b 0


:: DIAGNOSTICS
:service_diagnostics
cls
chcp 65001 > nul

echo Running diagnostics...
echo:

:: Check WinDivert driver
sc query "WinDivert" >nul 2>&1
if !errorlevel!==0 (
    call :PrintYellow "WinDivert service exists, attempting cleanup..."
    net stop "WinDivert" >nul 2>&1
    sc delete "WinDivert" >nul 2>&1
    if !errorlevel!==0 (
        call :PrintGreen "WinDivert successfully removed"
    ) else (
        call :PrintRed "Failed to remove WinDivert"
    )
)

:: Check for conflicting services
set "conflicting_services=GoodbyeDPI discordfix_zapret winws1 winws2"
set "found_conflicts="

for %%s in (!conflicting_services!) do (
    sc query "%%s" >nul 2>&1
    if !errorlevel!==0 (
        if "!found_conflicts!"=="" (
            set "found_conflicts=%%s"
        ) else (
            set "found_conflicts=!found_conflicts! %%s"
        )
    )
)

if not "!found_conflicts!"=="" (
    call :PrintRed "Conflicting services found: !found_conflicts!"
    
    set "CHOICE="
    set /p "CHOICE=Remove conflicting services? (Y/N, default: N) "
    if "!CHOICE!"=="" set "CHOICE=N"
    if /i "!CHOICE!"=="Y" (
        for %%s in (!found_conflicts!) do (
            call :PrintYellow "Removing service: %%s"
            net stop "%%s" >nul 2>&1
            sc delete "%%s" >nul 2>&1
        )
        net stop "WinDivert" >nul 2>&1
        sc delete "WinDivert" >nul 2>&1
    )
) else (
    call :PrintGreen "No conflicting services found"
)

echo:
pause
goto menu


:: GAME FILTER
:game_switch_status
chcp 437 > nul

set "gameFlagFile=%~dp0utils\game_filter.enabled"

if exist "%gameFlagFile%" (
    set "GameFilterStatus=enabled"
    set "GameFilter=1024-65535"
) else (
    set "GameFilterStatus=disabled"
    set "GameFilter=12"
)
exit /b


:game_switch
chcp 437 > nul
cls

set "gameFlagFile=%~dp0utils\game_filter.enabled"

if not exist "%gameFlagFile%" (
    echo Enabling game filter...
    echo ENABLED > "%gameFlagFile%"
    call :PrintYellow "Restart zapret to apply changes"
) else (
    echo Disabling game filter...
    del /f /q "%gameFlagFile%"
    call :PrintYellow "Restart zapret to apply changes"
)

pause
goto menu


:: CHECK UPDATES SWITCH
:check_updates_switch_status
chcp 437 > nul

set "checkUpdatesFlag=%~dp0utils\check_updates.enabled"

if exist "%checkUpdatesFlag%" (
    set "CheckUpdatesStatus=enabled"
) else (
    set "CheckUpdatesStatus=disabled"
)
exit /b


:check_updates_switch
chcp 437 > nul
cls

set "checkUpdatesFlag=%~dp0utils\check_updates.enabled"

if not exist "%~dp0utils\" mkdir "%~dp0utils"

if not exist "%checkUpdatesFlag%" (
    echo Enabling check updates...
    echo ENABLED > "%checkUpdatesFlag%"
) else (
    echo Disabling check updates...
    del /f /q "%checkUpdatesFlag%"
)

pause
goto menu


:: IPSET SWITCH
:ipset_switch_status
chcp 437 > nul

set "listFile=%~dp0lists\ipset-all.txt"
for /f %%i in ('type "%listFile%" 2^>nul ^| find /c /v ""') do set "lineCount=%%i"

if !lineCount!==0 (
    set "IPsetStatus=any"
) else (
    findstr /R "^203\.0\.113\.113/32$" "%listFile%" >nul 2>&1
    if !errorlevel!==0 (
        set "IPsetStatus=none"
    ) else (
        set "IPsetStatus=loaded"
    )
)
exit /b


:ipset_switch
chcp 437 > nul
cls

set "listFile=%~dp0lists\ipset-all.txt"
set "backupFile=%listFile%.backup"

echo Current ipset mode: %IPsetStatus%
echo:
echo Modes:
echo   any    - empty ipset (all traffic goes through zapret)
echo   none   - dummy IP (no traffic goes through zapret by IP)
echo   loaded - use ipset-all.txt.backup
echo:
echo 1. Switch to 'any' mode
echo 2. Switch to 'none' mode
echo 3. Restore from backup ('loaded' mode)
echo 0. Back to menu
echo:
set /p "ipset_mode_choice=Choose mode (0-3): "

if "%ipset_mode_choice%"=="0" goto menu
if "%ipset_mode_choice%"=="1" (
    if exist "%listFile%" copy /y "%listFile%" "%backupFile%" > nul
    echo. > "%listFile%"
    call :PrintGreen "Switched to 'any' mode (empty ipset)"
    call :PrintYellow "Restart zapret to apply changes"
)
if "%ipset_mode_choice%"=="2" (
    if exist "%listFile%" copy /y "%listFile%" "%backupFile%" > nul
    echo 203.0.113.113/32> "%listFile%"
    call :PrintGreen "Switched to 'none' mode (dummy IP)"
    call :PrintYellow "Restart zapret to apply changes"
)
if "%ipset_mode_choice%"=="3" (
    if exist "%backupFile%" (
        copy /y "%backupFile%" "%listFile%" > nul
        call :PrintGreen "Restored from backup"
        call :PrintYellow "Restart zapret to apply changes"
    ) else (
        call :PrintRed "Backup file not found"
    )
)

pause
goto menu


:: WINDIVERT CLEANUP
:windivert_cleanup
chcp 437 > nul
cls

echo Stopping and removing WinDivert driver...
echo (useful before deleting the build folder or when the driver is stuck)
echo:

net stop "WinDivert" >nul 2>&1
sc delete "WinDivert" >nul 2>&1
net stop "WinDivert14" >nul 2>&1
sc delete "WinDivert14" >nul 2>&1

sc query "WinDivert" >nul 2>&1
if !errorlevel!==0 (
    call :PrintYellow "WinDivert still present. Reboot may be required."
) else (
    call :PrintGreen "WinDivert driver cleaned up."
)

echo:
pause
goto menu


:: RUN TESTS
:run_tests
chcp 65001 >nul
cls

:: check PowerShell version
powershell -NoProfile -Command "if ($PSVersionTable -and $PSVersionTable.PSVersion -and $PSVersionTable.PSVersion.Major -ge 3) { exit 0 } else { exit 1 }" >nul 2>&1
if %errorLevel% neq 0 (
    echo PowerShell 3.0 or newer is required.
    echo Please upgrade PowerShell and rerun this script.
    echo:
    pause
    goto menu
)

if not exist "%~dp0utils\test zapret.ps1" (
    call :PrintRed "Test script not found: utils\test zapret.ps1"
    pause
    goto menu
)

echo Starting configuration tests in PowerShell window...
echo:
start "" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\test zapret.ps1"
pause
goto menu


:: CHECK UPDATES
:service_check_updates
cls
chcp 65001 > nul

echo Checking for updates...
echo:

set "GITHUB_REPO=https://api.github.com/repos/NE-PABLO/DiskordFix/releases/latest"

:: get latest version
for /f "tokens=*" %%a in ('powershell -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { (Invoke-RestMethod -Uri '%GITHUB_REPO%' -TimeoutSec 10).tag_name } catch { 'error' }"') do set "REMOTE_VERSION=%%a"

if "%REMOTE_VERSION%"=="error" (
    call :PrintRed "Failed to check for updates"
    if not "%~1"=="soft" pause
    goto menu
)

echo Local version:  v%LOCAL_VERSION%
echo Remote version: %REMOTE_VERSION%
echo:

:: normalize versions to major.minor.patch (tag v11.1 == 11.1 == 11.1.0)
set "RV=%REMOTE_VERSION:v=%"
for /f "tokens=1,2,3 delims=." %%a in ("%RV%.0") do set "RV_N=%%a.%%b.%%c"
for /f "tokens=1,2,3 delims=." %%a in ("%LOCAL_VERSION%.0") do set "LV_N=%%a.%%b.%%c"
if "%RV_N%"=="%LV_N%" (
    call :PrintGreen "You have the latest version!"
) else (
    call :PrintYellow "New version available: %REMOTE_VERSION%"
    call :PrintYellow "Run 'ОБНОВИТЬ сборку.bat' or visit: https://github.com/NE-PABLO/DiskordFix/releases"
)

if not "%~1"=="soft" pause
goto menu


:: AUTO-SELECT
:auto_select
chcp 65001 >nul
if not exist "%~dp0utils\autoselect.ps1" (
    call :PrintRed "Auto-select script not found: utils\autoselect.ps1"
    pause
    goto menu
)
echo Starting auto-selection in PowerShell window...
start "" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\autoselect.ps1"
goto menu


:: QUICK SETUP
:quick_setup
chcp 65001 >nul
if not exist "%~dp0utils\quicksetup.ps1" (
    call :PrintRed "Quick setup script not found: utils\quicksetup.ps1"
    pause
    goto menu
)
echo Starting quick setup in PowerShell window...
start "" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\quicksetup.ps1"
goto menu


:: CHECK COMMAND
:check_command
where %~1 >nul 2>&1
if errorlevel 1 (
    call :PrintRed "Command '%~1' not found"
)
exit /b


:: DISCORD CACHE
:clear_discord_cache
cls
chcp 65001 > nul

tasklist /FI "IMAGENAME eq Discord.exe" | findstr /I "Discord.exe" > nul
if !errorlevel!==0 (
    echo Discord is running, closing...
    taskkill /IM Discord.exe /F > nul
    if !errorlevel! == 0 (
        call :PrintGreen "Discord was successfully closed"
    ) else (
        call :PrintRed "Unable to close Discord"
    )
)

set "discordCacheDir=%appdata%\discord"

for %%d in ("Cache" "Code Cache" "GPUCache") do (
    set "dirPath=!discordCacheDir!\%%~d"
    if exist "!dirPath!" (
        rd /s /q "!dirPath!"
        if !errorlevel!==0 (
            call :PrintGreen "Deleted !dirPath!"
        ) else (
            call :PrintRed "Failed to delete !dirPath!"
        )
    ) else (
        echo %%~d not found, skipping...
    )
)

echo:
pause
goto menu


:: UPDATE IPSET
:update_ipset
cls
chcp 65001 > nul

set "LISTS_PATH=%~dp0lists\"

echo ========================================
echo    Update IP Lists (antifilter.download)
echo ========================================
echo:
echo Sources:
echo   1. ipsum.lst - aggregated IPs (recommended)
echo   2. ip.lst - all blocked IPs
echo   3. allyouneed.lst - IPs + subnets
echo   4. Update all lists
echo   0. Back to menu
echo:
set /p "ipset_choice=Choose source (0-4): "

if "!ipset_choice!"=="0" goto menu
if "!ipset_choice!"=="1" (
    set "IPSET_URL=https://antifilter.download/list/ipsum.lst"
    set "IPSET_FILE=ipset-russia.txt"
    goto do_download
)
if "!ipset_choice!"=="2" (
    set "IPSET_URL=https://antifilter.download/list/ip.lst"
    set "IPSET_FILE=ipset-russia.txt"
    goto do_download
)
if "!ipset_choice!"=="3" (
    set "IPSET_URL=https://antifilter.download/list/allyouneed.lst"
    set "IPSET_FILE=ipset-russia.txt"
    goto do_download
)
if "!ipset_choice!"=="4" goto do_download_all

goto update_ipset

:do_download
echo:
echo Downloading from !IPSET_URL!...

powershell -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { Invoke-WebRequest -Uri '!IPSET_URL!' -OutFile '!LISTS_PATH!!IPSET_FILE!.new' -UseBasicParsing -TimeoutSec 30 } catch { exit 1 }"

if !errorlevel!==0 (
    for %%A in ("!LISTS_PATH!!IPSET_FILE!.new") do set "filesize=%%~zA"
    if !filesize! GTR 1000 (
        move /y "!LISTS_PATH!!IPSET_FILE!.new" "!LISTS_PATH!!IPSET_FILE!" > nul
        call :PrintGreen "Updated !IPSET_FILE! (!filesize! bytes)"
        
        for /f %%L in ('find /c /v "" ^< "!LISTS_PATH!!IPSET_FILE!"') do set "linecount=%%L"
        echo Total IPs: !linecount!
    ) else (
        del /f /q "!LISTS_PATH!!IPSET_FILE!.new" 2>nul
        call :PrintRed "Downloaded file too small, keeping old list"
    )
) else (
    del /f /q "!LISTS_PATH!!IPSET_FILE!.new" 2>nul
    call :PrintRed "Download failed, keeping old list"
)

echo:
pause
goto menu

:do_download_all
echo:
echo Downloading all IP lists...
echo:

:: ipsum (aggregated)
echo [1/2] Downloading ipsum.lst...
powershell -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { Invoke-WebRequest -Uri 'https://antifilter.download/list/ipsum.lst' -OutFile '!LISTS_PATH!ipset-russia.txt.new' -UseBasicParsing -TimeoutSec 30 } catch { exit 1 }"
if !errorlevel!==0 (
    for %%A in ("!LISTS_PATH!ipset-russia.txt.new") do set "filesize=%%~zA"
    if !filesize! GTR 1000 (
        move /y "!LISTS_PATH!ipset-russia.txt.new" "!LISTS_PATH!ipset-russia.txt" > nul
        call :PrintGreen "Updated ipset-russia.txt"
    ) else (
        del /f /q "!LISTS_PATH!ipset-russia.txt.new" 2>nul
        call :PrintYellow "ipsum.lst too small, skipped"
    )
) else (
    del /f /q "!LISTS_PATH!ipset-russia.txt.new" 2>nul
    call :PrintRed "Failed to download ipsum.lst"
)

:: community hostlist
echo [2/2] Downloading community hostlist...
powershell -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { Invoke-WebRequest -Uri 'https://antifilter.download/list/domains.lst' -OutFile '!LISTS_PATH!list-community.txt.new' -UseBasicParsing -TimeoutSec 120 } catch { exit 1 }"
if !errorlevel!==0 (
    for %%A in ("!LISTS_PATH!list-community.txt.new") do set "filesize=%%~zA"
    if !filesize! GTR 1000 (
        move /y "!LISTS_PATH!list-community.txt.new" "!LISTS_PATH!list-community.txt" > nul
        call :PrintGreen "Updated list-community.txt"
    ) else (
        del /f /q "!LISTS_PATH!list-community.txt.new" 2>nul
        call :PrintYellow "Community hostlist too small, skipped"
    )
) else (
    del /f /q "!LISTS_PATH!list-community.txt.new" 2>nul
    call :PrintYellow "Community hostlist not updated (optional)"
)

echo:
call :PrintGreen "IP lists update complete!"
call :PrintYellow "Restart zapret service to apply changes"
echo:
pause
goto menu


:: Utility functions
:PrintGreen
powershell -Command "Write-Host \"%~1\" -ForegroundColor Green" 2>nul || echo [OK] %~1
exit /b

:PrintRed
powershell -Command "Write-Host \"%~1\" -ForegroundColor Red" 2>nul || echo [ERROR] %~1
exit /b

:PrintYellow
powershell -Command "Write-Host \"%~1\" -ForegroundColor Yellow" 2>nul || echo [WARN] %~1
exit /b

:check_extracted
set "extracted=1"

if not exist "%~dp0bin\" set "extracted=0"

if "%extracted%"=="0" (
    echo Zapret must be extracted from archive first
    pause
    exit
)
exit /b 0