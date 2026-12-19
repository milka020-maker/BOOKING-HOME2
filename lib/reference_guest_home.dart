import 'package:flutter/material.dart';
import 'booking_backend.dart';
import 'live_booking_pages.dart';

const _panel = Color(0x55131B27); // translucent glass; do not duplicate the hero wallpaper in the filter panel
const _gold = Color(0xFFD7C39A);
const _muted = Color(0xFFC7CED8);

class ReferenceGuestHomePage extends StatefulWidget {
  final bool wide;
  const ReferenceGuestHomePage({super.key, required this.wide});

  @override
  State<ReferenceGuestHomePage> createState() => _ReferenceGuestHomePageState();
}

class _ReferenceGuestHomePageState extends State<ReferenceGuestHomePage> {
  bool _loading = false;
  String? _error;
  String _city = 'Все города';
  DateTime _arrival = DateTime.now().add(const Duration(days: 1));
  DateTime _departure = DateTime.now().add(const Duration(days: 3));
  int _guests = 2;
  List<Map<String, dynamic>> _apartments = [];
  bool _demoMode = false;

  static const List<Map<String, dynamic>> _demoApartments = [
    {
      'id': 'demo-1', 'title': 'Old Town Courtyard', 'city': 'Бухара · Старый город',
      'nightly_price': 480000, 'currency': 'UZS', 'max_guests': 2,
      'demo_asset': 'assets/images/demo/demo_apartment_photo_01.jpeg',
    },
    {
      'id': 'demo-2', 'title': 'Silk Road Residence', 'city': 'Бухара · Центр',
      'nightly_price': 620000, 'currency': 'UZS', 'max_guests': 4,
      'demo_asset': 'assets/images/demo/demo_apartment_photo_02.jpeg',
    },
    {
      'id': 'demo-3', 'title': 'The Minaret View', 'city': 'Бухара · Ляби-Хауз',
      'nightly_price': 550000, 'currency': 'UZS', 'max_guests': 3,
      'demo_asset': 'assets/images/demo/demo_apartment_photo_03.jpeg',
    },
    {
      'id': 'demo-4', 'title': 'Silk Garden Apartment', 'city': 'Бухара · Новый город',
      'nightly_price': 590000, 'currency': 'UZS', 'max_guests': 4,
      'demo_asset': 'assets/images/demo/demo_apartment_photo_06.jpeg',
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!BookingBackend.instance.configured) {
      setState(() {
        _demoMode = true;
        _apartments = _demoApartments.map((item) => Map<String, dynamic>.from(item)).toList();
        _error = null;
      });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await BookingBackend.instance.apartments();
      final stats = await BookingBackend.instance.apartmentReviewStats(
        rows.map((item) => item['id'].toString()).toList(),
      );
      final byId = {for (final row in stats) row['apartment_id'].toString(): row};
      for (final item in rows) {
        final rating = byId[item['id'].toString()];
        item['average_rating'] = rating?['average_rating'];
        item['review_count'] = rating?['review_count'] ?? 0;
      }
      if (mounted) setState(() {
        _demoMode = rows.isEmpty;
        _apartments = rows.isEmpty
          ? _demoApartments.map((item) => Map<String, dynamic>.from(item)).toList()
          : rows;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Не удалось загрузить апартаменты. Проверьте соединение и повторите попытку.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<String> get _cities {
    final values = _apartments.map((a) => (a['city'] ?? '').toString()).where((v) => v.isNotEmpty).toSet().toList()..sort();
    return ['Все города', ...values];
  }

  List<Map<String, dynamic>> get _visible {
    final rows = _city == 'Все города' ? _apartments : _apartments.where((a) => a['city'] == _city).toList();
    return rows.where((a) => ((a['max_guests'] as num?)?.toInt() ?? 2) >= _guests).toList();
  }

  Future<void> _pickDate(bool arrival) async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: arrival ? _arrival : _departure,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(colorScheme: const ColorScheme.dark(primary: _gold, surface: _panel)),
        child: child!,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (arrival) {
        _arrival = selected;
        if (!_departure.isAfter(_arrival)) _departure = _arrival.add(const Duration(days: 1));
      } else if (selected.isAfter(_arrival)) {
        _departure = selected;
      }
    });
  }

  String _date(DateTime value) => '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}';

  Widget _glass({required Widget child, EdgeInsets padding = const EdgeInsets.all(12)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: .13)),
      ),
      child: child,
    );
  }

  Widget _listing(Map<String, dynamic> apartment) {
    final photos = (apartment['image_urls'] as List?) ?? const [];
    final cover = photos.isNotEmpty ? photos.first.toString() : '';
    final price = apartment['nightly_price'] ?? 0;
    final demoAsset = apartment['demo_asset']?.toString();
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        if (_demoMode) {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: const Color(0xF20B1420),
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            builder: (sheetContext) => DraggableScrollableSheet(
              expand: false, initialChildSize: .82, minChildSize: .55, maxChildSize: .96,
              builder: (context, scrollController) => SingleChildScrollView(
                controller: scrollController,
                padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.of(context).viewInsets.bottom + 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(8)))),
                  const SizedBox(height: 18),
                  Text((apartment['title'] ?? 'Апартаменты').toString(), style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text((apartment['city'] ?? 'Узбекистан').toString(), style: const TextStyle(color: _muted)),
                  const SizedBox(height: 8),
                  Text('$price UZS / ночь', style: const TextStyle(color: _gold, fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 20),
                  const Text('ДЕТАЛИ СЕРВИСА', style: TextStyle(color: _gold, fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 1)),
                  const SizedBox(height: 7),
                  const Text('Расскажите владельцу, что поможет подготовить апартаменты к вашему приезду. Ваши пожелания будут учтены при подтверждении бронирования.', style: TextStyle(color: _muted, fontSize: 12, height: 1.45)),
                  const SizedBox(height: 10),
                  TextField(
                    minLines: 3, maxLines: 5, maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Например: подготовить рабочее место, дополнительное одеяло или раннее заселение...',
                      filled: true, fillColor: const Color(0x33131B27),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('ДОПОЛНИТЕЛЬНЫЕ УСЛУГИ', style: TextStyle(color: _gold, fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1)),
                  const SizedBox(height: 8),
                  ...['Трансфер при прибытии','Обратный трансфер','Автомобиль с водителем','Экскурсионный гид','Продукты к приезду'].map((label) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [const Icon(Icons.circle_outlined, size: 15, color: _gold), const SizedBox(width: 9), Expanded(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)))]),
                  )),
                  const SizedBox(height: 14),
                  SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('Закрыть'))),
                ]),
              ),
            ),
          );
          return;
        }
        Navigator.push(context, MaterialPageRoute(builder: (_) => LiveBookingPage(
          apartment: apartment, arrival: _arrival, departure: _departure, guests: _guests,
        )));
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xCC182433),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              if (demoAsset != null)
                Image.asset(demoAsset, fit: BoxFit.cover, cacheWidth: 900)
              else if (cover.isNotEmpty)
                Image.network(cover, fit: BoxFit.cover, cacheWidth: 900,
                  errorBuilder: (_, __, ___) => Image.asset('assets/images/demo/demo_apartment_photo_01.jpeg', fit: BoxFit.cover, cacheWidth: 900))
              else
                Image.asset('assets/images/demo/demo_apartment_photo_01.jpeg', fit: BoxFit.cover, cacheWidth: 900),
              if (photos.length > 1)
                Positioned(right: 9, top: 9, child: _glass(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: Text('${photos.length} фото', style: const TextStyle(fontSize: 9)))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((apartment['title'] ?? 'Апартаменты').toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text((apartment['city'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 10)),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.star_rounded, color: _gold, size: 13),
                const SizedBox(width: 3),
                Text(apartment['average_rating'] == null ? 'Новый объект' : '${apartment['average_rating']} (${apartment['review_count'] ?? 0})',
                  style: const TextStyle(color: _muted, fontSize: 9)),
              ]),
              const SizedBox(height: 6),
              Text('$price ${apartment['currency'] ?? 'UZS'} / ночь',
                style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(height: 7),
              SizedBox(width: double.infinity, child: TextButton.icon(
                onPressed: () {
                  AppLog.add('АПАРТАМЕНТЫ · ДЕЙСТВИЕ', 'Выбран объект ${(apartment['title'] ?? 'Апартаменты').toString()}');
                  if (_demoMode) {
                    showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xEE0B1420), builder: (sheetContext) => SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((apartment['title'] ?? 'Апартаменты').toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8), Text((apartment['city'] ?? '').toString(), style: const TextStyle(color: _muted)),
                      const SizedBox(height: 10), Text('$price ${apartment['currency'] ?? 'UZS'} / ночь', style: const TextStyle(color: _gold, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 14), const Text('Демо-объявление: карточка открывается для просмотра. Бронирование требует подключения серверной части.', style: TextStyle(color: _muted)),
                      const SizedBox(height: 12), Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('Закрыть'))),
                    ]))));
                  } else {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => LiveBookingPage(apartment: apartment, arrival: _arrival, departure: _departure, guests: _guests)));
                  }
                },
                icon: const Icon(Icons.arrow_forward, size: 14), label: const Text('Выбрать / подробнее', style: TextStyle(fontSize: 10)),
                style: TextButton.styleFrom(foregroundColor: _gold, padding: const EdgeInsets.symmetric(vertical: 4)),
              )),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = widget.wide || MediaQuery.sizeOf(context).width >= 760;
    final items = _visible;
    return Container(
      color: Colors.transparent,
      child: ScrollConfiguration(
        behavior: const _BookingScrollBehavior(),
        child: ListView(
        physics: const ClampingScrollPhysics(),
        cacheExtent: 480,
        padding: EdgeInsets.fromLTRB(wide ? 30 : 16, wide ? 22 : 12, wide ? 30 : 16, 36),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: SizedBox(
              height: wide ? 300 : 276,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/images/welcome/welcome_bg.jpg', fit: BoxFit.cover, cacheWidth: 1600,
                  errorBuilder: (_, __, ___) => const SizedBox.expand()),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0x22071320), Color(0xE8071320)],
                ))),
                const DecoratedBox(decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 1.05,
                    colors: [Color(0x00000000), Color(0x26000000), Color(0xC9000000)],
                    stops: [0.40, 0.74, 1.0],
                  ),
                )),
                Padding(
                  padding: EdgeInsets.all(wide ? 24 : 17),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(7), child: Image.asset(
                        'assets/branding/booking_home_icon.png', width: 30, height: 30, fit: BoxFit.cover,
                      )),
                      const SizedBox(width: 9),
                      const Text('BOOKING HOME', style: TextStyle(color: _gold, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                    ]),
                    const Spacer(),
                    Text('Заселяйся.\nВыдыхай.', style: TextStyle(fontSize: wide ? 35 : 29, height: 1.08, fontWeight: FontWeight.w600, letterSpacing: -.45)),
                    const SizedBox(height: 6),
                    const Text('Приватные апартаменты в Узбекистане', style: TextStyle(fontSize: 11, color: Colors.white70)),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: _glass(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _cities.contains(_city) ? _city : 'Все города',
                          isExpanded: true, dropdownColor: const Color(0xFF172333), icon: const Icon(Icons.keyboard_arrow_down, color: _gold, size: 18),
                          style: const TextStyle(color: Colors.white, fontSize: 10),
                          items: _cities.map((city) => DropdownMenuItem(value: city, child: Text(city, overflow: TextOverflow.ellipsis))).toList(),
                          onChanged: (value) { if (value != null) setState(() => _city = value); },
                        ),
                      ))),
                      const SizedBox(width: 7),
                      Expanded(child: InkWell(onTap: () => _pickDate(true), child: _glass(child: Row(children: [
                        const Icon(Icons.calendar_today_outlined, color: _gold, size: 13), const SizedBox(width: 6),
                        Expanded(child: Text('${_date(_arrival)} – ${_date(_departure)}', style: const TextStyle(fontSize: 9), maxLines: 1)),
                      ])))),
                    ]),
                    const SizedBox(height: 7),
                    Align(alignment: Alignment.centerLeft, child: _glass(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.people_outline, color: _gold, size: 14), const SizedBox(width: 6),
                      Text('$_guests гостей', style: const TextStyle(fontSize: 10)),
                      const SizedBox(width: 8),
                      InkWell(onTap: _guests > 1 ? () => setState(() => _guests--) : null, child: const Icon(Icons.remove_circle_outline, size: 16, color: _gold)),
                      const SizedBox(width: 7),
                      InkWell(onTap: _guests < 12 ? () => setState(() => _guests++) : null, child: const Icon(Icons.add_circle_outline, size: 16, color: _gold)),
                    ]))),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 22),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Luxury apartments', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.25)),
              const SizedBox(height: 3),
              Text(_demoMode ? 'Демонстрационные апартаменты' : 'Частные апартаменты по всему Узбекистану', style: const TextStyle(color: _muted, fontSize: 10)),
            ])),
            Text('${items.length} объектов', style: const TextStyle(color: _gold, fontSize: 10)),
          ]),
          const SizedBox(height: 13),
          if (_loading) const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator(color: _gold)))
          else if (_error != null) _glass(child: Column(children: [
            Text(_error!, style: const TextStyle(color: _muted, fontSize: 11)),
            TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Повторить')),
          ]))
          else if (items.isEmpty) _glass(child: const Text('Опубликованных апартаментов пока нет.', style: TextStyle(color: _muted, fontSize: 11)))
          else GridView.builder(
            shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: wide ? 3 : 2, crossAxisSpacing: 10, mainAxisSpacing: 11,
              childAspectRatio: wide ? .92 : .69,
            ),
            itemBuilder: (_, index) => _listing(items[index]),
          ),
        ],
      )),
    );
  }
}

class _BookingScrollBehavior extends ScrollBehavior {
  const _BookingScrollBehavior();
  @override ScrollPhysics getScrollPhysics(BuildContext context) => const ClampingScrollPhysics();
  @override Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
