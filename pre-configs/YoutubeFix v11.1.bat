@echo off
chcp 65001 >nul
:: DiscordFix 11.1 YouTube - winws2 v1.0.9 + Lua

cd /d "%~dp0.."
call service.bat status_zapret
call service.bat check_updates
echo:

set "BIN=%~dp0..\bin\"
set "LISTS=%~dp0..\lists\"
set "LUA=%~dp0..\lua\"
cd /d %BIN%

start "zapret: %~n0" /min "%BIN%winws2.exe" --wf-tcp-out=80,443 --wf-udp-out=443 ^
--lua-init=@"%LUA%blobs.lua" ^
--lua-init=@"%LUA%zapret-lib.lua" ^
--lua-init=@"%LUA%zapret-antidpi.lua" ^
--template=i ^
--ipset-exclude="%LISTS%ipset-exclude.txt" ^
--new ^
--template=h ^
--hostlist-exclude="%LISTS%list-exclude.txt" ^
--import=i ^
--new ^
--name="Youtube QUIC" ^
--filter-udp=443 ^
--hostlist="%LISTS%list-youtube.txt" ^
--import=h ^
--payload=quic_initial ^
--lua-desync=fake:blob=quic_google:repeats=6 ^
--new ^
--name="Youtube TLS" ^
--filter-tcp=443 ^
--hostlist="%LISTS%list-google.txt" ^
--payload=tls_client_hello ^
--lua-desync=multisplit:pos=1:seqovl=681:seqovl_pattern=tls_google:ip_id=zero ^
--new ^
--name="Youtube HTTP" ^
--filter-tcp=80,443 ^
--hostlist="%LISTS%list-youtube.txt" ^
--import=h ^
--payload=tls_client_hello,http_req ^
--lua-desync=multisplit:pos=1:seqovl=568:seqovl_pattern=tls_4pda