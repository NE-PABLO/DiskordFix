# DiscordFix — анализ сборки 10.2 и план обновлений

Дата анализа: 2026-12-30. Автор оригинальной сборки (howdyho / Priler) прекратил поддержку.
Этот репозиторий — продолжаемая сборка. Первая обновлённая версия: **11.0 (MVP)**.

## 1. Что внутри сборки 10.2

| Компонент | Версия / состояние | Назначение |
|---|---|---|
| `bin/winws.exe` | zapret **v72.2** (commit 29935b09) | ядро обхода DPI (TCP/UDP) |
| `bin/WinDivert.dll` + `WinDivert64.sys` | WinDivert 2.2 (2022) | драйвер перехвата пакетов |
| `bin/win7/` | WinDivert для Windows 7 | совместимость |
| `service.bat` | переделка скрипта Flowseal, `LOCAL_VERSION=9.3.0` | установка службы, меню, диагностика |
| `pre-configs/*.bat` (~90 шт.) | стратегии split/fake/multisplit | готовые конфиги под провайдеров |
| `lists/` | hostlist'ы доменов + ipset'ы | что именно обходить |
| `bin/blockcheck/` | zapret blockcheck + cygwin | подбор стратегий |
| `utils/test zapret.ps1` | тестер конфигов | автопроверка пресетов |
| `АВТО-ПОИСК пре-конфига.exe` (2 шт.) | Rust, Priler | автоподбор батника |
| `НАСТРОИТЬ список доменов.exe` | Rust, Priler | выбор доменов |
| `Установить как службу в АВТОЗАПУСК v2.exe` | Rust, Priler (bat_autorunner) | автозапуск |
| `ОБНОВИТЬ сборку.exe` | Rust, Priler (discordfix_autoupdate) | качает с howdyho.net |
| `Запустить майнер.exe`, `Сделать чтобы всё работало вжух.exe` | Rust-шутки автора | рофлы, пользы нет |

## 2. Найденные проблемы

1. **Ядро устарело**: winws v72.2, актуальный официальный релиз bol-van/zapret — **v72.13** (21.07.2026).
2. **`service.bat`**:
   - `LOCAL_VERSION=9.3.0`, хотя сборка 10.2 (`bin/version.txt` = 10.2) — рассинхрон версий;
   - **дублирующиеся метки** (`:service_check_updates`, `:hosts_update`, `:ipset_switch`, `:run_tests`, `:check_command`, `:check_updates_switch*` встречаются дважды) — вторые блоки являются мёртвым кодом, поведение зависит от порядка;
   - проверка обновлений смотрит на **чужой репозиторий** `Flowseal/zapret-discord-youtube`;
   - файл с LF-переносами (у всех остальных батников CRLF) — риск сбоев парсинга cmd;
   - функция «Update hosts file» качает `nickspaargaren/no-google/.../discord_hosts.txt` — **категории discord в этом репозитории больше нет**, функция сломана; hosts-костыль для войса в 2026 не нужен (войс чинится UDP-fake).
3. **`DiscordFix.bat`** (флагманский пресет): старая стратегия `split+autottl+badseq`, войс только на UDP **50000-50100** — новые диапазоны Discord **19294-19344** не покрыты.
4. **Баг в `general.bat`**: `--dpi-desync-fake-discord` и `--dpi-desync-fake-stun` указывают на `quic_initial_www_google_com.bin`, хотя в `bin/` лежат правильные `discord-ip-discovery-with-port.bin` и `stun.bin`.
5. **Списки устарели**: `ipset-russia.txt` не обновлялся (antifilter.download отдаёт свежий ipsum.lst); `list-discord.txt` без wildcard-покрытия части доменов.
6. **Апдейтер мёртв**: `ОБНОВИТЬ сборку.exe` ходит на howdyho.net, автор забросил канал обновлений.
7. **Мусор**: шуточные exe («майнер», «вжух») пугают антивирусы и пользователей, пользы не несут.
8. WinDivert-драйвер обновлять **не нужно** — в v72.13 тот же самый (md5 совпадает).

## 3. Список обновлений

### MVP — версия 11.0 (сделано в этом релизе)
- [x] Ядро `winws.exe` v72.2 → **v72.13** (официальные бинарники bol-van/zapret), включая копию в blockcheck; обновлены `ip2net.exe`, `mdig.exe`.
- [x] `service.bat` v11.0.0: убраны дубли меток, CRLF, единая версия, проверка обновлений → **NE-PABLO/DiskordFix releases**, сломанный hosts-костыль заменён на полезную «Cleanup WinDivert driver».
- [x] Исправлен баг fake-discord/fake-stun блобов в `general.bat`.
- [x] Новые пресеты v11: `DiscordFix v11.bat`, `DiscordFix v11 (ALT).bat`, `UltimateFix v11.bat`, `YoutubeFix v11.bat` (multisplit+seqovl, UDP 19294-19344 и 50000-50100, корректные fake-блобы).
- [x] Обновлён `ipset-russia.txt` (antifilter.download ipsum.lst, 12699 подсетей); `list-discord.txt` очищен от мёртвых строк `*.domain`/`domain:*` (zapret их не понимает), добавлен `discordapp.page.link`.
- [x] Новый `ОБНОВИТЬ сборку.bat` — обновление из GitHub Releases этого репозитория (вместо мёртвого exe).
- [x] Удалены шуточные exe («майнер», «вжух») и мёртвый exe-апдейтер (в оригинальном архиве 10.2 они сохранены).
- [x] Документация: README.md, CHANGELOG.md, этот план, памятка «5. ОБНОВЛЕНИЕ v11.txt».
- [x] Архивы в репозитории: `DiscordFix_10.2.zip` (оригинал, побайтово из initial commit) и `DiscordFix_11.0.zip` (MVP).
- [x] GitHub Release v11.0 с архивом — на него смотрит встроенная проверка обновлений.

### Версия 11.1 (сделано)
- [x] Движок **winws2 v1.0.9 + Lua** (официальный zapret-win-bundle от 13.12.2026, новее Flowseal 2.0.0 с v1.0.7): `bin/winws2.exe`, `lua/` (zapret-lib/antidpi/auto/obfs/pcap + blobs.lua + quic-upgrade.lua), новые блобы google2/3 и stun2. Классический winws v72.13 и все старые пресеты сохранены (dual-engine).
- [x] Пресеты v11.1 на winws2: DiscordFix / DiscordFix (ALT) / UltimateFix / YoutubeFix (профили, import-шаблоны, `--lua-desync`).
- [x] `service.bat`: установка службы на обоих движках (winws2 — парсер с `--chdir`, как в Flowseal 2.0.0), статус/стоп видят winws2, исправлено сравнение версий и подстановка `%GameFilter%`.
- [x] Автоподбор пресета: свой тестер `utils/autoselect.ps1` + `АВТОПОДБОР стратегии.bat` + пункт 13 в service.bat (7 HTTPS-эндпоинтов, скоринг, отчёт, best_preset.txt).
- [x] **11.2**: автоподбор под провайдера — группы Discord/YouTube, приоритет «работают оба», вторая волна из 12 старых стратегий (аналог автопоиска howdyho), ключи -Extended/-Presets.
- [x] CI: `.github/workflows/release.yml` (тег `v*` → проверки → zip → Release), `checks.yml` (push/PR), `scripts/check_build.py`, `scripts/make_release.py`.
- [x] 62 старых батника переведены LF → CRLF.
- [x] Репозиторий сделан публичным — анонимная проверка обновлений работает.

### Следующие итерации
- [ ] Тестовый стенд Windows: прогон автоподбора, `utils/test zapret.ps1` и blockcheck на реальных провайдерах; докрутка стратегий по результатам (в Linux-среде сборки невозможно).
- [ ] Полное обновление `list-community.txt` (39 МБ свежий domains.lst против 21 МБ в сборке) — опционально, качается апдейтером.
- [ ] Обновление `ipset-discord.txt` из курируемого источника (текущий список рабочий, 325 подсетей).
- [ ] Перенос остальных пресетов на winws2 (когда стратегии подтвердятся на Windows).
- [ ] YouTube WS-компенсация (wssize-compensate/retry из Flowseal) — опциональный профиль.
- [ ] Перенос утилит Priler (автопоиск/селектор доменов) на открытую пересобираемую основу.

## 4. Риски и ограничения MVP
- Батники и exe **нельзя запустить в Linux-среде сборки** — проверка ограничена статической (версии бинарников, синтаксис, метки, кодировки, совместимость опций с v72.13). Нужен прогон на Windows.
- ~~Репозиторий приватный~~ — **решено**: репозиторий публичный с 30.12.2026, проверка обновлений работает анонимно.
- Старые пресеты сохранены без изменений — поведение для текущих пользователей не ломается.