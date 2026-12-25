import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

const appRole = String.fromEnvironment('APP_ROLE', defaultValue: 'guest');
const bool isOwnerBuild = appRole == 'owner';

const diagnosticsEmail = 'amiran.khalilov@yandex.com';
const bg = Color(0xFF0B1020), panel = Color(0xB81B2437), muted = Color(0xFFB8C4D4), lime = Color(0xFF2878F0);
const terracotta = Color(0xFFF07862);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLog.init();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLog.add('FLUTTER UI ERROR', '${details.exceptionAsString()} | ${details.stack ?? ''}');
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.add('UNHANDLED APP ERROR', '$error | $stack');
    return true;
  };
  var tv = false;
  try { tv = await const MethodChannel('booking_home/device').invokeMethod<bool>('isTv') ?? false; } catch (_) {}
  try {
    final info = await const MethodChannel('booking_home/device').invokeMapMethod<String, dynamic>('deviceInfo');
    if (info != null) AppLog.deviceInfo = info;
  } catch (e) { AppLog.add('DEVICE INFO ERROR', e.toString()); }
  AppLog.add('Запуск приложения', tv ? 'Обнаружен Android TV / Leanback' : 'Обычный Android режим');
  runApp(BookingApp(isTv: tv));
}

class BookingApp extends StatelessWidget {
  final bool isTv;
  const BookingApp({super.key, required this.isTv});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: isOwnerBuild ? 'Booking Home Owner' : 'Booking Home Guest',
    theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: bg, cardColor: panel, dividerColor: Colors.white12,
      colorScheme: ColorScheme.fromSeed(seedColor: lime, brightness: Brightness.dark),
      focusColor: lime.withValues(alpha: .18), useMaterial3: true,
      navigationRailTheme: NavigationRailThemeData(backgroundColor: bg, indicatorColor: const Color(0xFF29374A), selectedIconTheme: const IconThemeData(color: lime), unselectedIconTheme: const IconThemeData(color: muted), selectedLabelTextStyle: const TextStyle(color: lime, fontWeight: FontWeight.w700), unselectedLabelTextStyle: const TextStyle(color: muted)),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: const Color(0xE6162232), indicatorColor: const Color(0xFF34475D), labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(color: states.contains(WidgetState.selected) ? lime : muted, fontSize: 11)))),
    builder: (context, child) => GlobalDiagnosticsInput(child: child ?? const SizedBox.shrink()),
    home: HomePage(isTv: isTv),
  );
}

class Stay {
  final String title, place, price, details;
  final Color color;
  final String imageAsset;
  const Stay(this.title, this.place, this.price, this.details, this.color, this.imageAsset);
}
const stays = [
  Stay('Апартаменты Registan', 'Бухара · ул. Регистан', '50', '4.9 · 124 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-1-main.JPG'),
  Stay('Апартаменты Ark', 'Бухара · Старый город', '60', '4.8 · 96 отзывов', Color(0xFF253B5D), 'assets/apartments/apartment-2-main.JPG'),
  Stay('Апартаменты Lyabi House', 'Бухара · Ляби-Хауз', '45', '4.7 · 82 отзыва', Color(0xFF253B5D), 'assets/apartments/apartment-3-main.JPG'),
  Stay('Апартаменты Mirzo Ulugbek', 'Бухара · Центр', '55', '4.9 · 101 отзыв', Color(0xFF253B5D), 'assets/apartments/apartment-4-main.JPG'),
];

class HomePage extends StatefulWidget {
  final bool isTv;
  const HomePage({super.key, required this.isTv});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  final bool owner = isOwnerBuild;
  int tab = 0;
  final reservations = <String>[];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 850;
    final pages = owner
      ? <Widget>[OwnerPage(items: reservations), const CalendarPage(), const ServicesPage(), const WeatherPage(), const MarketMonitorPage(), const ReportsPage(), const ProfilePage(), DiagnosticsPage(isTv: widget.isTv)]
      : <Widget>[GuestPage(wide: wide, onBook: book), const WeatherPage(), BookingListPage(items: reservations), const ProfilePage(), const ReportsPage(), DiagnosticsPage(isTv: widget.isTv)];
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Scaffold(
        body: Container(decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/backgrounds/booking-home-background.jpg'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Color(0x99080D16), BlendMode.darken))), child: SafeArea(child: Column(children: [
          Padding(padding: EdgeInsets.symmetric(horizontal: widget.isTv ? 48 : 18, vertical: 12), child: Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('BOOKING HOME', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 2)),
              Text('Private Apartments in Uzbekistan', style: TextStyle(fontSize: 9, color: muted)),
            ])),
            if (widget.isTv) const Text('ANDROID TV  ·  D-PAD', style: TextStyle(color: lime, fontSize: 10)),

          ])),
          Expanded(child: Row(children: [
            if (wide) NavigationRail(
              selectedIndex: tab, onDestinationSelected: (v) { AppLog.add('Навигация', 'Открыт раздел: ${v + 1}'); setState(() => tab = v); },
              backgroundColor: bg, indicatorColor: const Color(0xFF29374A),
              labelType: NavigationRailLabelType.all, destinations: destinations(owner)),
            Expanded(child: pages[tab]),
          ])),
        ]))),
        bottomNavigationBar: wide ? null : NavigationBar(
          height: 84,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          selectedIndex: tab, onDestinationSelected: (v) { AppLog.add('Навигация', 'Открыт раздел: ${v + 1}'); setState(() => tab = v); },
          backgroundColor: const Color(0xFF141D29), indicatorColor: const Color(0xFF29374A),
          destinations: owner ? const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Обзор'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Календарь'),
            NavigationDestination(icon: Icon(Icons.room_service_outlined), label: 'Услуги'),
            NavigationDestination(icon: Icon(Icons.cloud_outlined), label: 'Погода'),
            NavigationDestination(icon: Icon(Icons.insights_outlined), label: 'Рынок'),
            NavigationDestination(icon: Icon(Icons.assessment_outlined), label: 'Отчёты'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Профиль'),
            NavigationDestination(icon: Icon(Icons.build_circle_outlined), label: 'Диагностика'),
          ] : const [
            NavigationDestination(icon: Icon(Icons.search), label: 'Поиск'),
            NavigationDestination(icon: Icon(Icons.cloud_outlined), label: 'Погода'),
            NavigationDestination(icon: Icon(Icons.luggage_outlined), label: 'Брони'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Профиль'),
            NavigationDestination(icon: Icon(Icons.assessment_outlined), label: 'Отчёты'),
            NavigationDestination(icon: Icon(Icons.build_circle_outlined), label: 'Диагностика'),
          ],
        ),
      ),
    );
  }

  List<NavigationRailDestination> destinations(bool host) => host ? const [
    NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: Text('Обзор')),
    NavigationRailDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: Text('Календарь')),
    NavigationRailDestination(icon: Icon(Icons.room_service_outlined), selectedIcon: Icon(Icons.room_service), label: Text('Услуги')),
    NavigationRailDestination(icon: Icon(Icons.cloud_outlined), selectedIcon: Icon(Icons.cloud), label: Text('Погода')),
    NavigationRailDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: Text('Рынок')),
    NavigationRailDestination(icon: Icon(Icons.assessment_outlined), selectedIcon: Icon(Icons.assessment), label: Text('Отчёты')),
    NavigationRailDestination(icon: Icon(Icons.person_outline), label: Text('Профиль')),
    NavigationRailDestination(icon: Icon(Icons.build_circle_outlined), label: Text('Диагностика')),
  ] : const [
    NavigationRailDestination(icon: Icon(Icons.search), label: Text('Поиск')),
    NavigationRailDestination(icon: Icon(Icons.cloud_outlined), label: Text('Погода')),
    NavigationRailDestination(icon: Icon(Icons.luggage_outlined), label: Text('Брони')),
    NavigationRailDestination(icon: Icon(Icons.person_outline), label: Text('Профиль')),
    NavigationRailDestination(icon: Icon(Icons.assessment_outlined), label: Text('Отчёты')),
    NavigationRailDestination(icon: Icon(Icons.build_circle_outlined), label: Text('Диагностика')),
  ];

  void book(Stay stay) {
    AppLog.add('Открытие квартиры', stay.title);
    Navigator.push(context, MaterialPageRoute(builder: (_) => BookingPage(stay: stay, onSave: (v) => setState(() => reservations.add(v)))));
  }
}

class DemoTag extends StatelessWidget {
  const DemoTag({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFF34475D), border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(20)),
    child: const Text('DEMO', style: TextStyle(color: lime, fontSize: 10, fontWeight: FontWeight.bold)));
}

class Frame extends StatelessWidget {
  final Widget child;
  const Frame({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 1180), child: child));
}

class GuestPage extends StatelessWidget {
  final bool wide; final ValueChanged<Stay> onBook;
  const GuestPage({super.key, required this.wide, required this.onBook});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: EdgeInsets.all(wide ? 30 : 18), children: [
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Ваш следующий адрес', style: TextStyle(fontSize: wide ? 20 : 16, fontWeight: FontWeight.w500, color: Colors.white70, shadows: [Shadow(color: Colors.white.withValues(alpha: .18), blurRadius: 3)])),
      const SizedBox(height: 3),
      Text('Добро пожаловать в Бухару!', maxLines: 2, softWrap: false, overflow: TextOverflow.clip, style: TextStyle(fontSize: wide ? 38 : 30, height: 1.02, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(color: Colors.white.withValues(alpha: .34), blurRadius: 7)])),
      const SizedBox(height: 1),
      Text('Почувствуй восточное\nгостеприимство', style: TextStyle(fontSize: wide ? 16 : 14, height: 1.12, fontWeight: FontWeight.w400, color: Colors.white70, shadows: [Shadow(color: Colors.white.withValues(alpha: .12), blurRadius: 2)])),
    ]),
    const SizedBox(height: 9),
    const Text('Private Apartments in Uzbekistan', style: TextStyle(color: muted, fontSize: 13)),
    const SizedBox(height: 20),
    ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(height: wide ? 230 : 195, child: Stack(fit: StackFit.expand, children: [
      Image.asset('assets/backgrounds/welcome-screen.JPG', fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF35445A), Color(0xFF151D2A)])))),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Colors.black.withValues(alpha: .78), Colors.black.withValues(alpha: .08)]))),
      Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('БУХАРА · УЗБЕКИСТАН', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.bold)), const SizedBox(height: 9), Text('Почувствуйте\nатмосферу дома', style: TextStyle(fontSize: wide ? 30 : 23, height: 1.08, fontWeight: FontWeight.w700)), const SizedBox(height: 7), const Text('Частные апартаменты для особенных поездок', style: TextStyle(color: Colors.white70, fontSize: 11))]))
    ]))),
    const SizedBox(height: 22),
    const Row(children: [Expanded(child: Text('Апартаменты', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))), Text('БУХАРА', style: TextStyle(color: muted, fontSize: 10))]),
    const SizedBox(height: 12),
    LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 820 ? 3 : (c.maxWidth > 530 ? 2 : 1);
      return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: stays.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 13, mainAxisSpacing: 13, childAspectRatio: cols == 1 ? 1.65 : .95),
        itemBuilder: (context, i) => StayCard(stay: stays[i], onTap: () { AppLog.add('Нажатие карточки квартиры', stays[i].title); onBook(stays[i]); }));
    }),
    const SizedBox(height: 12),
    const Text('Доступность и итоговая стоимость подтверждаются при бронировании.', style: TextStyle(color: muted, fontSize: 11)),
  ]));
}

class SearchPanel extends StatelessWidget {
  const SearchPanel({super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('НАЙТИ ЖИЛЬЁ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.6)),
      const SizedBox(height: 14),
      const SearchInfo(Icons.location_on_outlined, 'Город', 'Бухара, Узбекистан'),
      const Divider(color: Colors.white12, height: 24),
      const Wrap(spacing: 26, runSpacing: 14, children: [
        SearchInfo(Icons.calendar_today_outlined, 'Заезд', 'Выбрать дату'),
        SearchInfo(Icons.event_available_outlined, 'Выезд', 'Выбрать дату'),
        SearchInfo(Icons.people_outline, 'Гости', '2 взрослых'),
      ]),
      const SizedBox(height: 15),
      FilledButton.icon(onPressed: () { AppLog.add('Поиск квартир', 'Нажата кнопка Найти квартиру'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Показаны тестовые квартиры'))); },
        icon: const Icon(Icons.search), label: const Text('Найти квартиру'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15))),
    ]));
}

class SearchInfo extends StatelessWidget {
  final IconData icon; final String title, value;
  const SearchInfo(this.icon, this.title, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: lime, size: 19), const SizedBox(width: 9),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 10)),
      Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ]),
  ]);
}

class StayCard extends StatelessWidget {
  final Stay stay; final VoidCallback onTap;
  const StayCard({super.key, required this.stay, required this.onTap});
  @override
  Widget build(BuildContext context) => Card(color: panel, clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: Stack(fit: StackFit.expand, children: [
      Image.asset(stay.imageAsset, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [stay.color, stay.color.withValues(alpha: .5), const Color(0xFF182231)])), child: const Center(child: Icon(Icons.apartment, size: 58, color: Colors.white70)))),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .05), Colors.black.withValues(alpha: .35)]))),
      const Positioned(left: 12, top: 12, child: DemoTag()), const Positioned(right: 12, bottom: 12, child: Icon(Icons.arrow_outward, color: Colors.white))
    ])),
    Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(stay.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      const SizedBox(height: 4), Text(stay.place, style: const TextStyle(color: muted, fontSize: 11)),
      const SizedBox(height: 6), Row(children: [Expanded(child: Text(stay.details, style: const TextStyle(color: muted, fontSize: 10))), Text('от ]),
    ])),
  ])));
}

class BookingPage extends StatefulWidget {
  final Stay stay; final ValueChanged<String> onSave;
  const BookingPage({super.key, required this.stay, required this.onSave});
  @override
  State<BookingPage> createState() => _BookingPageState();
}
class _BookingPageState extends State<BookingPage> {
  int nights = 2;
  final selected = <String>{};
  final wishes = TextEditingController();
  final prices = {'Встреча и трансфер': 80000, 'Обратный трансфер': 80000, 'Поиск гида': 150000, 'Автомобиль с водителем': 200000};
  int get extra => selected.fold(0, (sum, name) => sum + (prices[name] ?? 0));
  int get total => int.parse(widget.stay.price.replaceAll(' ', '')) * nights + extra;
  @override
  void dispose() { wishes.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Детали бронирования')),
    body: Frame(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.stay.title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
      Text(widget.stay.place, style: const TextStyle(color: muted)),
      const SizedBox(height: 18), const Text('ПРОЖИВАНИЕ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.5)),
      Row(children: [const Text('Количество ночей'), const Spacer(), IconButton(onPressed: () => setState(() => nights = (nights - 1).clamp(1, 30)), icon: const Icon(Icons.remove_circle_outline)), Text('$nights'), IconButton(onPressed: () => setState(() => nights = (nights + 1).clamp(1, 30)), icon: const Icon(Icons.add_circle_outline))]),
      const Divider(color: Colors.white12), const SizedBox(height: 10),
      const Text('ДОПОЛНИТЕЛЬНЫЕ УСЛУГИ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.5)),
      ...prices.entries.map((e) => CheckboxListTile(value: selected.contains(e.key), onChanged: (v) => setState(() => v == true ? selected.add(e.key) : selected.remove(e.key)),
        activeColor: lime, checkColor: bg, contentPadding: EdgeInsets.zero, title: Text(e.key), subtitle: Text('${e.value} UZS', style: const TextStyle(color: muted, fontSize: 11)))),
      CheckboxListTile(value: selected.contains('Продукты к приезду'), onChanged: (v) => setState(() => v == true ? selected.add('Продукты к приезду') : selected.remove('Продукты к приезду')),
        activeColor: lime, checkColor: bg, contentPadding: EdgeInsets.zero, title: const Text('Продукты к приезду'), subtitle: const Text('По запросу, после согласования')),
      if (selected.contains('Продукты к приезду')) TextField(controller: wishes, maxLines: 3, decoration: const InputDecoration(hintText: 'Молоко, яблоки, детский сок…', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: panel.withValues(alpha: .72), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .12))), child: Column(children: [
        const Row(children: [Icon(Icons.local_drink_outlined, color: lime), SizedBox(width: 8), Expanded(child: Text('Вода, чай, кофе и сахар включены в проживание'))]),
        const Divider(color: Colors.white12, height: 24),
        Row(children: [const Text('Проживание'), const Spacer(), Text('${int.parse(widget.stay.price.replaceAll(' ', '')) * nights} UZS')]),
        Row(children: [const Text('Дополнительные услуги'), const Spacer(), Text('$extra UZS')]),
        const Divider(color: Colors.white12, height: 22),
        Row(children: [const Text('ИТОГО · DEMO', style: TextStyle(color: lime, fontWeight: FontWeight.bold)), const Spacer(), Text('$total UZS', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))]),
      ])),
      const SizedBox(height: 15),
      FilledButton(onPressed: () {
        AppLog.add('Создание DEMO-брони', 'Объект: ${widget.stay.title}; ночей: $nights; сумма: $total UZS; услуги: ${selected.join(', ')}');
        widget.onSave('DEMO · ${widget.stay.title} · $nights ноч. · Итого: $total UZS' + (wishes.text.isEmpty ? '' : ' · Пожелания: ${wishes.text}'));
        Navigator.pop(context);
      }, style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.all(16)), child: const Text('Подтвердить DEMO-бронирование')),
      const SizedBox(height: 8), const Text('Тестовая бронь. Реальная оплата не производится.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 10)),
    ])));
}

class OwnerPage extends StatelessWidget {
  final List<String> items;
  const OwnerPage({super.key, required this.items});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Панель владельца', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
    const Text('Управление объектами и гостями', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    const Wrap(spacing: 12, runSpacing: 12, children: [MetricCard('Объекты', '3', Icons.apartment), MetricCard('Брони', '0', Icons.bookmark_added_outlined), MetricCard('Доход', '0', Icons.payments_outlined)]),
    const SizedBox(height: 24),
    ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(height: 190, child: Stack(fit: StackFit.expand, children: [
      Image.asset(stays[0].imageAsset, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: panel)),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .08), Colors.black.withValues(alpha: .78)]))),
      const Padding(padding: EdgeInsets.all(18), child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('ВАШИ АПАРТАМЕНТЫ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.5)), SizedBox(height: 8), Text('Управление проживанием\nс комфортом', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300, height: 1.1))])),
    ]))),
    const SizedBox(height: 20), const Text('СЕГОДНЯ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.6)),
    const SizedBox(height: 10), const InfoPanel('Подготовка квартиры', 'Проверьте уборку, бельё, воду, чай, кофе и пожелания гостя.'),
    const SizedBox(height: 22), const Text('Последние бронирования', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 10),
    if (items.isEmpty) const Text('Тестовые брони появятся здесь после оформления в режиме гостя.', style: TextStyle(color: muted))
    else ...items.reversed.map((e) => InfoPanel('Новая DEMO-заявка', e)),
    const SizedBox(height: 15), const Text('Серверные уведомления пока не подключены в этой визуальной версии.', style: TextStyle(color: muted, fontSize: 11)),
  ]));
}
class MetricCard extends StatelessWidget {
  final String title, value; final IconData icon;
  const MetricCard(this.title, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(width: 145, padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: lime), const SizedBox(height: 9), Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(color: muted, fontSize: 11))]));
}
class InfoPanel extends StatelessWidget {
  final String title, body;
  const InfoPanel(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(19), child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7), child: Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16), decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xB8293B50), Color(0x88202C3B)]), borderRadius: BorderRadius.circular(19), border: Border.all(color: Colors.white.withValues(alpha: .13)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 16, offset: const Offset(0, 7))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 7), Text(body, style: const TextStyle(color: muted, fontSize: 12, height: 1.5))]))));
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}
class _CalendarPageState extends State<CalendarPage> {
  final Set<int> blocked = {8, 9, 10};
  final Set<int> reserved = {3, 4, 5, 12, 13, 20, 21, 22};
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Календарь объектов', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Декабрь 2026 · DEMO · нажмите на свободную дату, чтобы закрыть или открыть её', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    Wrap(spacing: 8, runSpacing: 8, children: List.generate(31, (i) {
      final day = i + 1;
      final busy = reserved.contains(day);
      final closed = blocked.contains(day);
      final color = busy ? const Color(0xFF8D514C) : closed ? const Color(0xFF6A7280) : const Color(0xFF276B57);
      return InkWell(onTap: busy ? null : () { setState(() => closed ? blocked.remove(day) : blocked.add(day)); AppLog.add('Календарь', 'Дата $day декабря ${closed ? 'открыта' : 'закрыта'}'); }, borderRadius: BorderRadius.circular(12), child: Container(width: 48, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: color.withValues(alpha: .78), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$day', style: const TextStyle(fontWeight: FontWeight.bold)), Icon(busy ? Icons.event_busy : closed ? Icons.lock_outline : Icons.check, size: 12, color: Colors.white70)])));
    })),
    const SizedBox(height: 16),
    const Wrap(spacing: 14, runSpacing: 8, children: [Text('● Забронировано', style: TextStyle(color: Color(0xFFE58A7E), fontSize: 11)), Text('● Закрыто владельцем', style: TextStyle(color: Color(0xFFADB8C8), fontSize: 11)), Text('● Свободно', style: TextStyle(color: Color(0xFF68C5A4), fontSize: 11))]),
    const SizedBox(height: 16),
    const Text('Изменения календаря сохраняются локально в этой демо-сессии. Для синхронизации между устройствами нужен сервер бронирований.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}
class _ServicesPageState extends State<ServicesPage> {
  final Map<String, bool> enabled = {'Встреча и трансфер': true, 'Обратный трансфер': true, 'Поиск гида': true, 'Автомобиль с водителем': true, 'Продукты к приезду': false};
  final Map<String, String> prices = {'Встреча и трансфер': '80 000 UZS', 'Обратный трансфер': '80 000 UZS', 'Поиск гида': '150 000 UZS', 'Автомобиль с водителем': '200 000 UZS', 'Продукты к приезду': 'По запросу'};
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Услуги и подготовка', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Управляйте дополнительными услугами для гостей', style: TextStyle(color: muted)), const SizedBox(height: 14),
    ...enabled.keys.map((name) => ClipRRect(borderRadius: BorderRadius.circular(17), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: panel, border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(17)), child: SwitchListTile(value: enabled[name]!, onChanged: (v) { setState(() => enabled[name] = v); AppLog.add('Услуги владельца', '$name: ${v ? 'включена' : 'выключена'}'); }, activeColor: lime, title: Text(name), subtitle: Text(prices[name]!, style: const TextStyle(color: muted)), secondary: const Icon(Icons.room_service_outlined, color: lime))))),
    const SizedBox(height: 12), const Text('Стандартные запасы', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    const InfoPanel('Вода, чай, кофе и сахар', 'Базовый набор включён в проживание. Отмечайте наличие перед каждым заселением.'),
    const Text('Настройки услуг пока локальные на устройстве. После подключения серверной части изменения будут доступны всем сотрудникам.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});
  @override
  State<WeatherPage> createState() => _WeatherPageState();
}
class _WeatherPageState extends State<WeatherPage> {
  static const cities = <String, List<double>>{
    'Бухара': [39.7747, 64.4286],
    'Самарканд': [39.6542, 66.9597],
    'Ташкент': [41.2995, 69.2401],
  };
  String city = 'Бухара';
  bool loading = false;
  String? error;
  List<Map<String, dynamic>> days = [];
  int? currentTemp;
  int? currentCode;
  int? feelsLike;
  int? humidity;
  double? windSpeed;
  double? pressure;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final coords = cities[city]!;
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': coords[0].toString(), 'longitude': coords[1].toString(),
        'current': 'temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,surface_pressure,weather_code',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
        'forecast_days': '5', 'timezone': 'auto',
      });
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != 200) throw Exception('Сервис погоды ответил кодом ${response.statusCode}');
      final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final current = data['current'] as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>;
      final dates = (daily['time'] as List).cast<String>();
      final highs = (daily['temperature_2m_max'] as List);
      final lows = (daily['temperature_2m_min'] as List);
      final codes = (daily['weather_code'] as List);
      final rain = (daily['precipitation_probability_max'] as List);
      if (!mounted) return;
      setState(() {
        currentTemp = (current['temperature_2m'] as num).round();
        currentCode = (current['weather_code'] as num).toInt();
        feelsLike = (current['apparent_temperature'] as num?)?.round();
        humidity = (current['relative_humidity_2m'] as num?)?.round();
        windSpeed = (current['wind_speed_10m'] as num?)?.toDouble();
        pressure = (current['surface_pressure'] as num?)?.toDouble();
        days = List.generate(dates.length, (i) => {'date': dates[i], 'high': highs[i], 'low': lows[i], 'code': codes[i], 'rain': rain[i]});
        AppLog.setIntegration('Weather API', 'TEMPORARY LIVE SOURCE', 'Open-Meteo · $city · Yandex Weather server key pending');
      });
    } catch (e) {
      if (mounted) setState(() { error = 'Не удалось загрузить прогноз. Проверьте интернет и повторите.'; AppLog.setIntegration('Weather API', 'ERROR', '$city | $e'); });
      AppLog.add('Ошибка загрузки погоды', '$city | $e');
    } finally {
      client.close(force: true);
      if (mounted) setState(() { loading = false; });
    }
  }

  String _description(int code) {
    if (code == 0) return 'Ясно';
    if ([1, 2, 3].contains(code)) return 'Облачно';
    if ([45, 48].contains(code)) return 'Туман';
    if ([51, 53, 55, 56, 57].contains(code)) return 'Морось';
    if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) return 'Дождь';
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 'Снег';
    if ([95, 96, 99].contains(code)) return 'Гроза';
    return 'Переменная погода';
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    Row(children: [const Expanded(child: Text('Погода', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold))), IconButton(onPressed: loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Обновить прогноз')]),
    const Text('Актуальный прогноз для Бухары', style: TextStyle(color: muted)),
    const SizedBox(height: 12),
    DropdownButtonFormField<String>(value: city, decoration: const InputDecoration(labelText: 'Город', filled: true, fillColor: panel, border: OutlineInputBorder()), items: cities.keys.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) { if (v != null) setState(() { city = v; days = []; }); _load(); }),
    const SizedBox(height: 16),
    if (loading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
    else if (error != null) InfoPanel('Нет соединения', error!)
    else if (currentTemp != null) ClipRRect(borderRadius: BorderRadius.circular(24), child: Column(children: [
      SizedBox(height: 210, child: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/backgrounds/booking-home-background.jpg', fit: BoxFit.cover),
        const ColoredBox(color: Color(0x990B1020)),
        Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.center, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(currentCode == 0 ? Icons.wb_sunny_rounded : Icons.cloud_rounded, color: const Color(0xFFFFC84A), size: 62),
          Text('$currentTemp°C', style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w700, color: Colors.white)),
          Text(_description(currentCode ?? 0), style: const TextStyle(color: Colors.white)),
          Text('Ощущается как ${feelsLike ?? currentTemp}°', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ])),
      ])),
      Container(color: panel, padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8), child: Row(children: [
        Expanded(child: _WeatherMetric('Влажность', '${humidity ?? '—'}%', Icons.water_drop_outlined)),
        Expanded(child: _WeatherMetric('Ветер', '${windSpeed?.toStringAsFixed(0) ?? '—'} м/с', Icons.air)),
        Expanded(child: _WeatherMetric('Давление', '${pressure?.toStringAsFixed(0) ?? '—'} гПа', Icons.speed)),
      ])),
    ])),
    const SizedBox(height: 18),
    const Text('ПРОГНОЗ НА 5 ДНЕЙ', style: TextStyle(color: lime, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.bold)),
    const SizedBox(height: 9),
    ...days.map((d) {
      final date = DateTime.tryParse(d['date'] as String);
      final label = date == null ? d['date'] as String : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';
      return Card(color: panel, child: ListTile(leading: const Icon(Icons.cloud_outlined, color: lime), title: Text('$label · ${_description((d['code'] as num).toInt())}'), subtitle: Text('Осадки: ${d['rain'] ?? '—'}%'), trailing: Text('${(d['low'] as num).round()}° / ${(d['high'] as num).round()}°', style: const TextStyle(fontWeight: FontWeight.bold))));
    }),
    const Text('Временный источник: Open-Meteo. Yandex Weather подключается через защищённый серверный адаптер после настройки ключа.', style: TextStyle(color: muted, fontSize: 10)),
  ]));
}

class _WeatherMetric extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _WeatherMetric(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, size: 18, color: muted),
    const SizedBox(height: 5),
    Text(label, style: const TextStyle(color: muted, fontSize: 10)),
    const SizedBox(height: 3),
    Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
  ]);
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final report = AppLog.report(isTv: size.width >= 850, size: size);
    final bookings = AppLog.events.where((e) => e.contains('Создание DEMO-брони')).length;
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
      const Text('Операционные сводки Booking Home', style: TextStyle(color: muted)),
      const SizedBox(height: 18),
      InfoPanel('Бронирования', 'Локальных DEMO-заявок: $bookings. Серверная статистика появится после подключения backend.'),
      const InfoPanel('Доход', 'Реальные платежи не подключены. Суммы тестовых заявок не считаются фактической выручкой.'),
      InfoPanel('Состояние сервисов', 'Погода: ${AppLog.integrations['Weather API'] ?? '—'} · Мониторинг рынка: ${AppLog.integrations['Hotel price monitoring'] ?? '—'}'),
      const SizedBox(height: 8),
      FilledButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: report)); AppLog.add('Экспорт отчёта', 'Операционный отчёт скопирован'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отчёт скопирован в буфер обмена'))); }, icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт')),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: () async {
        try {
          await const MethodChannel('booking_home/device').invokeMethod('emailReport', {'to': diagnosticsEmail, 'subject': '[BOOKING HOME] Операционный отчёт', 'body': report});
          AppLog.add('Отправка отчёта', 'Открыт почтовый клиент для $diagnosticsEmail');
        } catch (e) {
          AppLog.add('Ошибка почты', e.toString());
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть почту: $e')));
        }
      }, icon: const Icon(Icons.email_outlined), label: const Text('Отправить отчёт на почту')),
      OutlinedButton.icon(onPressed: () { AppLog.add('Открыт отчёт', 'Раздел отчётов'); showDialog<void>(context: context, builder: (c) => AlertDialog(backgroundColor: panel, title: const Text('Сводка Booking Home'), content: Text('Событий: ${AppLog.events.length}\\nТестовых заявок: $bookings\\nПлатежи: DEMO ONLY'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Закрыть'))])); }, icon: const Icon(Icons.analytics_outlined), label: const Text('Открыть сводку')),
      const SizedBox(height: 10),
      const Text('Отчёт формируется из локального журнала устройства. Для финансовых и гостиничных отчётов потребуется серверная база и реальные источники данных.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
    ]));
  }
}

class MarketMonitorPage extends StatelessWidget {
  const MarketMonitorPage({super.key});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мониторинг рынка', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const Text('Бухара · квартиры, гостиницы, отели и гостевые дома', style: TextStyle(color: muted)),
    const SizedBox(height: 16),
    const InfoPanel('Что сравниваем', 'Стоимость за сутки с одинаковыми датами, количеством гостей, категорией номера, питанием, условиями отмены и дополнительными сборами.'),
    const InfoPanel('Источники и актуальность', 'Для автоматического мониторинга нужны подключённые источники бронирования или партнёрские API. Они пока не подключены, поэтому реальные цены здесь не подменяются выдуманными.'),
    const InfoPanel('Аналитика владельца', 'После подключения источников здесь появятся минимальная, средняя и максимальная цена, динамика, дата проверки и ссылка на источник.'),
    const InfoPanel('Рекомендации', 'Система сможет предложить повысить, снизить или оставить цену. Изменение тарифа всегда подтверждает владелец. Автоматически цены не меняются.'),
    const Text('Следующий этап интеграции: подключение источников данных рынка и серверного расписания проверок.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class BookingListPage extends StatelessWidget {
  final List<String> items;
  const BookingListPage({super.key, required this.items});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мои бронирования', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    if (items.isEmpty) const Text('Тестовые бронирования появятся здесь после оформления.', style: TextStyle(color: muted))
    else ...items.map((e) => InfoPanel('Бронирование DEMO', e)),
  ]));
}
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Профиль', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const SizedBox(height: 16), const InfoPanel('Гость DEMO', 'Тестовый профиль Booking Home'),
    ...['Личные данные', 'Избранные квартиры', 'Уведомления', 'Язык приложения', 'Тема оформления', 'Поддержка'].map((e) => Card(color: panel, margin: const EdgeInsets.only(bottom: 7), child: ListTile(onTap: () => showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(backgroundColor: panel, title: Text(e), content: Text(e == 'Язык приложения' ? 'Русский язык выбран. Дополнительные языки будут добавлены отдельно.' : e == 'Тема оформления' ? 'Используется тёмная тема Booking Home.' : e == 'Избранные квартиры' ? 'Добавляйте квартиры в избранное после подключения личного аккаунта.' : e == 'Личные данные' ? 'Редактирование личных данных станет доступно после подключения авторизации.' : e == 'Уведомления' ? 'Уведомления появятся после подключения серверной части.' : 'Связь с поддержкой будет доступна после настройки сервиса.'), actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть'))])), title: Text(e), trailing: const Icon(Icons.chevron_right, color: muted)))),
    const Text('Booking Home · версия 0.1.0 · DEMO', style: TextStyle(color: muted, fontSize: 10)),
  ]));
}


class AppLog {
  static const _storageKey = 'booking_home_diagnostic_events_v1';
  static final List<String> events = [];
  static Map<String, dynamic> deviceInfo = {};
  static final Map<String, String> integrations = {
    'Weather API': 'LIVE FORECAST · YANDEX ADAPTER PENDING',
    'Hotel price monitoring': 'WAITING FOR PARTNER DATA SOURCES',
    'Booking backend': 'DEMO / LOCAL',
    'Payments': 'DEMO ONLY',
    'Push notifications': 'NOT CONNECTED',
    'Email delivery': 'EMAIL COMPOSER ONLY',
    'Identity / E-mehmon': 'NOT CONNECTED',
  };
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      events.addAll(prefs.getStringList(_storageKey) ?? const []);
    } catch (_) {}
  }
  static void setIntegration(String name, String status, [String details = '']) {
    integrations[name] = status;
    add('INTEGRATION STATUS', '$name = $status ${details.isEmpty ? '' : '| $details'}');
  }
  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, events.take(1000).toList());
    } catch (_) {}
  }
  static void add(String action, String details) {
    final now = DateTime.now().toIso8601String();
    events.insert(0, '$now | $action | $details');
    if (events.length > 1000) events.removeLast();
    unawaited(_persist());
  }
  static String report({required bool isTv, required Size size}) {
    final b = StringBuffer()
      ..writeln('BOOKING HOME DIAGNOSTIC REPORT')
      ..writeln('Email: $diagnosticsEmail')
      ..writeln('Device mode: ${isTv ? 'Android TV / D-pad' : 'Android touch / adaptive'}')
      ..writeln('Screen: ${size.width.toStringAsFixed(0)} x ${size.height.toStringAsFixed(0)}')
      ..writeln('Platform: Android / Flutter')
      ..writeln('Device details: $deviceInfo')
      ..writeln('Integration health:');
    for (final entry in integrations.entries) {
      b.writeln(' - ${entry.key}: ${entry.value}');
    }
    b
      ..writeln('Payments: DEMO ONLY')
      ..writeln('Visual QA: device-specific layout must be checked on real phone/tablet/TV')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Persisted events: ${events.length} / 1000')
      ..writeln('--- EVENT LOG ---');
    for (final e in events) { b.writeln(e); }
    return b.toString();
  }
}

class GlobalDiagnosticsInput extends StatelessWidget {
  final Widget child;
  const GlobalDiagnosticsInput({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (node, event) {
      if (event is KeyDownEvent) {
        AppLog.add('REMOTE / KEYBOARD INPUT', '${event.logicalKey.keyLabel} (${event.logicalKey.keyId})');
      }
      return KeyEventResult.ignored;
    },
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        AppLog.add('POINTER INPUT', 'kind=${event.kind.name}; x=${event.localPosition.dx.toStringAsFixed(0)}; y=${event.localPosition.dy.toStringAsFixed(0)}');
      },
      child: child,
    ),
  );
}

class DiagnosticsPage extends StatelessWidget {
  final bool isTv;
  const DiagnosticsPage({super.key, required this.isTv});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты и диагностика', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      const Text('Технический журнал Booking Home · DEMO', style: TextStyle(color: muted)),
      const SizedBox(height: 16),
      InfoPanel('Устройство', '${isTv ? 'Android TV / управление пультом' : 'Телефон или планшет / сенсор'}'),
      InfoPanel('Экран', '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} px'),
      InfoPanel('События записаны', '${AppLog.events.length} · сохраняются между запусками, максимум 1000'),
      ...AppLog.integrations.entries.map((e) => InfoPanel(e.key, e.value)),
      const InfoPanel('Проверка дизайна', 'В журнал попадают Flutter-ошибки интерфейса, включая overflow и ошибки рендеринга. Визуальную кривизну шрифтов и отступов нужно дополнительно проверять на экране каждого типа устройства.'),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () { Clipboard.setData(ClipboardData(text: AppLog.report(isTv: isTv, size: size))); AppLog.add('Экспорт отчёта', 'Отчёт скопирован в буфер обмена'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отчёт скопирован. Его можно вставить в чат.'))); },
        icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.all(15)),
      ),
      const SizedBox(height: 9),
      OutlinedButton.icon(
        onPressed: () async {
          final body = AppLog.report(isTv: isTv, size: size);
          try {
            await const MethodChannel('booking_home/device').invokeMethod('emailReport', {
              'to': diagnosticsEmail, 'subject': '[BOOKING HOME REPORT] Diagnostic report', 'body': body,
            });
            AppLog.add('Отправка отчёта', 'Открыто почтовое приложение для $diagnosticsEmail');
          } catch (e) {
            AppLog.add('Ошибка почты', e.toString());
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть почту: $e')));
          }
        },
        icon: const Icon(Icons.email_outlined), label: const Text('Отправить отчёт на почту'),
      ),
      const SizedBox(height: 12),
      const Text('Важно: кнопка откроет почтовое приложение с уже заполненным адресом и отчётом. Письмо нужно отправить вручную. Автоматическая отправка в фоне появится после подключения защищённого серверного почтового сервиса.', style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
      const SizedBox(height: 20),
      const Text('Последние действия', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty) const Text('Событий пока нет.', style: TextStyle(color: muted))
      else ...AppLog.events.take(40).map((e) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(e, style: const TextStyle(color: muted, fontSize: 10)))),
    ]));
  }
}
 + stay.price + ' / ночь', style: const TextStyle(color: lime, fontWeight: FontWeight.bold, fontSize: 12))]),
    ])),
  ])));
}

class BookingPage extends StatefulWidget {
  final Stay stay; final ValueChanged<String> onSave;
  const BookingPage({super.key, required this.stay, required this.onSave});
  @override
  State<BookingPage> createState() => _BookingPageState();
}
class _BookingPageState extends State<BookingPage> {
  int nights = 2;
  final selected = <String>{};
  final wishes = TextEditingController();
  final prices = {'Встреча и трансфер': 80000, 'Обратный трансфер': 80000, 'Поиск гида': 150000, 'Автомобиль с водителем': 200000};
  int get extra => selected.fold(0, (sum, name) => sum + (prices[name] ?? 0));
  int get total => int.parse(widget.stay.price.replaceAll(' ', '')) * nights + extra;
  @override
  void dispose() { wishes.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Детали бронирования')),
    body: Frame(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.stay.title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
      Text(widget.stay.place, style: const TextStyle(color: muted)),
      const SizedBox(height: 18), const Text('ПРОЖИВАНИЕ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.5)),
      Row(children: [const Text('Количество ночей'), const Spacer(), IconButton(onPressed: () => setState(() => nights = (nights - 1).clamp(1, 30)), icon: const Icon(Icons.remove_circle_outline)), Text('$nights'), IconButton(onPressed: () => setState(() => nights = (nights + 1).clamp(1, 30)), icon: const Icon(Icons.add_circle_outline))]),
      const Divider(color: Colors.white12), const SizedBox(height: 10),
      const Text('ДОПОЛНИТЕЛЬНЫЕ УСЛУГИ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.5)),
      ...prices.entries.map((e) => CheckboxListTile(value: selected.contains(e.key), onChanged: (v) => setState(() => v == true ? selected.add(e.key) : selected.remove(e.key)),
        activeColor: lime, checkColor: bg, contentPadding: EdgeInsets.zero, title: Text(e.key), subtitle: Text('${e.value} UZS', style: const TextStyle(color: muted, fontSize: 11)))),
      CheckboxListTile(value: selected.contains('Продукты к приезду'), onChanged: (v) => setState(() => v == true ? selected.add('Продукты к приезду') : selected.remove('Продукты к приезду')),
        activeColor: lime, checkColor: bg, contentPadding: EdgeInsets.zero, title: const Text('Продукты к приезду'), subtitle: const Text('По запросу, после согласования')),
      if (selected.contains('Продукты к приезду')) TextField(controller: wishes, maxLines: 3, decoration: const InputDecoration(hintText: 'Молоко, яблоки, детский сок…', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: panel.withValues(alpha: .72), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .12))), child: Column(children: [
        const Row(children: [Icon(Icons.local_drink_outlined, color: lime), SizedBox(width: 8), Expanded(child: Text('Вода, чай, кофе и сахар включены в проживание'))]),
        const Divider(color: Colors.white12, height: 24),
        Row(children: [const Text('Проживание'), const Spacer(), Text('${int.parse(widget.stay.price.replaceAll(' ', '')) * nights} UZS')]),
        Row(children: [const Text('Дополнительные услуги'), const Spacer(), Text('$extra UZS')]),
        const Divider(color: Colors.white12, height: 22),
        Row(children: [const Text('ИТОГО · DEMO', style: TextStyle(color: lime, fontWeight: FontWeight.bold)), const Spacer(), Text('$total UZS', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))]),
      ])),
      const SizedBox(height: 15),
      FilledButton(onPressed: () {
        AppLog.add('Создание DEMO-брони', 'Объект: ${widget.stay.title}; ночей: $nights; сумма: $total UZS; услуги: ${selected.join(', ')}');
        widget.onSave('DEMO · ${widget.stay.title} · $nights ноч. · Итого: $total UZS' + (wishes.text.isEmpty ? '' : ' · Пожелания: ${wishes.text}'));
        Navigator.pop(context);
      }, style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.all(16)), child: const Text('Подтвердить DEMO-бронирование')),
      const SizedBox(height: 8), const Text('Тестовая бронь. Реальная оплата не производится.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 10)),
    ])));
}

class OwnerPage extends StatelessWidget {
  final List<String> items;
  const OwnerPage({super.key, required this.items});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Панель владельца', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
    const Text('Управление объектами и гостями', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    const Wrap(spacing: 12, runSpacing: 12, children: [MetricCard('Объекты', '3', Icons.apartment), MetricCard('Брони', '0', Icons.bookmark_added_outlined), MetricCard('Доход', '0', Icons.payments_outlined)]),
    const SizedBox(height: 24),
    ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(height: 190, child: Stack(fit: StackFit.expand, children: [
      Image.asset(stays[0].imageAsset, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: panel)),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .08), Colors.black.withValues(alpha: .78)]))),
      const Padding(padding: EdgeInsets.all(18), child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('ВАШИ АПАРТАМЕНТЫ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.5)), SizedBox(height: 8), Text('Управление проживанием\nс комфортом', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300, height: 1.1))])),
    ]))),
    const SizedBox(height: 20), const Text('СЕГОДНЯ', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.6)),
    const SizedBox(height: 10), const InfoPanel('Подготовка квартиры', 'Проверьте уборку, бельё, воду, чай, кофе и пожелания гостя.'),
    const SizedBox(height: 22), const Text('Последние бронирования', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 10),
    if (items.isEmpty) const Text('Тестовые брони появятся здесь после оформления в режиме гостя.', style: TextStyle(color: muted))
    else ...items.reversed.map((e) => InfoPanel('Новая DEMO-заявка', e)),
    const SizedBox(height: 15), const Text('Серверные уведомления пока не подключены в этой визуальной версии.', style: TextStyle(color: muted, fontSize: 11)),
  ]));
}
class MetricCard extends StatelessWidget {
  final String title, value; final IconData icon;
  const MetricCard(this.title, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(width: 145, padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: lime), const SizedBox(height: 9), Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(color: muted, fontSize: 11))]));
}
class InfoPanel extends StatelessWidget {
  final String title, body;
  const InfoPanel(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(19), child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7), child: Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16), decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xB8293B50), Color(0x88202C3B)]), borderRadius: BorderRadius.circular(19), border: Border.all(color: Colors.white.withValues(alpha: .13)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 16, offset: const Offset(0, 7))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 7), Text(body, style: const TextStyle(color: muted, fontSize: 12, height: 1.5))]))));
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}
class _CalendarPageState extends State<CalendarPage> {
  final Set<int> blocked = {8, 9, 10};
  final Set<int> reserved = {3, 4, 5, 12, 13, 20, 21, 22};
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Календарь объектов', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Декабрь 2026 · DEMO · нажмите на свободную дату, чтобы закрыть или открыть её', style: TextStyle(color: muted)),
    const SizedBox(height: 18),
    Wrap(spacing: 8, runSpacing: 8, children: List.generate(31, (i) {
      final day = i + 1;
      final busy = reserved.contains(day);
      final closed = blocked.contains(day);
      final color = busy ? const Color(0xFF8D514C) : closed ? const Color(0xFF6A7280) : const Color(0xFF276B57);
      return InkWell(onTap: busy ? null : () { setState(() => closed ? blocked.remove(day) : blocked.add(day)); AppLog.add('Календарь', 'Дата $day декабря ${closed ? 'открыта' : 'закрыта'}'); }, borderRadius: BorderRadius.circular(12), child: Container(width: 48, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: color.withValues(alpha: .78), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$day', style: const TextStyle(fontWeight: FontWeight.bold)), Icon(busy ? Icons.event_busy : closed ? Icons.lock_outline : Icons.check, size: 12, color: Colors.white70)])));
    })),
    const SizedBox(height: 16),
    const Wrap(spacing: 14, runSpacing: 8, children: [Text('● Забронировано', style: TextStyle(color: Color(0xFFE58A7E), fontSize: 11)), Text('● Закрыто владельцем', style: TextStyle(color: Color(0xFFADB8C8), fontSize: 11)), Text('● Свободно', style: TextStyle(color: Color(0xFF68C5A4), fontSize: 11))]),
    const SizedBox(height: 16),
    const Text('Изменения календаря сохраняются локально в этой демо-сессии. Для синхронизации между устройствами нужен сервер бронирований.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}
class _ServicesPageState extends State<ServicesPage> {
  final Map<String, bool> enabled = {'Встреча и трансфер': true, 'Обратный трансфер': true, 'Поиск гида': true, 'Автомобиль с водителем': true, 'Продукты к приезду': false};
  final Map<String, String> prices = {'Встреча и трансфер': '80 000 UZS', 'Обратный трансфер': '80 000 UZS', 'Поиск гида': '150 000 UZS', 'Автомобиль с водителем': '200 000 UZS', 'Продукты к приезду': 'По запросу'};
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Услуги и подготовка', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const Text('Управляйте дополнительными услугами для гостей', style: TextStyle(color: muted)), const SizedBox(height: 14),
    ...enabled.keys.map((name) => ClipRRect(borderRadius: BorderRadius.circular(17), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: panel, border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(17)), child: SwitchListTile(value: enabled[name]!, onChanged: (v) { setState(() => enabled[name] = v); AppLog.add('Услуги владельца', '$name: ${v ? 'включена' : 'выключена'}'); }, activeColor: lime, title: Text(name), subtitle: Text(prices[name]!, style: const TextStyle(color: muted)), secondary: const Icon(Icons.room_service_outlined, color: lime))))),
    const SizedBox(height: 12), const Text('Стандартные запасы', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    const InfoPanel('Вода, чай, кофе и сахар', 'Базовый набор включён в проживание. Отмечайте наличие перед каждым заселением.'),
    const Text('Настройки услуг пока локальные на устройстве. После подключения серверной части изменения будут доступны всем сотрудникам.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});
  @override
  State<WeatherPage> createState() => _WeatherPageState();
}
class _WeatherPageState extends State<WeatherPage> {
  static const cities = <String, List<double>>{
    'Бухара': [39.7747, 64.4286],
    'Самарканд': [39.6542, 66.9597],
    'Ташкент': [41.2995, 69.2401],
  };
  String city = 'Бухара';
  bool loading = false;
  String? error;
  List<Map<String, dynamic>> days = [];
  int? currentTemp;
  int? currentCode;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final coords = cities[city]!;
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': coords[0].toString(), 'longitude': coords[1].toString(),
        'current': 'temperature_2m,weather_code',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
        'forecast_days': '7', 'timezone': 'auto',
      });
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != 200) throw Exception('Сервис погоды ответил кодом ${response.statusCode}');
      final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final current = data['current'] as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>;
      final dates = (daily['time'] as List).cast<String>();
      final highs = (daily['temperature_2m_max'] as List);
      final lows = (daily['temperature_2m_min'] as List);
      final codes = (daily['weather_code'] as List);
      final rain = (daily['precipitation_probability_max'] as List);
      if (!mounted) return;
      setState(() {
        currentTemp = (current['temperature_2m'] as num).round();
        currentCode = (current['weather_code'] as num).toInt();
        days = List.generate(dates.length, (i) => {'date': dates[i], 'high': highs[i], 'low': lows[i], 'code': codes[i], 'rain': rain[i]});
        AppLog.setIntegration('Weather API', 'TEMPORARY LIVE SOURCE', 'Open-Meteo · $city · Yandex Weather server key pending');
      });
    } catch (e) {
      if (mounted) setState(() { error = 'Не удалось загрузить прогноз. Проверьте интернет и повторите.'; AppLog.setIntegration('Weather API', 'ERROR', '$city | $e'); });
      AppLog.add('Ошибка загрузки погоды', '$city | $e');
    } finally {
      client.close(force: true);
      if (mounted) setState(() { loading = false; });
    }
  }

  String _description(int code) {
    if (code == 0) return 'Ясно';
    if ([1, 2, 3].contains(code)) return 'Облачно';
    if ([45, 48].contains(code)) return 'Туман';
    if ([51, 53, 55, 56, 57].contains(code)) return 'Морось';
    if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) return 'Дождь';
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 'Снег';
    if ([95, 96, 99].contains(code)) return 'Гроза';
    return 'Переменная погода';
  }

  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    Row(children: [const Expanded(child: Text('Погода', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold))), IconButton(onPressed: loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Обновить прогноз')]),
    const Text('Актуальный прогноз для Бухары', style: TextStyle(color: muted)),
    const SizedBox(height: 12),
    DropdownButtonFormField<String>(value: city, decoration: const InputDecoration(labelText: 'Город', filled: true, fillColor: panel, border: OutlineInputBorder()), items: cities.keys.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) { if (v != null) setState(() { city = v; days = []; }); _load(); }),
    const SizedBox(height: 16),
    if (loading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
    else if (error != null) InfoPanel('Нет соединения', error!)
    else if (currentTemp != null) Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF34465E), Color(0xFF1A2738)]), borderRadius: BorderRadius.circular(22)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(city, style: const TextStyle(color: Colors.white70)), Text('$currentTemp°', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w700)), Text(_description(currentCode ?? 0), style: const TextStyle(color: Colors.white70))])),
    const SizedBox(height: 18),
    const Text('ПРОГНОЗ НА 7 ДНЕЙ', style: TextStyle(color: lime, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.bold)),
    const SizedBox(height: 9),
    ...days.map((d) {
      final date = DateTime.tryParse(d['date'] as String);
      final label = date == null ? d['date'] as String : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';
      return Card(color: panel, child: ListTile(leading: const Icon(Icons.cloud_outlined, color: lime), title: Text('$label · ${_description((d['code'] as num).toInt())}'), subtitle: Text('Осадки: ${d['rain'] ?? '—'}%'), trailing: Text('${(d['low'] as num).round()}° / ${(d['high'] as num).round()}°', style: const TextStyle(fontWeight: FontWeight.bold))));
    }),
    const Text('Временный источник: Open-Meteo. Yandex Weather подключается через защищённый серверный адаптер после настройки ключа.', style: TextStyle(color: muted, fontSize: 10)),
  ]));
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final report = AppLog.report(isTv: size.width >= 850, size: size);
    final bookings = AppLog.events.where((e) => e.contains('Создание DEMO-брони')).length;
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
      const Text('Операционные сводки Booking Home', style: TextStyle(color: muted)),
      const SizedBox(height: 18),
      InfoPanel('Бронирования', 'Локальных DEMO-заявок: $bookings. Серверная статистика появится после подключения backend.'),
      const InfoPanel('Доход', 'Реальные платежи не подключены. Суммы тестовых заявок не считаются фактической выручкой.'),
      InfoPanel('Состояние сервисов', 'Погода: ${AppLog.integrations['Weather API'] ?? '—'} · Мониторинг рынка: ${AppLog.integrations['Hotel price monitoring'] ?? '—'}'),
      const SizedBox(height: 8),
      FilledButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: report)); AppLog.add('Экспорт отчёта', 'Операционный отчёт скопирован'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отчёт скопирован в буфер обмена'))); }, icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт')),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: () async {
        try {
          await const MethodChannel('booking_home/device').invokeMethod('emailReport', {'to': diagnosticsEmail, 'subject': '[BOOKING HOME] Операционный отчёт', 'body': report});
          AppLog.add('Отправка отчёта', 'Открыт почтовый клиент для $diagnosticsEmail');
        } catch (e) {
          AppLog.add('Ошибка почты', e.toString());
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть почту: $e')));
        }
      }, icon: const Icon(Icons.email_outlined), label: const Text('Отправить отчёт на почту')),
      OutlinedButton.icon(onPressed: () { AppLog.add('Открыт отчёт', 'Раздел отчётов'); showDialog<void>(context: context, builder: (c) => AlertDialog(backgroundColor: panel, title: const Text('Сводка Booking Home'), content: Text('Событий: ${AppLog.events.length}\\nТестовых заявок: $bookings\\nПлатежи: DEMO ONLY'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Закрыть'))])); }, icon: const Icon(Icons.analytics_outlined), label: const Text('Открыть сводку')),
      const SizedBox(height: 10),
      const Text('Отчёт формируется из локального журнала устройства. Для финансовых и гостиничных отчётов потребуется серверная база и реальные источники данных.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
    ]));
  }
}

class MarketMonitorPage extends StatelessWidget {
  const MarketMonitorPage({super.key});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мониторинг рынка', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const Text('Бухара · квартиры, гостиницы, отели и гостевые дома', style: TextStyle(color: muted)),
    const SizedBox(height: 16),
    const InfoPanel('Что сравниваем', 'Стоимость за сутки с одинаковыми датами, количеством гостей, категорией номера, питанием, условиями отмены и дополнительными сборами.'),
    const InfoPanel('Источники и актуальность', 'Для автоматического мониторинга нужны подключённые источники бронирования или партнёрские API. Они пока не подключены, поэтому реальные цены здесь не подменяются выдуманными.'),
    const InfoPanel('Аналитика владельца', 'После подключения источников здесь появятся минимальная, средняя и максимальная цена, динамика, дата проверки и ссылка на источник.'),
    const InfoPanel('Рекомендации', 'Система сможет предложить повысить, снизить или оставить цену. Изменение тарифа всегда подтверждает владелец. Автоматически цены не меняются.'),
    const Text('Следующий этап интеграции: подключение источников данных рынка и серверного расписания проверок.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
  ]));
}

class BookingListPage extends StatelessWidget {
  final List<String> items;
  const BookingListPage({super.key, required this.items});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Мои бронирования', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    if (items.isEmpty) const Text('Тестовые бронирования появятся здесь после оформления.', style: TextStyle(color: muted))
    else ...items.map((e) => InfoPanel('Бронирование DEMO', e)),
  ]));
}
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Text('Профиль', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
    const SizedBox(height: 16), const InfoPanel('Гость DEMO', 'Тестовый профиль Booking Home'),
    ...['Личные данные', 'Избранные квартиры', 'Уведомления', 'Язык приложения', 'Тема оформления', 'Поддержка'].map((e) => Card(color: panel, margin: const EdgeInsets.only(bottom: 7), child: ListTile(onTap: () => showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(backgroundColor: panel, title: Text(e), content: Text(e == 'Язык приложения' ? 'Русский язык выбран. Дополнительные языки будут добавлены отдельно.' : e == 'Тема оформления' ? 'Используется тёмная тема Booking Home.' : e == 'Избранные квартиры' ? 'Добавляйте квартиры в избранное после подключения личного аккаунта.' : e == 'Личные данные' ? 'Редактирование личных данных станет доступно после подключения авторизации.' : e == 'Уведомления' ? 'Уведомления появятся после подключения серверной части.' : 'Связь с поддержкой будет доступна после настройки сервиса.'), actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть'))])), title: Text(e), trailing: const Icon(Icons.chevron_right, color: muted)))),
    const Text('Booking Home · версия 0.1.0 · DEMO', style: TextStyle(color: muted, fontSize: 10)),
  ]));
}


class AppLog {
  static const _storageKey = 'booking_home_diagnostic_events_v1';
  static final List<String> events = [];
  static Map<String, dynamic> deviceInfo = {};
  static final Map<String, String> integrations = {
    'Weather API': 'LIVE FORECAST · YANDEX ADAPTER PENDING',
    'Hotel price monitoring': 'WAITING FOR PARTNER DATA SOURCES',
    'Booking backend': 'DEMO / LOCAL',
    'Payments': 'DEMO ONLY',
    'Push notifications': 'NOT CONNECTED',
    'Email delivery': 'EMAIL COMPOSER ONLY',
    'Identity / E-mehmon': 'NOT CONNECTED',
  };
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      events.addAll(prefs.getStringList(_storageKey) ?? const []);
    } catch (_) {}
  }
  static void setIntegration(String name, String status, [String details = '']) {
    integrations[name] = status;
    add('INTEGRATION STATUS', '$name = $status ${details.isEmpty ? '' : '| $details'}');
  }
  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, events.take(1000).toList());
    } catch (_) {}
  }
  static void add(String action, String details) {
    final now = DateTime.now().toIso8601String();
    events.insert(0, '$now | $action | $details');
    if (events.length > 1000) events.removeLast();
    unawaited(_persist());
  }
  static String report({required bool isTv, required Size size}) {
    final b = StringBuffer()
      ..writeln('BOOKING HOME DIAGNOSTIC REPORT')
      ..writeln('Email: $diagnosticsEmail')
      ..writeln('Device mode: ${isTv ? 'Android TV / D-pad' : 'Android touch / adaptive'}')
      ..writeln('Screen: ${size.width.toStringAsFixed(0)} x ${size.height.toStringAsFixed(0)}')
      ..writeln('Platform: Android / Flutter')
      ..writeln('Device details: $deviceInfo')
      ..writeln('Integration health:');
    for (final entry in integrations.entries) {
      b.writeln(' - ${entry.key}: ${entry.value}');
    }
    b
      ..writeln('Payments: DEMO ONLY')
      ..writeln('Visual QA: device-specific layout must be checked on real phone/tablet/TV')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Persisted events: ${events.length} / 1000')
      ..writeln('--- EVENT LOG ---');
    for (final e in events) { b.writeln(e); }
    return b.toString();
  }
}

class GlobalDiagnosticsInput extends StatelessWidget {
  final Widget child;
  const GlobalDiagnosticsInput({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (node, event) {
      if (event is KeyDownEvent) {
        AppLog.add('REMOTE / KEYBOARD INPUT', '${event.logicalKey.keyLabel} (${event.logicalKey.keyId})');
      }
      return KeyEventResult.ignored;
    },
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        AppLog.add('POINTER INPUT', 'kind=${event.kind.name}; x=${event.localPosition.dx.toStringAsFixed(0)}; y=${event.localPosition.dy.toStringAsFixed(0)}');
      },
      child: child,
    ),
  );
}

class DiagnosticsPage extends StatelessWidget {
  final bool isTv;
  const DiagnosticsPage({super.key, required this.isTv});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Frame(child: ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Отчёты и диагностика', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      const Text('Технический журнал Booking Home · DEMO', style: TextStyle(color: muted)),
      const SizedBox(height: 16),
      InfoPanel('Устройство', '${isTv ? 'Android TV / управление пультом' : 'Телефон или планшет / сенсор'}'),
      InfoPanel('Экран', '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} px'),
      InfoPanel('События записаны', '${AppLog.events.length} · сохраняются между запусками, максимум 1000'),
      ...AppLog.integrations.entries.map((e) => InfoPanel(e.key, e.value)),
      const InfoPanel('Проверка дизайна', 'В журнал попадают Flutter-ошибки интерфейса, включая overflow и ошибки рендеринга. Визуальную кривизну шрифтов и отступов нужно дополнительно проверять на экране каждого типа устройства.'),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () { Clipboard.setData(ClipboardData(text: AppLog.report(isTv: isTv, size: size))); AppLog.add('Экспорт отчёта', 'Отчёт скопирован в буфер обмена'); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Отчёт скопирован. Его можно вставить в чат.'))); },
        icon: const Icon(Icons.copy), label: const Text('Скопировать отчёт'),
        style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: bg, padding: const EdgeInsets.all(15)),
      ),
      const SizedBox(height: 9),
      OutlinedButton.icon(
        onPressed: () async {
          final body = AppLog.report(isTv: isTv, size: size);
          try {
            await const MethodChannel('booking_home/device').invokeMethod('emailReport', {
              'to': diagnosticsEmail, 'subject': '[BOOKING HOME REPORT] Diagnostic report', 'body': body,
            });
            AppLog.add('Отправка отчёта', 'Открыто почтовое приложение для $diagnosticsEmail');
          } catch (e) {
            AppLog.add('Ошибка почты', e.toString());
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось открыть почту: $e')));
          }
        },
        icon: const Icon(Icons.email_outlined), label: const Text('Отправить отчёт на почту'),
      ),
      const SizedBox(height: 12),
      const Text('Важно: кнопка откроет почтовое приложение с уже заполненным адресом и отчётом. Письмо нужно отправить вручную. Автоматическая отправка в фоне появится после подключения защищённого серверного почтового сервиса.', style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
      const SizedBox(height: 20),
      const Text('Последние действия', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 8),
      if (AppLog.events.isEmpty) const Text('Событий пока нет.', style: TextStyle(color: muted))
      else ...AppLog.events.take(40).map((e) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(e, style: const TextStyle(color: muted, fontSize: 10)))),
    ]));
  }
}
