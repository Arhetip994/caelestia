<div align="center">

<img src="assets/animatedlogo.svg" width="80" alt="Логотип Caelestia" />

# Caelestia KDE · Arhetip994

[English](README.md) · **Русский**

[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793d1?logo=arch-linux&logoColor=white&style=for-the-badge&labelColor=101418)](https://archlinux.org)
[![Fedora](https://img.shields.io/badge/Fedora-51A2DA?logo=fedora&logoColor=white&style=for-the-badge&labelColor=101418)](https://fedoraproject.org)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white&style=for-the-badge&labelColor=101418)](https://ubuntu.com)
[![KDE Plasma](https://img.shields.io/badge/Plasma_6-1D99F3?logo=kde&logoColor=white&style=for-the-badge&labelColor=101418)](https://kde.org/plasma-desktop)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-9bd0cc?style=for-the-badge&labelColor=101418)](LICENSE)

[![Discord](https://img.shields.io/badge/Discord-5865F2?logo=discord&logoColor=white&style=for-the-badge&labelColor=101418)](https://discord.gg/qTkpHrHp5H)

</div>

Форк [Caelestia KDE 2.8.0](https://github.com/caelestia-kde/caelestia) для KDE Plasma 6 на Wayland.

| Рабочий стол | Экран блокировки |
| --- | --- |
| ![Рабочий стол Caelestia](assets/shell-screenshot.png) | ![Экран блокировки Caelestia](assets/lockscreen-screenshot.png) |

<!-- markdownlint-disable-next-line MD034 -- a bare URL is what GitHub turns into an inline video player -->
https://github.com/user-attachments/assets/38b24e7f-fdd9-43db-872b-8c0ac23a44fd

## Какую ветку выбрать?

| Ветка | Когда выбирать |
| --- | --- |
| [main](https://github.com/Arhetip994/caelestia/tree/main) | Рекомендуется для повседневного использования. Включает общие доработки форка. |
| [dev](https://github.com/Arhetip994/caelestia/tree/dev) | Если хотите попробовать новые показатели Dashboard и оптимизации памяти до их переноса в `main`. Изменения ещё проходят проверку. |
| [upstream](https://github.com/Arhetip994/caelestia/tree/upstream) | Для сравнения с исходной версией KDE-порта на момент создания форка. |

[Сравнить main и dev](https://github.com/Arhetip994/caelestia/compare/main...dev) · [Установка](#установка)

### Что есть и в main, и в dev

- Launcher, Dashboard, Overview и Utilities загружаются при открытии и освобождаются через 30 секунд простоя.
- Карточка памяти показывает пять самых крупных групп процессов по суммарному RSS.
- Значки рабочего стола расположены плотнее. Основным экраном для них служит DP-3, а при его отключении — первый доступный экран.
- В Nexus доступны 13 провайдеров текстов песен. Порядок и выбор источников сохраняются в `~/.config/caelestia/lyrics_providers.json`.

### Что нового в dev

| Компонент | `main` | `dev` |
| --- | --- | --- |
| Dashboard | Показывает пять групп процессов с наибольшим расходом памяти | Дополнительно показывает нагрузку по процессам, показатели NVIDIA, использование ZRAM и состояние NVMe, если эти данные доступны |
| Nexus | Через 8 секунд после запуска создаёт скрытое окно настроек | Создаёт окно при первом открытии и загружает 48 страниц и 37 подстраниц по мере перехода к ним |
| Место под панели | Резервирует место по краям экрана с помощью прозрачных окон | Использует лёгкие окна LayerShellQt, если библиотека доступна |
| Размытие панелей | Создаёт области размытия даже при выключенном эффекте | При выключенном эффекте пропускает этот шаг, а при включённом создаёт только полосы, нужные для выбранного качества |

### Другие доработки в dev

- **Рабочий стол и док.** Поля переименования значков появляются только во время редактирования. Галерея освобождает карточки виджетов после анимации закрытия. На экранах с отключённым отдельным доком оболочка пропускает создание его значков.
- **Изображения и предпросмотр.** Для размытия при блокировке и подсветки обложки используются уменьшенные копии изображений. Окно нововведений загружает медиа по запросу. Неиспользуемые потоки предпросмотра окон автоматически закрываются.
- **Стабильность.** Исправлены ошибки при остановке таймеров служб и освобождении ресурсов Wayland при выходе. Всплывающие подсказки учитывают отступы экрана, на котором появляются.

### Потребление памяти в простое

На системе с NVIDIA и двумя мониторами (2560×1440 и 1080×1920) после оптимизации **PSS оболочки снизился примерно на 47%**. PSS учитывает собственную память процесса и его долю общей памяти.

| Показатель | До оптимизации | После прогрева в `dev` |
| --- | ---: | ---: |
| PSS | 644 МиБ | 340–342 МиБ |
| RSS | 912 МиБ | 568 МиБ |
| USS | 611 МиБ | 309 МиБ |
| Потоки отрисовки | 13 | 5 |

Исходные значения измерены в начале работы над оптимизацией. Для прямого сравнения текущих веток нужен свежий замер `main`. Обе ветки сохраняют окно Nexus в памяти, чтобы при следующем открытии вернуть вас на последнюю страницу. Поэтому после закрытия настроек PSS может остаться выше начального уровня.

### Обновления исходного проекта

После включения GitHub Actions [Check upstream](https://github.com/Arhetip994/caelestia/actions/workflows/check-upstream.yml) ежедневно проверяет новые коммиты оригинала и возможные конфликты с `main`. Слияние выполняется вручную.

## Установка

Подойдут дистрибутивы на базе Arch Linux, Fedora или Debian/Ubuntu с systemd. Нужны KDE Plasma 6 на Wayland и Qt 6.9+.

Для сборки нужен актуальный стабильный Rust с Cargo. CMake собирает `caelestia-lyrics` вместе с оболочкой.
При первой сборке Cargo загружает зависимости, включая закреплённую версию [yamusic-md3](https://github.com/Arhetip994/yamusic-md3).

Для установки `dev` замените `--branch main` на `--branch dev` в команде ниже.

```bash
git clone --branch main --recurse-submodules https://github.com/Arhetip994/caelestia.git ~/caelestia-kde-custom
cd ~/caelestia-kde-custom
bash install.sh
```

### Обновление

- В текстовом установщике выберите *Update*.
- В Nexus откройте *Updates*, выберите ветку и нажмите *Install Updates*.
- В терминале запустите `bash update.sh` и выберите `main` или `dev`.

При обновлении настройки оболочки сохраняются.

### Удаление

В настройках откройте раздел *About* и выберите *Uninstall Caelestia*. В терминале откроется программа удаления и запросит подтверждение.

Также можно выбрать *Uninstall* в установщике или выполнить из каталога репозитория одну из команд `bash ./uninstall.sh` или `bash install.sh --uninstall`.

Если оболочка установлена из пакета, в настройках будет указана команда удаления через пакетный менеджер.

## Горячие клавиши

| Сочетание | Действие |
| --- | --- |
| `Meta` | Меню приложений |
| `Meta + /` | Памятка по горячим клавишам |
| `Meta + X` | Выбор обоев |
| `Meta + Enter` | Терминал |
| `Meta + Tab` | Обзор окон |
| `Meta + 1-5` | Переключение рабочего стола |
| `Meta + B` | Панель уведомлений |
| `Meta + V` | История буфера обмена |
| `Meta + Shift + S` | Снимок экрана |
| `Meta + Shift + A` | Google Lens |
| `Meta + Shift + D` | Распознавание текста |
| `Meta + Ctrl + S` | Запись экрана |
| `Meta + Shift + C` | Пипетка |
| `Meta + Shift + V` | Выбор эмодзи |

## Настройка

Нажмите `Meta` и введите `>Settings`, чтобы открыть Nexus.

- **Appearance** — обои, цвета, шрифты и автоматическая смена обоев.
- **Panels** — элементы панели, Dashboard, меню приложений, боковая панель и обзор окон.
- **Desktop** — правила окон, контекстное меню и Krohnkite.
- **Shortcuts** — изменение сочетаний клавиш и добавление собственных команд.
- **Plugins** — магазин плагинов и установка собственных расширений.

Меняйте обои в разделе *Appearance*. При смене обоев через стандартные настройки KDE цветовая схема оболочки останется прежней.

Настройки сохраняются в `~/.config/caelestia/shell.json`.

## Решение проблем

| Проблема | Решение |
| --- | --- |
| Виджеты не появляются | Выйдите из сеанса и войдите снова или выполните `caelestia shell -d` |
| Цвета не применяются | Выполните `caelestia scheme set -n dynamic` или `caelestia wallpaper -f <image>`. Подробнее в [руководстве](docs/TROUBLESHOOTING.md#34-colors-not-applying) |
| Установка прервалась | Повторно запустите `bash ./scripts/setup.sh` |
| Нужен полный сброс | См. [руководство по устранению неполадок](docs/TROUBLESHOOTING.md) |

Для подробного журнала откройте в Nexus *About → Advanced*, включите *Debug Mode* и выполните `caelestia shell -l`. Вопросы и сообщения об ошибках KDE-порта можно оставить в [GitHub Issues](https://github.com/caelestia-kde/caelestia/issues).

## Структура репозитория

```text
installer/     Текстовый установщик и списки пакетов для дистрибутивов
  tui/         Исходный код интерфейса на C++ и CMakeLists.txt
  data/        menu.json, theme.json, tui.version
  distro/      Установка пакетов для Arch, Debian и Fedora
scripts/       Этапы установки и обновления, общие функции в lib/
src/           Системные файлы и подключённые подмодули
shell/         Оболочка на QML и плагин на C++
docs/          Руководства и описание архитектуры в docs/architecture/
tests/         Тесты вспомогательных функций скриптов на Bash
tools/         Инструменты обслуживания репозитория
assets/        Логотип и снимки экрана для документации
.github/       Рабочие процессы, шаблоны задач и запросов на слияние, проверки CI
```

> [!NOTE]
> Caelestia KDE — порт [caelestia-dots/shell](https://github.com/caelestia-dots/shell) для KDE Plasma. Оригинальные файлы конфигурации Hyprland находятся в [caelestia-dots/caelestia](https://github.com/caelestia-dots/caelestia).
> С вопросами по KDE-порту обращайтесь к его сообществу. Разработчики версии для Hyprland не занимаются поддержкой KDE-порта.

> [!TIP]
> Задать вопрос, показать свой рабочий стол или обсудить участие в проекте можно в [Discord](https://discord.gg/qTkpHrHp5H).

<a href="https://www.star-history.com/?repos=caelestia-kde%2Fcaelestia&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&theme=dark&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
 </picture>
</a>

## Благодарности

- [caelestia-dots/shell](https://github.com/caelestia-dots/shell) и [Caelestia dotfiles](https://github.com/caelestia-dots/caelestia) от [@soramanew](https://github.com/soramanew) - дизайн, оболочка и файлы конфигурации, на которых основан порт
- [ladybug-me](https://github.com/ladybug-me) - руководитель проекта KDE-порта
- [0xSolanaceae](https://github.com/0xSolanaceae) - главный сопровождающий
- [Bali10050](https://github.com/Bali10050/Darkly) - Darkly Qt
- [wrymt](https://github.com/wrymt/darkly-gtk) - Darkly GTK
- [Haidir](https://bitbucket.org/dirn-typo/yet-another-monochrome-icon-set) - набор значков
- [liixini](https://github.com/liixini/skwd-wall) - skwd-wall
- [luisbocanegra](https://github.com/luisbocanegra/plasma-audio-visualizer) - plasma-audio-visualizer
- [dim-ghub](https://github.com/dim-ghub/caelestia-shell) - функции версии 2.0.0
- [dharmx](https://github.com/dharmx/walls) - стандартные обои

## Лицензия

GPL-3.0-or-later — см. [LICENSE](LICENSE).
