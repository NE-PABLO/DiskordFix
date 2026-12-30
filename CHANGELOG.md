# Changelog

## 11.2 — 2026-12-30
Автоподбор под конкретного провайдера (как у howdyho, но с проверкой обоих сервисов).

### Улучшено
- `utils/autoselect.ps1` / `АВТОПОДБОР стратегии.bat`:
  - цель подбора — пресет, где **одновременно работают и Discord, и YouTube**: эндпоинты разбиты на группы (Discord: API/Gateway/CDN/Media/Main; YouTube: youtube.com/redirector.googlevideo.com), ранжирование сначала по числу полностью прошедших групп, потом по очкам и задержке;
  - **вторая волна**: если ни один пресет v11/v11.1 не прошёл оба сервиса, автоматически тестируются 12 старых проверенных стратегий (UltimateFix v9.2/v9.3, UltimateFix_ALT v1-v5/EXTENDED, провайдерские для Билайн/Ростелеком/Инфолинк/МГТС, RussiaFix ALT) — те самые, что перебирал автопоиск howdyho;
  - ключ `-Extended` — сразу тестировать все волны; `-Presets` — свой список;
  - в отчёте видно по каждой группе (Discord x/5, YouTube x/2), победитель сохраняется в `utils/best_preset.txt`.

### Совместимость
- Пресеты и движки не менялись; обновление безопасно поверх 11.1.

## 11.1 — 2026-12-30
Второй движок, автоподбор и CI. Репозиторий теперь публичный — проверка обновлений работает без токена.

### Новое
- **Движок winws2 v1.0.9 + Lua** (официальный [zapret-win-bundle](https://github.com/bol-van/zapret-win-bundle), 13.12.2026 — новее, чем winws2 v1.0.7 в Flowseal 2.0.0):
  - `bin/winws2.exe` добавлен рядом с классическим `winws.exe` v72.13 — оба движка в сборке;
  - `lua/`: официальные `zapret-lib.lua`, `zapret-antidpi.lua`, `zapret-auto.lua`, `zapret-obfs.lua`, `zapret-pcap.lua` + `blobs.lua` (загрузчик блобов под наш bin) и `quic-upgrade.lua`;
  - новые блобы в bin: `quic_initial_www_google_com_2/3.bin`, `tls_clienthello_www_google_com_2/3.bin`, `stun2.bin`.
- **Пресеты v11.1 на winws2** (декларативные профили, import-шаблоны, `--lua-desync`):
  - `DiscordFix v11.1.bat` — только Discord (multisplit+seqovl, войс UDP 19294-19344/50000-50100);
  - `DiscordFix v11.1 (ALT).bat` — для устойчивых DPI (fake с tls_mod + fakedsplit, tcp_ts, ip_id=zero, войс по ipset);
  - `UltimateFix v11.1.bat` — Discord + YouTube + общие списки + игровой фильтр;
  - `YoutubeFix v11.1.bat` — только YouTube.
- **Автоподбор стратегии**: `АВТОПОДБОР стратегии.bat` + `utils/autoselect.ps1` (или `service.bat` → пункт 13). Прогоняет пресеты v11/v11.1, проверяет 7 HTTPS-эндпоинтов Discord/YouTube, выбирает лучший по числу успехов и задержке, сохраняет отчёт (`utils/autoselect_report.txt`) и победителя (`utils/best_preset.txt`). UDP-войс проверяется вручную в Discord.
- **CI (GitHub Actions)**:
  - `release.yml` — по тегу `v*`: статические проверки → сборка `DiscordFix_<версия>.zip` → GitHub Release с архивом;
  - `checks.yml` — статические проверки на каждый push/PR;
  - `scripts/check_build.py` — CRLF, дубли меток, ссылки пресетов на файлы, блобы и Lua-функции, версии, совместимость Lua;
  - `scripts/make_release.py` — сборка архива из git-tracked файлов.

### Исправления
- `service.bat` v11.1:
  - установка службы понимает **оба движка**: winws2-пресеты парсятся в режиме `--chdir` с относительными путями (как в Flowseal 2.0.0), классические — старым парсером;
  - статус и удаление службы видят `winws2.exe`;
  - исправлено сравнение версий при проверке обновлений (`v11.1` == `11.1` == `11.1.0`; раньше всегда показывало «доступна новая версия»);
  - подстановка `%GameFilter%` при установке пресетов с игровым фильтром (раньше попадала в аргументы буквально).
- **62 старых батника переведены с LF на CRLF** (наследие 10.2; LF ломает разбор меток и многострочных команд в cmd).

### Совместимость
- Классический `winws.exe` v72.13 и все ~100 старых пресетов сохранены — поведение не ломается.
- Lua-библиотеки и winws2 из одного релиза bundle (NFQWS2_COMPAT_VER=6 совпадает).

### Known limitations
- По-прежнему **не прогнано на Windows** (сборка в Linux-среде): проверки статические + сверка всех опций пресетов с help-строками winws2 v1.0.9. Нужен живой тест: автоподбор, войс, `utils/test zapret.ps1`.

## 11.0 (MVP) — 2026-12-30
Первый релиз продолжаемой сборки (оригинал 10.2 заброшен автором).

### Ядро
- `winws.exe` обновлён **v72.2 → v72.13** (официальные бинарники bol-van/zapret, 21.07.2026), включая копию в blockcheck.
- Обновлены `ip2net.exe` и `mdig.exe` в blockcheck.
- WinDivert не менялся — в v72.13 тот же драйвер (md5 идентичен).

### Исправления
- `service.bat`:
  - убраны дублирующиеся метки (мёртвый код), файл переведён на CRLF;
  - версия синхронизирована: `LOCAL_VERSION=11.0.0`;
  - проверка обновлений теперь смотрит на **NE-PABLO/DiskordFix releases** (было: чужой репозиторий Flowseal);
  - сломанная функция «Update hosts file» (источник no-google/discord_hosts мёртв, hosts-костыль не нужен) заменена на «Cleanup WinDivert driver»;
  - из «Update all lists» убран мёртвый источник Discord IP.
- `general.bat`: исправлен баг — fake-пакеты Discord/STUN слались как Google QUIC; теперь используются `discord-ip-discovery-with-port.bin` и `stun.bin`. Файл переведён на CRLF.
- `list-discord.txt`: удалены мёртвые строки формата `*.domain` / `domain:*` (zapret их не понимает; поддомены покрываются автоматически), добавлен `discordapp.page.link`.

### Новое
- Пресеты v11 (zapret v72.13, multisplit+seqovl, войс на UDP **19294-19344** и 50000-50100, корректные fake-блобы):
  - `DiscordFix v11.bat` — только Discord;
  - `DiscordFix v11 (ALT).bat` — для устойчивых DPI (fake+multidisorder, md5sig/badseq);
  - `UltimateFix v11.bat` — Discord + YouTube + общий список, с игровым фильтром;
  - `YoutubeFix v11.bat` — только YouTube.
- `ОБНОВИТЬ сборку.bat` + `utils/update.ps1` — обновление из GitHub Releases этого репозитория (поддерживает приватный репо через `utils/github_token.txt`).
- `ipset-russia.txt` обновлён с antifilter.download (ipsum.lst, 12699 подсетей).
- Документация: README.md, CHANGELOG.md, docs/UPDATE_PLAN.md, «5. ОБНОВЛЕНИЕ v11.txt».
- В репозитории лежат архивы: `DiscordFix_10.2.zip` (оригинал) и `DiscordFix_11.0.zip`.

### Удалено
- `Запустить майнер.exe`, `Сделать чтобы всё работало вжух.exe` — шуточные программы автора, пользы нет, пугают антивирусы (сохранены в архиве 10.2).
- `ОБНОВИТЬ сборку.exe` — ходил на howdyho.net, канал обновлений мёртв (заменён bat-апдейтером).

### Совместимость
- Все старые пресеты, утилиты Priler, blockcheck и тестер конфигов сохранены без изменений.
- Опции старых пресетов совместимы с winws v72.13 (legacy-режим сохранён в zapret).

### Known limitations
- Сборка собрана в Linux-среде: батники/exe статически проверены, но **не прогнаны на Windows** — нужен тест на реальных провайдерах.
- Приватный репозиторий: анонимная проверка обновлений не сработает без токена или публичности репо.

## 10.2 — оригинал (howdyho.net)
См. описание на сайте и `2. ПРОЧТИ_МЕНЯ.txt`. Архив: `DiscordFix_10.2.zip`.