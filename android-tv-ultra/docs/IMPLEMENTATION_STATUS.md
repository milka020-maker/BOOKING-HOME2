# BOOKING HOME Android TV — implementation status

Branch: `booking-home-ultra`  
Policy: Debug APK only. No Release build, merge, deployment, or data deletion.

**Status meaning:** “Внесено в исходники” is not the same as “проверено”. No item is marked runtime-verified until a successful Debug compile/test and the user's physical TV Box check where applicable.

| ТЗ | Текущий статус | Основные файлы | Что ещё требуется для подтверждения |
|---|---|---|---|
| 0. Debug/signing/version | Внесено в исходники: удалён Debug `.debug` suffix; сохранён исходный applicationId; проверены Debug-only workflow, постоянный keystore, versionCode/versionName и ABI | `app/build.gradle.kts`, `app/debug.keystore`, `.github/workflows/booking-home-ultra.yml`, `docs/DEBUG_SIGNING.md` | Успешно собрать Debug APK, сверить подпись APK с SHA-256 keystore и проверить обновление поверх предыдущего APK |
| 1. Android TV / density / images | Внесено в исходники: root pixel size через `onSizeChanged`, density/fontScale, 1920×1080 home/Welcome targets, 600×400 RGB_565 card requests | `MainActivity.kt`, `scripts/optimize_tv_images.py`, `scripts/create_blur.py` | Компиляция и проверка памяти/кадров на TV Box |
| 2. Welcome / language | Внесено в исходники: RU/EN, собственный Welcome blur, стартовый фокус Continue, очистка Welcome bitmap-кэшей при выходе | `MainActivity.kt`, `values/strings.xml`, `values-en/strings.xml`, `scripts/optimize_tv_images.py` | Проверить на TV Box обрезку фото, фокус, сохранение языка и освобождение памяти |
| 3. Main menu | Внесено в исходники: четыре раздела; нет дополнительных пунктов меню; при входе на рабочий стол начальный фокус на «Главная»; смена раздела стрелками и OK оставляет фокус на выбранном пункте; в содержимое переводит только явное ↓ | `MainActivity.kt`, `NAVIGATION.md` | Запустить Compose focus tests и проверить пультом |
| 4. Home layout/cards | Внесено в исходники: размеры карточек/меню, hero PANEL, 10 карточных позиций из JSON, рейтинг, цена, общий focus glow без отдельного focus pill, scroll/focus | `MainActivity.kt`, `assets/apartments.json` | Проверить реальные координаты, видимость следующей карточки и нижний отступ на TV Box |
| 5. Background/logo preservation | Скрипт изменён: исходное фото `bg_hero.jpg` и встроенный в него логотип сохраняются; before/after crops фиксируют отсутствие любых правок/добавления второго логотипа; blur создаётся из сохранённого оригинала | `scripts/create_blur.py`, `docs/logo_cleanup` (генерируется), `docs/glass_check` (генерируется) | Просмотреть фактические before/after crops после разрешённого запуска CI |
| 6. Matte glass | Внесено в исходники: централизованные параметры, кэш sharp/blur fragments, отдельный Welcome backdrop, shared repeated grain, pre-blurred backdrop для карточек и услуг; selected apartment card blur включён по ТЗ | `GlassStyle.kt`, `MainActivity.kt`, `scripts/create_blur.py`, `scripts/optimize_tv_images.py` | Компиляция и визуальная проверка прозрачности/швов; подтвердить хеши ресурсов |
| 7. Focus glow | Внесено в исходники: #DCE6F5, alpha 0.75, BlurMaskFilter, CLEAR interior, 400×300 bitmap cap, 16dp glow, 150ms tween, scale 1.05 | `MainActivity.kt`, `GlassStyle.kt` | Проверить внешний вид/кадрирование на TV Box |
| 8. DPAD/focus | Внесено в исходники: bounded safe focus retries, onPlaced attachment для меню, LazyRow visibility wait, начальный фокус на nav_0; загрузка каталога квартир больше не перехватывает фокус; блокировка автофокуса контента после смены раздела стрелками/OK; явный ↓ для входа в контент; edge handling | `MainActivity.kt`, `ComposeFocusGroupTest.kt`, `BookingHomeTvFocusFlowTest.kt` | Компиляция и выполнение instrumentation tests; затем проверка физическим пультом |
| 9. Details/services/weather/account | Внесено в исходники: фото над информационной панелью, вертикальная навигация, 3-колоночные услуги, 4 города и Open-Meteo cache, гостевой кабинет | `MainActivity.kt`, `assets/apartments.json`, `assets/services.json`, `assets/guest_demo.json` | Проверить сценарии и сеть на TV Box |
| 10. Text palette | Внесено в исходники: централизованные TextColors; прямые Color.White/FFFFFF в основном UI и theme устранены | `ui/theme/Color.kt`, `ui/theme/GlassStyle.kt`, `scripts/verify_tv_resources.py` | Пройти проверку ресурсов и визуально проверить контраст |
| 11. Login scaffold | Внесено в исходники: REQUIRE_LOGIN=false, локальный DataStore session, Debug guest preset | `MainActivity.kt`, `docs/NAVIGATION.md` | Проверить вход/выход и сохранение сессии после перезапуска |
| 12. Banner/crash/debug overlay | Внесено в исходники: banner 320×180 проверяется; crash.txt flow; Debug overlay с version, focus/key, REP, FPS/AVG/MIN, JANK и FOCUS_MS | `AndroidManifest.xml`, `res/drawable-xhdpi/banner.png`, `MainActivity.kt`, `scripts/verify_tv_resources.py` | Проверить crash recovery и фактические метрики на TV Box |
| 13. Performance | Определены пять source-level hotspots и меры; FPS≥50/JANK<10 не заявляются без измерения | `docs/TV_PERFORMANCE.md`, `MainActivity.kt` | Измерить удержание RIGHT на TV Box; selected-card blur включён по текущему ТЗ |
| 14. Docs/tests/evidence | Документация и Compose instrumentation tests добавлены; список требований ведётся здесь | `docs/NAVIGATION.md`, `docs/TV_PERFORMANCE.md`, `docs/IMPLEMENTATION_STATUS.md`, `app/src/androidTest` | Выполнить разрешённую Debug проверку, получить SHA APK/keystore и проверить на TV Box |

## Selected-card glass addendum

`CARD_GLASS_BLUR_SELECTED=true` по текущему ТЗ пользователя. FPS/JANK на целевом устройстве ещё не измерены; исходники не являются доказательством производительности.

## Build note

GitHub Actions run **#66** был автоматически запущен изменением workflow-файла (не ручной командой пользователя) на старом commit `2e1c699`. Он завершился ошибкой компиляции: результат `requestFocus()` был использован как Boolean, хотя API возвращает Unit. Исправление внесено: safe wrapper теперь возвращает `true` только после успешного вызова внутри `runCatching`. Этот старый запуск не проверяет текущий HEAD; повторная сборка не запускалась.

**Последние изменения по замечаниям пользователя:**
- `f8d2da0` — удалён дополнительный нарисованный знак/название из верхнего левого угла рабочего стола; меню центрировано.
- `4efb0ca` — после Welcome начальный фокус ставится на `nav_0` («Главная»); стрелки и OK переключают/показывают раздел, не переводя фокус вниз; контент получает фокус только по явному ↓.
- `3d31b14`, `8d87150`, `9e1bd77` — обновлены Compose focus tests, добавлена регрессия: загрузка квартир не должна снимать фокус с `nav_0`.
- `edd5f80` — карта навигации обновлена.
- `9751480` — `create_blur.py` больше не закрашивает логотип на оригинальном фото; фон и логотип сохраняются, blur строится с оригинала.
- `6cbc5aa` — загрузка каталога квартир больше не переводит фокус с верхнего меню на карточку; прокрутка ряда готовится без смены фокуса.
- `9e1bd77` — добавлен отдельный тест на сохранение начального фокуса меню после загрузки квартир.
- `6cbc5aa` — асинхронная загрузка каталога теперь только подготавливает прокрутку и не вызывает `requestFocus()`.
- `9f6cae6` — статический валидатор проверяет, что второй логотип не рисуется поверх фона и что скрипт не закрашивает логотип в исходном фото.
- `c1af693`, `3821812` — согласованы с валидатором и уточнены сообщения скрипта о сохранении встроенного логотипа.
- `1cb44ec` — исправлена точная проверка валидатора для комментария о сохранении встроенного логотипа.
- `30f030f` — исправлены переносы строк в карте навигации.

Статическая проверка исходников через GitHub прошла по 12 контрольным условиям: отсутствие второго логотипа, сохранение оригинального фонового логотипа, стартовый фокус меню, отсутствие перехвата фокуса при загрузке квартир, переход в контент только по ↓, обновлённые тесты/документация и Debug-only настройки. Это не заменяет запуск `verify_tv_resources.py`, компиляцию и instrumentation tests. Они не запускались; физическая проверка TV Box не выполнена.

**Текущий вывод:** исходники продолжают изменяться; Debug APK не подтверждён; runtime-проверка на Android TV Box не выполнена. Никакой пункт не объявляется полностью готовым до получения соответствующего доказательства.


## Текущий список нового ТЗ Android TV (10 пунктов)

Дата фиксации: 2026-12-23. Выбран вариант Details A: фото слева, информация справа. Никакая сборка не запускалась.

| Пункт | Статус исходников | Что внесено / что осталось проверить |
|---|---|---|
| 1. PERFORMANCE P0 | Частично внесено; на устройстве не проверено | Обновлён focus tween до 150ms, карточные изображения запрашиваются 448×196 RGB_565, детали 800×600 RGB_565, debug HUD имеет sampling 1Hz. Perfetto/gfxinfo trace, фактические FPS/JANK и memory профилирование на TV Box ещё не выполнены. |
| 2. FROSTED GLASS | Частично внесено | CARD_GLASS_BLUR_SELECTED=true; карточки квартир, сервисы, погода, кабинет и детали используют backdrop. Blur radius token 24; генератор масштабирует радиус 0.75 для 960×540 preblur → 1280×720 design canvas, панели используют 10% tint. Требуется проверить визуальный crop/scale, прозрачность и отсутствие артефактов. |
| 3. Focus noise flash | Исходники имеют стабильный общий кэш; не проверено на TV Box | Backdrop/noise caches не зависят от focused state; проверить отсутствие flash на реальном фокусе услуг. |
| 4. TYPOGRAPHY | Внесено в исходники | Основной Compose font family — Playfair Display, убраны ссылки на Manrope, lnum добавлен в Material typography. Проверить на экране и убедиться, что шрифт/числа применены ко всем явно заданным TextStyle. |
| 5. HERO | Внесено в исходники | Удалён отдельный hero container/gradient; строка изменена на «Ваш следующий / адрес / в Узбекистане», размер 40/48sp, divider 48×2dp, subtitle обновлён. Требуется визуальная проверка выравнивания относительно первой карточки и фактической высоты. |
| 6. MENU | Исходный код проверен частично | В исходном меню не обнаружены две отдельные вертикальные glowing lines; визуальная проверка остаётся. |
| 7. FOCUS | Частично внесено | Tween 150ms для scale 1.05 только через graphicsLayer; zIndex focused=1, glow #B9C6D8 alpha 0.75, 16dp blur inset, ARGB_8888 prerendered bitmap/CLEAR interior; focus pill и focused-menu fill удалены, фото Details клипается до glow; service grid clip=false. Нужно подтвердить 16dp внешний glow, отсутствие stroke/fill/elevation и clipping на TV Box. |
| 8. DETAILS | Выбран A, код уже в A-подобной компоновке | Фото слева, панель информации справа, opaque screen; info panel реализует D-pad scroll на 220dp, Up на верхней границе и Left возвращают к фото. Добавлены тесты геометрии A и D-pad scroll; tests пока не запускались. Проверить clipping, overlap, сохранение фокуса/позиции. |
| 9. CAROUSEL | Частично внесено | LazyRow сохраняет start/end contentPadding 46dp; focus scroll использует scrollToItem(index). Добавлены тесты видимости первой карточки в viewport и сохранения padding item 0; тест возврата с Details уже есть. Compose tests пока не запускались. |
| 10. DONE / APK | Не выполнено | VersionCode берётся из GitHub run number, R8 и non-debuggable Debug build settings уже заданы. После завершения исходников и разрешённых проверок нужен новый Debug APK; сборка пока не запускалась. |

**Текущая доказательная граница:** изменения исходников подтверждены commit SHA в GitHub; compile, static script run, instrumentation tests, APK artifact и TV Box screenshots ещё не получены. Нельзя объявлять эти пункты runtime-ready.
