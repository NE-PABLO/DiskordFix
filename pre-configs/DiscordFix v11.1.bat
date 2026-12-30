@echo off
chcp 65001 >nul
:: DiscordFix 11.1 - winws2 v1.0.9 + Lua (zapret)

cd /d "%~dp0.."
call service.bat status_zapret
call service.bat check_updates
echo:

set "BIN=%~dp0..\bin\"
set "LISTS=%~dp0..\lists\"
set "LUA=%~dp0..\lua\"
cd /d %BIN%

start "zapret: %~n0" /min "%BIN%winws2.exe" --wf-tcp-out=443,2053,2083,2087,2096,8443 --wf-udp-out=443,19294-19344,50000-50100 ^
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
--name="Discord QUIC" ^
--filter-udp=443 ^
--hostlist="%LISTS%list-discord.txt" ^
--import=h ^
--payload=quic_initial ^
--lua-desync=fake:blob=quic_google:repeats=6 ^
--new ^
--name="Discord Voice" ^
--filter-udp=19294-19344,50000-50100 ^
--filter-l7=discord,stun ^
--payload=discord_ip_discovery ^
--lua-desync=fake:blob=ACTIVE_DISCORD:repeats=6 ^
--payload=stun ^
--lua-desync=fake:blob=stun:repeats=2 ^
--new ^
--name="Discord Media" ^
--filter-tcp=2053,2083,2087,2096,8443 ^
--hostlist-domains=discord.media ^
--payload=tls_client_hello ^
--lua-desync=multisplit:pos=1:seqovl=681:seqovl_pattern=tls_google ^
--new ^
--name="Discord TLS" ^
--filter-tcp=443 ^
--hostlist="%LISTS%list-discord.txt" ^
--import=h ^
--payload=tls_client_hello ^
--lua-desync=multisplit:pos=1:seqovl=681:seqovl_pattern=tls_google