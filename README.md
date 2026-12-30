# DiscordFix (продолжаемая сборка)

Обход DPI-блокировок для **Discord (включая войс)**, **YouTube** и других сервисов на Windows.
Основано на [zapret](https://github.com/bol-van/zapret) (winws + WinDivert).

Оригинальная сборка — [Discord Fix с howdyho.net](https://howdyho.net/windows-software/discord-fix-snova-rabotayushij-diskord-vojs-zvonki) (Update 10.2).
Автор прекратил поддержку, этот репозиторий продолжает развитие сборки.

## Версии
- **11.2** — текущая: автоподбор под твоего провайдера — ищет пресет, где работают **и Discord, и YouTube сразу** (вторая волна из старых стратегий, если новые не подошли).
- **11.1** — два движка (классический winws **v72.13** + новый **winws2 v1.0.9 с Lua**), пресеты v11.1, автоподбор стратегии, CI-сборка релизов. См. [CHANGELOG.md](CHANGELOG.md).
- **11.0 (MVP)** — ядро zapret v72.13, исправленный `service.bat`, пресеты v11, обновлённые списки, рабочий апдейтер.
- **10.2** — оригинал, сохранён в `DiscordFix_10.2.zip` (побайтово из initial commit).

## Скачать
- Архив последней версии: [Releases](https://github.com/NE-PABLO/DiskordFix/releases) или `DiscordFix_11.2.zip` в корне репозитория.
- **Распакуйте архив перед запуском** (из временной папки ZIP ничего не заработает).

## Быстрый старт
1. Выключите все VPN / WARP / подобный софт.
2. Поставьте публичные DNS (1.1.1.1 или 8.8.8.8).
3. Откройте папку `pre-configs` и запустите **от имени администратора**:
   - только Discord → `DiscordFix v11.1.bat` (если не помогло — `DiscordFix v11.1 (ALT).bat`);
   - Discord + YouTube + остальное → `UltimateFix v11.1.bat`;
   - только YouTube → `YoutubeFix v11.1.bat`.
   Пресеты v11.1 работают на новом движке winws2+Lua; пресеты v11 (на классическом winws v72.13) тоже на месте.
4. Войс Discord работает через UDP 19294-19344 и 50000-50100 — ничего дополнительно настраивать не нужно.

**Не работает на твоём провайдере? Запусти `АВТОПОДБОР стратегии.bat`** (или `service.bat` → пункт 13). Он прогонит пресеты и выберет тот, где на твоём провайдере работают **и Discord, и YouTube одновременно**; если новые пресеты не подошли — автоматически переберёт старые проверенные стратегии (UltimateFix_ALT, провайдерские пресеты, RussiaFix). Победитель сохраняется в `utils\best_preset.txt`, отчёт — в `utils\autoselect_report.txt`. UDP-войс автоподбор не проверяет — зайди в голосовой канал Discord и проверь сам.
Подробный FAQ — в файле `2. ПРОЧТИ_МЕНЯ.txt` (из оригинальной сборки, по-прежнему актуален).

## Автозапуск / служба
`service.bat` → «Install as Service» (выбрать пресет) либо `Установить как службу в АВТОЗАПУСК v2.exe`.
Удаление: `service.bat` → «Remove Services», затем «Cleanup WinDivert driver».

## Обновление
Запустите `ОБНОВИТЬ сборку.bat` — скачает последний релиз с GitHub этого репозитория (репозиторий публичный, токен не нужен).

## Что внутри
| Путь | Назначение |
|---|---|
| `bin/` | winws v72.13 + winws2 v1.0.9, WinDivert, fake-блобы, blockcheck |
| `lua/` | Lua-библиотеки winws2 (официальные zapret-lib/antidpi/auto/obfs + blobs) |
| `pre-configs/` | готовые пресеты (v11.1 на winws2, v11 на winws + все старые) |
| `lists/` | hostlist'ы доменов и ipset'ы |
| `service.bat` | служба (оба движка), диагностика, обновление списков, тесты, автоподбор |
| `utils/` | тестер конфигов, апдейтер, автоподбор (`autoselect.ps1`) |
| `scripts/`, `.github/` | CI: статические проверки и автосборка релизов по тегу |
| `docs/UPDATE_PLAN.md` | анализ сборки 10.2 и план обновлений |

## Кредиты
- [bol-van/zapret](https://github.com/bol-van/zapret) — ядро обхода DPI
- [basil00/WinDivert](https://github.com/basil00/WinDivert) — драйвер перехвата пакетов
- [bol-van/zapret-win-bundle](https://github.com/bol-van/zapret-win-bundle) — winws2 и официальные Lua-библиотеки
- [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) — основа service.bat, стратегий и blobs.lua
- [Priler](https://github.com/Priler) — утилиты оригинальной сборки (автопоиск, селектор доменов, автораннер)
- howdyho.net — оригинальная сборка Discord Fix
- [V3nilla/IPSets-For-Bypass-in-Russia](https://github.com/V3nilla/IPSets-For-Bypass-in-Russia), antifilter.download — списки

## Антивирус ругается?
WinDivert манипулирует сетевыми пакетами — в этом смысл фикса. Это не вирус.
Подробнее: [комментарий разработчика zapret](https://github.com/bol-van/zapret/issues/393).
Шуточные exe из оригинала («майнер», «вжух») удалены в 11.0; они сохранены только в архиве 10.2.