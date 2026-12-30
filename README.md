# DiscordFix (продолжаемая сборка)

Обход DPI-блокировок для **Discord (включая войс)**, **YouTube** и других сервисов на Windows.
Основано на [zapret](https://github.com/bol-van/zapret) (winws + WinDivert).

Оригинальная сборка — [Discord Fix с howdyho.net](https://howdyho.net/windows-software/discord-fix-snova-rabotayushij-diskord-vojs-zvonki) (Update 10.2).
Автор прекратил поддержку, этот репозиторий продолжает развитие сборки.

## Версии
- **11.0 (MVP)** — текущая: ядро zapret **v72.13**, исправленный `service.bat`, новые пресеты v11, обновлённые списки, рабочий апдейтер. См. [CHANGELOG.md](CHANGELOG.md).
- **10.2** — оригинал, сохранён в `DiscordFix_10.2.zip` (побайтово из initial commit).

## Скачать
- Архив последней версии: [Releases](https://github.com/NE-PABLO/DiskordFix/releases) или `DiscordFix_11.0.zip` в корне репозитория.
- **Распакуйте архив перед запуском** (из временной папки ZIP ничего не заработает).

## Быстрый старт
1. Выключите все VPN / WARP / подобный софт.
2. Поставьте публичные DNS (1.1.1.1 или 8.8.8.8).
3. Откройте папку `pre-configs` и запустите **от имени администратора**:
   - только Discord → `DiscordFix v11.bat` (если не помогло — `DiscordFix v11 (ALT).bat`);
   - Discord + YouTube + остальное → `UltimateFix v11.bat`;
   - только YouTube → `YoutubeFix v11.bat`.
4. Войс Discord работает через UDP 19294-19344 и 50000-50100 — ничего дополнительно настраивать не нужно.

Не подошёл пресет? Запустите `АВТО-ПОИСК пре-конфига.exe` или `service.bat` → «Run Tests».
Подробный FAQ — в файле `2. ПРОЧТИ_МЕНЯ.txt` (из оригинальной сборки, по-прежнему актуален).

## Автозапуск / служба
`service.bat` → «Install as Service» (выбрать пресет) либо `Установить как службу в АВТОЗАПУСК v2.exe`.
Удаление: `service.bat` → «Remove Services», затем «Cleanup WinDivert driver».

## Обновление
Запустите `ОБНОВИТЬ сборку.bat` — скачает последний релиз с GitHub этого репозитория.
Если репозиторий приватный, положите GitHub-токен (доступ на чтение repo) в `utils\github_token.txt`.

## Что внутри
| Путь | Назначение |
|---|---|
| `bin/` | winws v72.13, WinDivert, fake-блобы, blockcheck |
| `pre-configs/` | готовые пресеты (v11 + все старые для совместимости) |
| `lists/` | hostlist'ы доменов и ipset'ы |
| `service.bat` | служба, диагностика, обновление списков, тесты |
| `utils/` | тестер конфигов, апдейтер |
| `docs/UPDATE_PLAN.md` | анализ сборки 10.2 и план обновлений |

## Кредиты
- [bol-van/zapret](https://github.com/bol-van/zapret) — ядро обхода DPI
- [basil00/WinDivert](https://github.com/basil00/WinDivert) — драйвер перехвата пакетов
- [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) — основа service.bat и стратегий
- [Priler](https://github.com/Priler) — утилиты оригинальной сборки (автопоиск, селектор доменов, автораннер)
- howdyho.net — оригинальная сборка Discord Fix
- [V3nilla/IPSets-For-Bypass-in-Russia](https://github.com/V3nilla/IPSets-For-Bypass-in-Russia), antifilter.download — списки

## Антивирус ругается?
WinDivert манипулирует сетевыми пакетами — в этом смысл фикса. Это не вирус.
Подробнее: [комментарий разработчика zapret](https://github.com/bol-van/zapret/issues/393).
Шуточные exe из оригинала («майнер», «вжух») удалены в 11.0; они сохранены только в архиве 10.2.