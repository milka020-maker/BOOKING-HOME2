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


## 2026-12-29 — Owner paid grocery fulfillment + realtime event scope

- Work branch: `work/owner-paid-event-realtime-filter`, based on `foundation/booking-home-platform` commit `cb362c01b3c60aa7ef5de91fde1e61bacf71bbd6`.
- Owner realtime dashboard now accepts notifications only when the event belongs to a reservation ID currently loaded by the Owner paid-reservation query; added a pure helper and unit-test cases for paid, unrelated/unpaid, missing reservation, and missing event ID.
- Added `fulfillment_status` (`pending / preparing / completed`) separate from guest quote/payment state. Owner Grocery Orders now exposes “Начать выполнение” and “Отметить выполненным”; changes call a server RPC that validates authenticated owner/admin role, apartment ownership, and paid reservation, updates fulfillment timestamps, and writes a reservation event.
- Added migration `202612290006_owner_grocery_fulfillment_status.sql`, backend RPC wrapper, UI state labels/actions, and Owner dashboard test coverage.
- Verified current GitHub files by re-fetch after writes; the helper, RPC call, migration fields/guards, and test additions are present.
- PostgreSQL function/schema validation was performed on isolated Neon branch `atomic-rpc-compatibility-test` (`br-dark-term-bgpvychj`) after adding missing baseline columns to its shim schema. Migration DDL/RPC creation succeeded; test fixture confirmed owner update `pending → preparing → completed`, owner RPC listing includes the paid order and fulfillment state, updated timestamp, and audit event insertion. This is an isolated shim test, **not production Supabase verification** and not a full RLS/Auth integration test.
- Flutter/Dart analyzer and unit suite have not been run in this session; no IPA build, production migration, deploy, merge, or PR creation performed.
- Status: **PARTIAL** — Owner order fulfillment progress now has an implemented source path and isolated SQL proof; app-level tests/analysis, full schema migration-chain validation, real Supabase owner session/RLS, and end-to-end Owner verification remain open.

- Diagnostics UI copy corrected: automatic email is now accurately described as consent-gated, authenticated, mail-provider configured, and capped at once per 24 hours; manual send/share remains the fallback. No automatic delivery policy or email destination changed.


## 2026-12-29 — Guest + Owner combined working branch

- Combined the existing Guest atomic reservation/service change from draft PR #13 with the Owner paid-order fulfillment and realtime-notification changes on `work/booking-home-premium-combined-pass`.
- This integration branch is based on the verified Owner work branch and now contains both migrations in timestamp order: `202612290005_guest_atomic_reservation_services.sql` and `202612290006_owner_grocery_fulfillment_status.sql`.
- Re-fetched GitHub files and verified Guest atomic RPC invocation, Owner fulfillment actions, realtime paid-reservation filter, backend methods, migrations, and tests are all present. Compare with `foundation/booking-home-platform`: 14 commits ahead, 0 behind; 6 changed files.
- Hardened fulfillment transitions to allow only `pending → preparing → completed` (same-state request is idempotent); invalid/reverse transition rejected in isolated Neon test branch. SQL test confirmed valid sequence and final completed state.
- No PR opened/retargeted, merge, production database migration, deploy, Flutter test run, or IPA build performed.
- Status: **PARTIAL** — Guest/Owner code paths are combined and isolated SQL proof improved; Flutter analyzer/tests, full migration-chain application on a schema matching production, live Supabase auth/RLS, runtime UI, and remaining project requirements still need audit and validation.

- Owner product order card now shows the persisted markup percentage explicitly (normally 30%) alongside the markup amount, procurement subtotal, and guest total; this is display-only and does not change pricing math.

- Added a readable Owner journal label for `grocery_fulfillment_status_changed` and a corresponding unit test so newly recorded fulfillment updates are not shown as raw database event keys.

- During source audit, corrected a misplaced `@override` annotation on the Owner grocery fulfillment action method before validation; the annotation now remains on the widget `build` method only.

- Tightened `owner_list_grocery_orders` to require an authenticated `owner/admin` profile in addition to paid reservation and apartment ownership. Isolated Neon shim verified an owner sees the test order while the same UID downgraded to guest sees zero rows; role restored after the check.

- Owner grocery fulfillment buttons now use per-order in-flight state and show an activity indicator, preventing repeated taps while the RPC is pending; failures retain the order ID in the diagnostic event.


## 2026-12-29 — Combined Guest + Owner validation result

- Draft PR #14: https://github.com/amelikhalilova-ux/BOOKING-HOME2/pull/14
- GitHub Actions validation run #735: **SUCCESS** at tested head `7c9c1f6303a8681a25432b463e8251207f160528`.
- Passed Flutter static analysis, Flutter unit/widget tests, PostgreSQL migration syntax validation, Deno type-check for the four configured Supabase Edge Functions, and Dart domain/ports package analysis/tests.
- Run did not create an IPA or deploy anything. It validates the current combined source/test/migration set; it does not prove production Supabase Auth/RLS or live app behavior on iPhone/iPad.
- Remaining: production-equivalent full migration-chain application, live Supabase owner session/RLS and end-to-end booking/product fulfillment, iPhone/iPad visual QA against the approved reference, final Owner/Guest workflow verification, and later user-approved merge/production migration/IPA build. Payment integration remains deferred as previously agreed.
- Status: **CODE + CI VALIDATION PASSED; RELEASE/PRODUCTION VALIDATION NOT COMPLETE**.

- Additional Guest atomic RPC compatibility test: applied migration 202612290005 on isolated Neon shim branch, called the actual `guest_create_reservation_with_services` wrapper, and verified reservation creation plus service insertion (one wrapper-created service row, then a separate direct RPC test row). An invalid service raised `Service unavailable`; transaction rollback left reservation count unchanged at 6 and `rollback_residue=0`. This is shim validation, not production Supabase behavior.

- Neon compatibility branch privilege catalog check: `anon` cannot execute either Owner list/update RPC; `authenticated` has EXECUTE on both. This validates grants only; a real Supabase JWT/RLS session was not tested.

- Follow-up separated read after the Guest RPC confirmed the wrapper-created reservation `98441a58-b538-435e-b630-ec760934d915` persisted exactly one selected `Test breakfast` service row (one booking + one service), avoiding reliance on a same-statement CTE count.

- Actions #735 detailed log confirms Flutter analyzer clean, 43 Flutter tests passed, all 34 SQL migrations parsed, 4 Supabase Edge Functions passed Deno checks, domain package analyzer clean with 5 tests passed, and ports package analyzer clean. Full job conclusion is SUCCESS.


## 2026-12-29 — Latest combined Guest + Owner CI verification

- Working branch: `work/booking-home-premium-combined-pass`; latest tested code commit: `ed69241d0d8d0dfb37537f137339a85bc6ede4a6`.
- GitHub Actions run #741: **SUCCESS** — https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52527228967
- Job `Flutter analyze and widget tests (no APK)` completed all steps successfully: Flutter analysis, Flutter unit/widget tests, PostgreSQL migration SQL syntax parsing, Deno type-check of four Supabase Edge Functions, domain package analysis/tests, and ports package analysis.
- Latest Owner UI fix validated: terminal `completed` fulfillment orders no longer show an enabled “Начать выполнение” action; pending/preparing/completed/unknown state behavior is covered by tests.
- Run #741 validates source/tests/migration syntax only. It does not establish production Supabase Auth/RLS, real backend operations, full production-equivalent migration chain, or iPhone/iPad visual/runtime acceptance.
- Draft PR #14 remains open and unmerged. No production migration, deployment, merge, or IPA build performed.
- Status: **LATEST CODE + CI PASS; LIVE BACKEND / DEVICE QA / RELEASE REMAIN OPEN**.


## 2026-12-29 — Guest booking calendar consistency fix (CI pending)

- Source audit found the Guest date picker allowed selecting a stay longer than 30 nights even though the server RPC correctly rejects it. Added a client-side 30-night limit: over-limit checkout dates are disabled in the calendar and show a clear message if attempted. Server-side validation remains authoritative.
- Source audit also found the calendar disabled same-day check-in because it compared midnight date values to the current time. Backend policy explicitly allows check-in today, so the date picker now compares calendar dates and permits today while still rejecting past dates.
- Added unit coverage for 1-night, exactly 30-night, 31-night, zero/negative range, and same-day/past/future date selectability.
- Files changed: `lib/main.dart`, `test/owner_dashboard_test.dart`. Verified via GitHub fetch that both helper/UI changes and tests exist on `work/booking-home-premium-combined-pass`.
- Latest branch head: `1a43e2e5b0d0b8ecbe60cce290b95d33c4f68afe`. Earlier Actions #743 started on prior head `e98a1c70aa7ff25f9061036fdaf44138c7621326` and was cancelled during setup; no CI result is available for the latest head yet. No local Flutter runtime available through GitHub connector, so these newly added tests are not yet executed.
- No IPA build, merge, deployment, or production migration performed.
- Status: **FIX IMPLEMENTED + TESTS ADDED; CI VERIFICATION PENDING**.


## 2026-12-29 — Guest calendar fix CI confirmation + PR audit

- GitHub Actions run #745: **SUCCESS** — https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52531266645
- Verified job steps completed successfully: checkout, Flutter setup/dependency resolution, static analysis, unit/widget tests, PostgreSQL migration syntax validation, Deno type-check for configured Edge Functions, domain package analysis/tests, ports package analysis.
- Run #745 validates latest PR head `68e73e6dc567c6969e5713bb1ba0315b4da8c6fc`, which includes the Guest calendar date-selection and 30-night limit source/test changes plus documentation update.
- Updated draft PR #14 body to reflect the latest CI success and clearly state remaining limits: no production Supabase Auth/RLS validation, no full production-equivalent migration-chain test, no live end-to-end booking/order fulfillment, and no iPhone/iPad visual QA.
- PR #14 remains open, draft, and unmerged. No IPA build, production migration, Edge Function deployment, or release performed.
- Status: **LATEST CI PASS; SOURCE AUDIT AND LIVE/DEVICE VALIDATION STILL IN PROGRESS**.


## 2026-12-29 — Product price agent exact-order + atomic totals correction

- Guest checkout already creates a distinct `reservation_grocery_orders` row before invoking the shopping price agent. Source audit found the Edge Function then updated every grocery order on that reservation by reservation/guest only, so a second order could receive the first order's estimate.
- Updated Guest backend API and call site to pass the exact `grocery_order_id` created for the product request.
- Edge Function now validates that the order belongs to the authenticated guest and the selected reservation, and compares persisted order items to the agent run's item list before pricing. It rejects mismatched order/items instead of applying a quote to the wrong basket.
- Added migration `202612290007_atomic_product_order_estimate.sql`: service-role-only RPC validates the supplier subtotal and exact 30% markup, locks the reservation and exact order, updates the order quote, aggregates all active estimated product orders for the booking, recomputes `product_total` and `total`, and writes a reservation audit event in one transaction.
- Edge Function now uses the atomic RPC rather than separate reservation update + unchecked grocery-order update, removing partial-write risk.
- Isolated Neon compatibility branch `atomic-rpc-compatibility-test` received only a test-schema compatibility column/role shim, then the new RPC definition was applied. A fixture call with supplier subtotal 1,000 UZS and customer total 1,300 UZS returned booking total 101,300 UZS; subsequent row read verified supplier subtotal 1,000, markup 30.00%, guest total 1,300, and reservation product_total/total were updated together. The test branch's hardcoded `auth.uid()` shim was temporarily set to NULL to emulate trusted service-role invocation and restored within the same SQL test transaction. **This is isolated compatibility testing, not full Supabase Auth/RLS or complete production migration-chain verification.**
- GitHub Actions validation run #754 started on commit `29887c63d23c30371ab815bba0355f79aebf91b9`; Flutter static analysis completed successfully; widget/unit tests and remaining migration/Deno/domain/ports validation were in progress at log update time.
- Draft PR #14 remains open/unmerged. No IPA build, production migration, Edge Function deployment, merge, or release performed.
- Status: **EXACT ORDER + ATOMIC PRICE APPLY IMPLEMENTED; ISOLATED RPC SCENARIO PASSED; FULL CI AND LIVE SUPABASE/DEVICE QA PENDING**.


## 2026-12-29 — Guest public calendar privacy migration isolated verification

- Branch: `security/guest-calendar-privacy-audit`; migration: `supabase/migrations/202612290008_guest_calendar_privacy_projection.sql`; test: `supabase/tests/202612290008_guest_calendar_privacy_projection_test.sql`.
- Used the existing free Neon project `booking-home-premium-test` and its already-existing isolated branch `atomic-rpc-compatibility-test` (`br-dark-term-bgpvychj`). No new paid resource or branch was created; no production Supabase resource was touched.
- Verified the test branch has PostgreSQL 17.12, required `apartments`, `reservations`, and `apartment_blocked_dates` columns, plus `anon` and `authenticated` roles. Applied the migration function definition and grants only to this isolated test branch.
- Executed all three DO blocks from the committed SQL test file successfully: SECURITY DEFINER + hardened search_path, 366-day guard, anon/authenticated EXECUTE grants, no PUBLIC EXECUTE, overlapping/adjacent daterange merge, reversed-range rejection, and overlong-range rejection.
- Additional runtime assertions passed: expired `requested` reservation interval was excluded while the apartment's blocked range remained; a real fixture reservation returned only its occupied interval; a nonexistent apartment returned no rows.
- Verified a direct call to the calendar function on the isolated branch returned `2026-12-31 → 2027-01-02` for the existing fixture. Attempting `SET ROLE anon` was denied by Neon role-membership policy, and connecting as `anon` directly was unavailable because no password is provisioned; therefore actual execution under an anon session is **not** claimed. Grants were verified through `has_function_privilege`.
- This validates the migration logic against the isolated compatibility schema, not production Supabase Auth/JWT/RLS, the full production migration chain, or iPhone runtime behavior.
- No GitHub Actions workflow was launched, no IPA build was started, and no production migration, deploy, merge, or release was performed.
- Status: **ISOLATED CALENDAR MIGRATION + SQL ASSERTIONS PASSED; LIVE SUPABASE / DEVICE QA STILL OPEN**.
