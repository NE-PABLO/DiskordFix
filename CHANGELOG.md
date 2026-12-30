# Changelog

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