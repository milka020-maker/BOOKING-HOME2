# BOOKING HOME PREMIUM — технический журнал проекта

> Журнал состояния и договорённостей. Это не дословная копия всех чатов: здесь фиксируются решения, изменения, доказательства, ограничения и следующие действия. Новые записи добавлять по мере проверок; не переписывать историю задним числом.

## 1. Проект и репозиторий

- Название: **BOOKING HOME PREMIUM**
- GitHub: https://github.com/amelikhalilova-ux/BOOKING-HOME2
- Рабочая ветка: `foundation/booking-home-platform`
- Default branch: `main`
- Репозиторий ранее проверен через GitHub API как **Private**; не менять visibility без отдельного указания.
- Целевой результат: iOS-приложение и IPA. **APK/Android для Premium не нужен.**
- Не смешивать с отдельным проектом AMICON ARCADE и ранее существовавшим Booking Home Ultra.

## 2. Строгие правила разработки

1. До изменений изучить актуальный репозиторий, архитектуру, файлы и историю коммитов.
2. Соблюдать утверждённое ТЗ и предыдущие решения; не менять цели, дизайн и функции самовольно.
3. Реализовывать полноценные функции, не подменять их DEMO/имитацией без явного обозначения.
4. Использовать согласованные брендовые материалы, логотип, фото квартир и дизайн-референс.
5. Сохранять премиальный стиль, корректные шрифты, прозрачность панелей, адаптивность и удобство.
6. Диагностика должна фиксировать пользовательские действия, ошибки, технический контекст и результаты операций; отдельный экран «Посмотреть отчёт» и автоматическая отправка отчётов — согласованные требования.
7. После каждого этапа проверять реальный результат и вести статусы: выполнено / незавершено / заблокировано.
8. Не ставить отметку «готово» без доказательства (фактический код, тест, анализ, коммит или успешная операция).
9. **Не запускать сборку IPA без отдельного согласия пользователя.** Не запускать промежуточные сборки.
10. Не публиковать, не развёртывать сервер, не делать merge/PR и не удалять данные/рабочую версию без разрешения.
11. Не просить пользователя повторно присылать файлы, которые уже доступны в подключённом GitHub; сначала получать их напрямую из репозитория и изучать историю.
12. При ошибках искать и исправлять причину; сообщать только о фактически выполненных действиях. Не обещать фоновую работу.
13. Сначала завершить реализацию и проверки по согласованному этапу, затем обсуждать сборку.

## 3. Разрешённый scope

- Текущий scope: **Guest only**.
- Owner не изменять до отдельного актуального разрешения пользователя (в контексте проекта упоминается код `0852` для Owner-глобальных изменений; не считать его автоматически предоставленным).
- Не расширять scope по собственной инициативе.

## 4. Guest — согласованные требования и дизайн

### Визуальный стиль
- Одобренный референс — набор из 8 iPhone-экранов: главная/каталог, детали квартиры, календарь и услуги бронирования, детали услуги, кабинет владельца, отзывы, погода Бухары, диагностический отчёт и брендовый footer.
- Требуется близкое соответствие референсу по композиции, отступам, цветам, типографике, теням, иконкам и навигации.
- Направление — премиальный Apple/iOS visual language, Liquid Glass; избегать Android-вида, плоских неподходящих иконок, зелёного выделения и жёстких прямоугольных рамок.
- В настройках темы должны быть ровно: Dark / Light / As on device.

### Фоновые изображения
- Фотографический фон только на Home и Weather.
- Welcome использует отдельное welcome-изображение.
- Остальные Guest-разделы — сплошной тёмно-серый фон без фотографии.
- Weather должен показывать содержание прямо поверх погодного фона, без дополнительной фото-карточки/панели.
- Weather-экран уже оценивался пользователем как хороший; без новых указаний не менять его композицию, кроме согласованных акцентов/размера/тени текста и погодных иконок ☀️ 🌧️ 🌦️ ☁️.

### Главная / навигация / карточки
- Сохранять видимый фон Бухары.
- Четыре карточки квартир должны быть ближе к нижней навигационной капсуле, не перекрывать фон и навигацию.
- Допускается мягкое свечение/градиент края карточки, но не жёсткая рамка.
- Нижняя навигация и иконки — объёмный iOS 27 / Liquid Glass стиль с сохранением согласованных цветов.
- В hero-блоке: учитывать Dynamic Island; логотип сверху; погода между логотипом и заголовком, ниже под аркой; заголовок «Добро пожаловать / в город Бухара» выше градиентного разделителя; подзаголовок «Комфортные апартаменты для вашего отдыха» одной строкой ниже divider. Не добавлять чёрный фон текста или золотую полосу без указания пользователя; размеры шрифтов не менять при позиционировании.

### Квартиры / галерея
- Есть фото для 4 квартир (пользователь ранее указывал 12 фото), portrait-фото допустимы.
- Тап по фото открывает полноэкранную галерею с масштабированием и листанием фото конкретной квартиры.
- Свайп вниз закрывает галерею.
- Кнопка назад должна выглядеть как Apple arrow, не как знак вопроса.
- Рейтинг/звёзды сохранять — пользователь отмечал, что они нужны дальше.
- Карточка автомобиля должна показывать фото машины целиком; ранее отмечалось, что изображение было обрезано.

## 5. Guest — функциональные требования

- Полноценный каталог и карточки квартир, детали, фотогалерея.
- Реальное бронирование с календарём и проверкой доступности дат.
- Дополнительные услуги: водитель, гид, продукты и другие согласованные опции.
- Полноценная ценовая логика, согласование/показ итоговой стоимости и оплата.
- Отзывы, чат/поддержка и кабинет согласно утверждённому ТЗ.
- Диагностика: действия, ошибки, технический контекст, результаты; отдельный «Посмотреть отчёт»; автоматическая отправка диагностических отчётов на почту.
- Не считать серверную заготовку, локальную DEMO-запись или placeholder завершённой рабочей функцией.

## 6. Owner — зафиксировано, но не в текущем scope

- Владелец не должен одобрять бронирование: гость бронирует и оплачивает по установленной цене; Owner видит уже оплаченную бронь и исполняет заказ/дополнительные услуги.
- Food extras agent: гость вводит товары свободным текстом; система ищет/оценивает цены (Opto Go предпочтителен, интернет-оценка допустима при отсутствии); markup 30%; гостю показывается доступность и единая сумма, без цены по позициям, источников и markup; Owner после полной оплаты видит позиции, количество, закупочную цену, источник, subtotal, 30% и итог гостя.
- Эти пункты не разрешают изменять Owner без актуального согласия.

## 7. История проверок и фактические результаты

### 2026-12-28 — файл main.dart от друга
- Присланный файл был доступен локально: `/mnt/data/main.dart`.
- Размер: 307,639 bytes; 6,369 строк; SHA-256: `7c195413ea4cb53a0669faa97944f8ce7f62eb53252b87bac424d1698d2a67c3`.
- Содержимое строк сравнивалось блоками с `lib/main.dart` в ветке `foundation/booking-home-platform`; все проверенные блоки совпали.
- Вывод на тот момент: файл совпадает с содержимым текущей ветки; возможная разница Git blob/length объясняется Unicode UTF-16 vs Python code points и завершающим newline. Не утверждать, что код скомпилирован.
- Flutter и Dart SDK в среде тогда не обнаружены; `flutter analyze`, компиляция и полноценная проверка Dart-компилятором не выполнены.
- Выполнена только частичная структурная проверка: баланс скобок/структуры; она не заменяет Dart Analyzer.
- В GitHub в рамках этой проверки изменений не делалось, IPA не собиралась.

### Изменения, которые друг сообщил, но пока не подтверждены отдельной проверкой
1. Уменьшены иконки меню (в коде ранее не было требуемого `iconSize`).
2. Логотип стал белым.
3. В новых DEMO-бронированиях даты отображаются как `29.12.2026`; старые брони не меняются; убраны пустые «Услуг».
4. Фото водителя заполняет рамку.
5. Заголовок погоды заменён с «Погода в Бухара» на «Погода · Бухара».
- Друг сообщил, что Flutter у него не запускался, код не собран и не проверен.
- Эти 5 пунктов должны быть проверены по GitHub diff/истории и текущему коду; пока не отмечать как подтверждённые.

## 8. Отдельные события GitHub из предыдущего контекста

- В диалоге «Начало работы над приложением (21)» упоминалась замена `_ReferenceGlassBottomNav` на `CNTabBar`, коммит `46620f36516e90f721b4ed0bda15b2227337cafe`.
- Упоминался тестовый фикс в коммите `11118aea0c15e8b2b62c2c61d974ee9c317685f0`.
- В прежнем сообщении указывались 34 успешных теста и 1 упавший; повторный прогон после фикса не подтверждён. Сверять эти SHA и результаты с GitHub перед использованием как текущего статуса.

## 9. Следующие действия

1. Получить актуальный commit/head ветки `foundation/booking-home-platform` и историю файлов из GitHub.
2. Сверить пять заявленных другом изменений с diff и исходником; составить отчёт с файлами/строками и подтверждениями.
3. Проверить возможность настоящего запуска Flutter/Dart (SDK/CI) без IPA build; если запуск невозможен, точно сообщить блокер и не выдавать структурный scan за компиляцию.
4. Провести доступные статические проверки и тесты, затем зафиксировать результаты в журнале.
5. Не запускать IPA, не изменять Owner и не публиковать без отдельного разрешения.

## 10. Формат новых записей

Каждая запись должна включать:
- дату/время;
- ветку и commit SHA;
- задачу и точные файлы;
- изменения;
- команды/проверки, реально выполненные;
- результат и доказательство (логи, тесты, diff, ссылки);
- статус: DONE / PARTIAL / BLOCKED;
- что осталось и кто должен разрешить следующий шаг.


## 11. Текущая сессия после кода 0852 — 2026-12-28

### Разрешение и область
- Пользователь предоставил код 0852; глобальная работа над Owner снова разрешена: экраны, функции, бизнес-логика, данные и исправление ошибок.
- Guest в этой сессии не изменялся.
- IPA/APK, подпись, публикация, deploy, применение миграций, merge и удаление данных не запускались.

### Подтверждённые изменения Owner
- В карточках заказов продуктов отображаются реальные данные связанного оплаченного бронирования: апартаменты, даты проживания и число гостей.
- Статус заказа берётся из сохранённого поля backend, а не подставляется постоянной надписью «К исполнению». Добавлены русские подписи для известных состояний и тест.
- События Owner Dashboard теперь читаются из `reservation_events` для оплаченных бронирований. Ошибка загрузки журнала изолирована и записывается в диагностику, не ломая загрузку остальных данных кабинета.
- Добавлена отдельная страница «История событий»: поиск по типу события, сообщению, апартаментам и ID бронирования; карточка показывает время, сообщение и контекст брони.
- Кнопки «Все события» и колокольчик Owner Dashboard открывают этот журнал.
- Backend-запрос ограничивает выборку последними 100 событиями по максимум 200 последним оплаченным бронированиям; это не безлимитная архивная выгрузка.
- Offline-состояние журнала не подменяется демонстрационными событиями.

### Git / CI доказательства
- Ветка: `foundation/booking-home-platform`.
- Коммиты: `73953a190fff862da7ed9eb1ec09587311f0742b` (контекст и статус заказов), `59e8887862468c232f7cd6610fed30cf7a55834a` (тест статусов), `6a7de4359c53cb638892c095ef607a12103db230` (серверный журнал событий и поиск).
- Последний комплексный прогон: [Foundation validation #100](https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52351230645) — success.
- Flutter analyze прошёл; Flutter unit/widget suite: 38 тестов успешно; SQL syntax parsing всех миграций успешно; Deno type-check четырёх Edge Functions успешно; domain package: 5 тестов успешно и analyze без замечаний; ports package analyze без замечаний.
- Проверка выполнялась без IPA/APK packaging.

### Текущие блокеры — не отмечать готовыми
- В доступном подключении Supabase список проектов пуст. В Owner IPA workflow на момент сборки отсутствовали `SUPABASE_URL` и `SUPABASE_ANON_KEY`; приложение собиралось в DEMO/offline-режиме. Реальные RLS, данные, Storage, realtime и операции Owner не проверены.
- Миграции Supabase остаются исходниками в GitHub; ни одна удалённая БД не изменялась и цепочка не проигрывалась в изолированной PostgreSQL.
- Реальный Click/Payme payment callback, идемпотентная обработка возвратов, автоматическая диспетчеризация owner notification outbox и push-доставка остаются не реализованы/не проверены.
- Официальный Opto Go partner API/доступ не подтверждён; публичные оценки не являются подтверждением остатка или точной цены.
- Точная визуальная приёмка Owner на iPhone/iPad и сравнение с утверждённым мастер-референсом не выполнены.
- Owner IPA после коммитов `73953a1`, `59e8887`, `6a7de43` не запускалась; сборка запрещена до завершения согласованных работ и отдельного разрешения.


## 12. Owner wide-navigation validation correction — 2026-12-28

- Исходный Owner wide-nav test ожидал `CNTabBar`, хотя фактическая согласованная реализация широкого интерфейса — вертикальная `LiquidGlassContainer`; дизайн приложения не менялся.
- Тест исправлен: проверяет отсутствие `CNTabBar`, наличие `LiquidGlassContainer` и зелёный цвет выбранной иконки Owner.
- Последовательно устранены две ошибки самого теста: отсутствующий импорт `CupertinoIcons` и использование `tester.widget` при нескольких совпадающих иконках; текущая проверка использует `find.byWidgetPredicate`.
- Коммиты тестовой коррекции: `4265b4c2e1abed13fca2cc42ff2c02cfa3008af7`, `dd05cbec4ba36731baf085f6b21943014717f132`, `fd3076b7d0ea9b7613a939cd7800675eb72ad851`. Код приложения в этих трёх коммитах не менялся.
- Комплексная проверка на предыдущем тестовом коммите прошла: [run 52352059669](https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52352059669) — success.
- На commit `fd3076b7d0ea9b7613a939cd7800675eb72ad851`:
  - Owner-specific run [52352492657](https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52352492657) — success; Flutter analyze, общий suite (38 tests) и отдельная проверка Owner role (3 tests) прошли.
  - Full foundation run [52352492651](https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52352492651) — success; 38 Flutter tests, SQL syntax, Deno type-check, domain (5 tests) и ports analyze прошли.
- Owner wide-navigation validation подтверждена обоими актуальными CI-прогонами.
- IPA/APK build, deploy, merge и live database changes не выполнялись.


---

## 2026-12-28 — Supabase server completion pass

Project: `booking-home-premium` (`qgzgihycyvqgltnbfyte`), region `eu-west-2`.

### Applied database migrations
- `202612280003_harden_public_function_grants_and_extension_schema`
- `202612280004_expire_pending_payment_reservations`
- `202612280005_add_provider_payment_attempts_and_refund_rpc`
- `202612280006_optimize_rls_auth_initplans_and_payment_lock`

### Server functions
Active Edge Functions:
- `booking-home-price-agent` — version 1
- `yandex-weather` — version 1
- `send-diagnostic-report` — version 1
- `booking-home-payments` — version 3; `verify_jwt=false` because it performs its own authorization:
  - app checkout creation validates the Supabase user session;
  - Click callbacks validate the SHOP API MD5 signature;
  - Payme callbacks validate Merchant API HTTP Basic credentials.

### Payment implementation
- Click SHOP API Prepare/Complete.
- Payme Merchant API: CheckPerformTransaction, CreateTransaction, PerformTransaction, CancelTransaction, CheckTransaction, GetStatement.
- Checkout URLs are built from the server-side reservation total.
- Payment attempts are stored in `booking_payment_attempts`, protected by RLS and table grants (service-role only).
- Server-only `confirm_booking_payment` and `cancel_booking_payment` RPCs perform payment state transitions.
- A partial unique index prevents concurrent pending payment attempts for one reservation.
- App return/redirect is never treated as payment proof.

### Security and performance
- Revoked public/anon/authenticated execution of trigger-only `rls_auto_enable()`.
- Restricted `guest_can_review_apartment()` to authenticated users.
- Moved `btree_gist` into the `extensions` schema.
- RLS auth-initplan warnings were cleared by using scalar subqueries around `auth.uid()` in applicable policies.
- Supabase Performance Advisor returned no warning-level findings.
- Remaining Security Advisor warnings are deliberate:
  - authenticated execution of SECURITY DEFINER RPCs that validate caller identity/ownership/role and are required by the app;
  - anon access to the availability-only guest calendar RPC, which exposes date ranges but no guest identity or booking details;
  - server-only tables have RLS enabled with no client policies by design.

### Automated expiry
- Cron job `booking-home-expire-unpaid-reservations` is active every 5 minutes.
- Expiry covers both `demo_unpaid` and `pending` reservations.

### Still requires merchant/provider configuration and end-to-end tests
Configure Edge Function secrets in Supabase Dashboard:
- Click: `CLICK_MERCHANT_ID`, `CLICK_SERVICE_ID`, `CLICK_SECRET_KEY`
- Payme: `PAYME_MERCHANT_ID`, `PAYME_MERCHANT_KEY`, optional `PAYME_ACCOUNT_FIELD=reservation_id`
- Weather: `YANDEX_WEATHER_API_KEY`
- Diagnostic email: `RESEND_API_KEY`, `BOOKING_HOME_REPORT_FROM`

Configure GitHub Actions secrets for the scheduled competitor monitor:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `BOOKING_HOME_MARKET_MONITOR_SECRET`

The server functions and SQL were deployed; live payment, weather, email, scheduled market monitor, and guest/owner account flows still require their external secrets/accounts and provider-side test callbacks. No IPA build was started.

- Follow-up payment protocol correction: `booking_payment_attempts.merchant_created_at` is stored separately from Payme's provider timestamp so Payme CreateTransaction, CheckTransaction, and GetStatement return the correct merchant-side create_time. Stale provider transaction creation timestamps are rejected.
- Latest payment Edge Function deployment: `booking-home-payments` version 4.
- Additional migration: `202612280007_add_merchant_payment_creation_timestamp`.


## 2026-12-30 — Owner visual consistency, stage 6

- Пользователь повторно разрешил Owner-разработку кодом `0852`.
- Scope: только этап 6 исходного списка Owner — единый стиль карточек, полей и кнопок; Guest-код и серверная логика не менялись.
- В `lib/main.dart` добавлен отдельный `OwnerGlassCard`, использующий нативный `LiquidGlassContainer` и общий Guest accent.
- В восьми местах Owner-экранов существующие `LiquidGlassCard` заменены на `OwnerGlassCard`; содержимое карточек, действия, callbacks и данные сохранены.
- Для Owner-карточек нормализованы радиус (20 px), прозрачность материала и отсутствие жёстких рамок/теней; исходные размеры содержимого и отступы вызывающих экранов сохранены.
- Поля ввода и Material Filled/Outlined buttons уже используют общие `InputDecorationTheme`, `FilledButtonThemeData` и `OutlinedButtonThemeData` приложения; эти общие настройки не менялись, чтобы не затронуть Guest.
- Native Cupertino controls сохранены; действия с glass-обёртками не заменялись на имитации.
- Git commit: `efdd432581b024da818b755f1d00b2864e088009`.
- После записи файл `lib/main.dart` повторно получен из GitHub; SHA blob: `86cdfd390d62f221caf804053503553a6f68d544`. Проверено: определение `OwnerGlassCard` присутствует один раз, восемь применений в Owner-блоке, старых `LiquidGlassCard` в Owner-блоке не осталось.
- Flutter analyze, тесты, iPhone runtime и визуальное сравнение не запускались; IPA build, GitHub Actions, deploy, merge и live DB changes не выполнялись.
- Статус этапа 6: реализация карточек в коде сохранена и проверена по GitHub; для полей и кнопок использованы уже существующие общие темы приложения. Отдельная runtime/визуальная проверка остаётся в списке проверки на iPhone.


## 2026-12-30 — Owner full-screen audit and corrections, stage 7

- Пользователь подтвердил продолжение Owner-разработки кодом `0852`.
- Выполнен исходный аудит Owner-маршрутов и связанных экранов: главный кабинет, отзывы, журнал событий, заказы продуктов, каталог апартаментов, чат бронирования, очередь бронирований, календарь доступности, услуги, мониторинг рынка, профиль/настройки, отчёты и диагностика.
- Исправлена небезопасная обработка рейтинга в `OwnerReviewsPage`: среднее считается только по конечным числовым оценкам в диапазоне 0–5; отдельная оценка карточки безопасно преобразуется и ограничивается диапазоном 0–5. Некорректное значение сервера больше не вызывает прямое приведение `as num` в расчёте среднего.
- В `MarketMonitorPage` две карточки источников и наблюдений переведены на общий `OwnerGlassCard` этапа 6; в этом Owner-экране старых `LiquidGlassCard` больше нет.
- Для мониторинга рынка добавлена запись успешного количества источников/наблюдений и ошибок загрузки в integration log.
- Длинная HTTPS-ссылка источника в мониторинге рынка стала выделяемой и ограниченной двумя строками, чтобы не растягивать карточку.
- Быстрые действия главного кабинета адаптированы для узких экранов: при ширине менее 360 logical px увеличена высота плиток через изменение aspect ratio с 3.15 на 2.55; на остальных экранах сохранено прежнее соотношение.
- Проверено по актуальному файлу GitHub: все перечисленные Owner-экраны имеют действующие переходы из кабинета; в основных Owner-каталогах, отзывах, событиях, продуктах, квартирах, бронированиях, услугах и мониторинге старые карточки `LiquidGlassCard` не остались. Настройки/профиль используют общие с Guest компоненты и не переписывались, чтобы не затронуть Guest.
- Финальная проверка GitHub-файла: `lib/main.dart` blob SHA `21e6f6386057dd4d6632501e16b7b309caad7775`. Подтверждены безопасный разбор рейтинга, две OwnerGlassCard в MarketMonitorPage, integration logging, selectable URL и адаптивный aspect ratio.
- Изменения кода зафиксированы коммитами:
  - `5ee9d5091e3b2fde02baadec424121833234e91e` — аудит и исправления отзывов/мониторинга.
  - `10a3ae6531dd1f58772a35d8bfa691e17dac2f3f` — адаптация быстрых действий на узком iPhone.
  - `54875b707d6c747686f4d03bef0253fd46da0626` — журналирование мониторинга и отображение длинных ссылок.
- Не запускались Flutter analyze, тесты, IPA build, GitHub Actions, визуальный runtime на iPhone, deploy, merge или live DB changes. Эти проверки остаются отдельными и не смешиваются с отметкой о внесённых изменениях.
- Статус этапа 7: аудит исходного кода перечисленных Owner-экранов и указанные исправления сохранены в GitHub; этап разработки отмечен выполненным. Проверка на реальном iPhone проводится отдельно.
