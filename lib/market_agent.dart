import 'package:flutter/material.dart';
import 'booking_backend.dart';

const _accent = Color(0xFFB9C8D8);
const _ink = Color(0xFF080D16);
const _muted = Color(0xFFB8C4D4);
const _panel = Color(0xB81D2A3A);

class MarketAgentDashboard extends StatefulWidget {
  const MarketAgentDashboard({super.key});
  @override
  State<MarketAgentDashboard> createState() => _MarketAgentDashboardState();
}

class _MarketAgentDashboardState extends State<MarketAgentDashboard> {
  final _city = TextEditingController(text: 'Бухара');
  final _label = TextEditingController();
  final _url = TextEditingController();
  DateTime _arrival = DateTime.now().add(const Duration(days: 1));
  DateTime _departure = DateTime.now().add(const Duration(days: 8));
  int _guests = 2;
  String? _apartmentId;
  bool _loading = false;
  bool _running = false;
  String? _message;
  List<Map<String,dynamic>> _sources = [];
  List<Map<String,dynamic>> _apartments = [];
  List<Map<String,dynamic>> _recommendations = [];
  List<Map<String,dynamic>> _history = [];
  int _historyDays = 30;
  Map<String,dynamic>? _lastRun;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _city.dispose(); _label.dispose(); _url.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (!BookingBackend.instance.configured || !BookingBackend.instance.signedIn) {
      if (mounted) setState(() => _message = 'Для Market Agent требуется подключённая общая база и подтверждённый аккаунт владельца.');
      return;
    }
    setState(() { _loading = true; _message = null; });
    try {
      final values = await Future.wait([
        BookingBackend.instance.competitorSources(city: _city.text.trim()),
        BookingBackend.instance.ownerApartments(),
        BookingBackend.instance.marketRecommendations(),
        BookingBackend.instance.marketHistory(city:_city.text.trim(),days:_historyDays),
      ]);
      if (!mounted) return;
      setState(() {
        _sources = values[0];
        _apartments = values[1];
        _recommendations = values[2];
        _history = values[3];
        if (_apartmentId == null && _apartments.isNotEmpty) _apartmentId = _apartments.first['id'].toString();
      });
    } catch (e) {
      if (mounted) setState(() => _message = 'Не удалось загрузить данные агента: $e');
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _pickDate(bool arrival) async {
    final chosen = await showDatePicker(context: context,
      initialDate: arrival ? _arrival : _departure,
      firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days:365)));
    if (chosen == null || !mounted) return;
    setState(() {
      if (arrival) { _arrival = chosen; if (!_departure.isAfter(chosen)) _departure = chosen.add(const Duration(days:1)); }
      else if (chosen.isAfter(_arrival)) { _departure = chosen; }
    });
  }

  Future<void> _addSource() async {
    final uri = Uri.tryParse(_url.text.trim());
    const hosts = {'booking.com','www.booking.com','agoda.com','www.agoda.com','hotels.com','www.hotels.com','trip.com','www.trip.com','ostrovok.ru','www.ostrovok.ru','yandex.ru','travel.yandex.ru','101hotels.com','www.101hotels.com'};
    if (uri == null || uri.scheme != 'https' || !hosts.contains(uri.host.toLowerCase())) {
      setState(() => _message = 'Нужна публичная HTTPS-ссылка с поддерживаемого источника.');
      return;
    }
    if (_label.text.trim().isEmpty) { setState(() => _message = 'Укажите название объекта или конкурента.'); return; }
    setState(() { _loading = true; _message = null; });
    try {
      await BookingBackend.instance.addCompetitorSource(city: _city.text.trim(),label: _label.text,url: uri.toString());
      _label.clear(); _url.clear();
      await _load();
    } catch (e) { if (mounted) setState(() => _message = 'Не удалось сохранить источник: $e'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _run() async {
    setState(() { _running = true; _message = null; });
    try {
      final result = await BookingBackend.instance.runMarketAgent(
        city: _city.text.trim(),checkIn:_arrival,checkOut:_departure,guests:_guests);
      if (!mounted) return;
      final apiRuns=(result['booking_api'] as List?)??const [];
      final apiPrices=apiRuns.fold<int>(0,(sum,item){
        if(item is Map && item['prices_found'] is num)return sum+(item['prices_found'] as num).toInt();
        return sum;
      });
      final apiNotConfigured=apiRuns.any((item)=>item is Map&&item['status']=='credentials_not_configured');
      setState(() {
        _lastRun = result;
        _message = 'Проверено источников и объектов: ${result['sources_checked'] ?? 0}; подтверждённых цен: ${result['prices_found'] ?? 0}. Booking.com API: ${apiNotConfigured?'ожидает партнёрские ключи':'получено '+apiPrices.toString()+' цен'}.';
      });
      await _load();
    } catch (e) {
      if (mounted) setState(() => _message = 'Ошибка запуска агента: $e');
    } finally { if (mounted) setState(() => _running = false); }
  }

  Future<void> _analyze() async {
    final id = _apartmentId;
    if (id == null) { setState(() => _message = 'Сначала добавьте объект в кабинете владельца.'); return; }
    setState(() { _running = true; _message = null; });
    try {
      final result = await BookingBackend.instance.analyzeMarketPrice(id,_arrival,_departure,_guests);
      if (!mounted) return;
      setState(() => _message = 'Рекомендация: ${_recommendationLabel(result['recommendation'])}. Источников: ${result['sample_count'] ?? 0}.');
      await _load();
    } catch (e) { if (mounted) setState(() => _message = 'Анализ не выполнен: $e'); }
    finally { if (mounted) setState(() => _running = false); }
  }

  String _recommendationLabel(dynamic value) {
    switch (value) {
      case 'increase': return 'рассмотреть повышение цены';
      case 'decrease': return 'рассмотреть снижение цены';
      case 'hold': return 'оставить цену';
      default: return 'недостаточно данных';
    }
  }

  Future<void> _sourceDelete(String id) async {
    try { await BookingBackend.instance.removeCompetitorSource(id); await _load(); }
    catch (e) { if (mounted) setState(() => _message = 'Не удалось удалить источник: $e'); }
  }

  Future<void> _recommendationStatus(String id,String status) async {
    try { await BookingBackend.instance.setMarketRecommendationStatus(id,status); await _load(); }
    catch (e) { if (mounted) setState(() => _message = 'Не удалось сохранить решение: $e'); }
  }

  Widget _field(TextEditingController c,String label,{String? hint}) => TextField(controller:c,style:const TextStyle(fontSize:12),
    decoration:InputDecoration(labelText:label,hintText:hint,filled:true,fillColor:const Color(0x66101925),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(13)),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:BorderSide(color:Colors.white.withValues(alpha:.12)))));
  Widget _dateChip(String label,DateTime date,VoidCallback tap) => Expanded(child:InkWell(onTap:tap,borderRadius:BorderRadius.circular(13),
    child:Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_panel,borderRadius:BorderRadius.circular(13),border:Border.all(color:_accent.withValues(alpha:.15))),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:_muted,fontSize:10)),const SizedBox(height:5),Text('${date.day.toString().padLeft(2,'0')}.${date.month.toString().padLeft(2,'0')}.${date.year}',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12))]))));

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom:18),
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xB82C3A4D),Color(0x9C172333)]),
      borderRadius:BorderRadius.circular(22),border:Border.all(color:_accent.withValues(alpha:.20))),
    child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Icon(Icons.auto_awesome,color:_accent),const SizedBox(width:9),const Expanded(child:Text('MARKET AGENT',style:TextStyle(fontWeight:FontWeight.w800,letterSpacing:1.4))),IconButton(onPressed:_loading?null:_load,icon:const Icon(Icons.refresh,color:_accent))]),
      const Text('Мониторинг конкурентов и рекомендации владельцу. Агент не меняет стоимость жилья самостоятельно.',style:TextStyle(color:_muted,fontSize:11,height:1.45)),
      const SizedBox(height:13),
      _field(_city,'Город'),
      const SizedBox(height:9),
      Row(children:[_dateChip('Заезд',_arrival,()=>_pickDate(true)),const SizedBox(width:8),_dateChip('Выезд',_departure,()=>_pickDate(false))]),
      Row(children:[const Expanded(child:Text('Гости',style:TextStyle(color:_muted,fontSize:12))),IconButton(onPressed:_guests>1?()=>setState(()=>_guests--):null,icon:const Icon(Icons.remove_circle_outline,color:_accent)),Text('$_guests'),IconButton(onPressed:_guests<20?()=>setState(()=>_guests++):null,icon:const Icon(Icons.add_circle_outline,color:_accent))]),
      Row(children:[Expanded(child:FilledButton.icon(onPressed:_running||_loading?null:_run,icon:_running?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2,color:_ink)):const Icon(Icons.radar),label:const Text('Запустить проверку'),style:FilledButton.styleFrom(backgroundColor:_accent,foregroundColor:_ink))),
        const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:_running||_loading?null:_analyze,icon:const Icon(Icons.insights),label:const Text('Анализ цены')))]),
      if (_message!=null) Padding(padding:const EdgeInsets.only(top:9),child:Text(_message!,style:const TextStyle(color:_accent,fontSize:11,height:1.4))),
      if (_lastRun!=null) Padding(padding:const EdgeInsets.only(top:6),child:Text('Последний запуск: ${_lastRun!['checked_at']??'—'}',style:const TextStyle(color:_muted,fontSize:10))),
      const Divider(color:Colors.white12,height:25),
      const Text('ИСТОЧНИКИ КОНКУРЕНТОВ',style:TextStyle(color:_accent,fontSize:10,letterSpacing:1.3,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      _field(_label,'Название объекта'),
      const SizedBox(height:8),
      _field(_url,'Публичная ссылка',hint:'https://www.booking.com/...'),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_loading?null:_addSource,icon:const Icon(Icons.add_link),label:const Text('Добавить источник'))),
      if (_sources.isEmpty) const Text('Сохранённых источников пока нет.',style:TextStyle(color:_muted,fontSize:11))
      else ..._sources.map((s)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(s['label']?.toString()??'Источник',style:const TextStyle(fontSize:12)),subtitle:Text(s['source_url']?.toString()??'',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:_muted,fontSize:10)),trailing:IconButton(onPressed:()=>_sourceDelete(s['id'].toString()),icon:const Icon(Icons.delete_outline,color:_muted,size:18)))),
      const Divider(color:Colors.white12,height:25),
      Row(children:[
        const Expanded(child:Text('ИСТОРИЯ ЦЕН',style:TextStyle(color:_accent,fontSize:10,letterSpacing:1.3,fontWeight:FontWeight.bold))),
        DropdownButton<int>(value:_historyDays,dropdownColor:const Color(0xFF172333),items:const [DropdownMenuItem(value:1,child:Text('24 часа')),DropdownMenuItem(value:7,child:Text('7 дней')),DropdownMenuItem(value:30,child:Text('30 дней')),DropdownMenuItem(value:90,child:Text('90 дней'))],onChanged:(v)async{if(v==null)return;setState(()=>_historyDays=v);await _load();})
      ]),
      if(_history.isEmpty)const Text('За выбранный период подтверждённых наблюдений пока нет.',style:TextStyle(color:_muted,fontSize:11))
      else ..._history.take(12).map((h)=>Padding(padding:const EdgeInsets.only(bottom:7),child:Text('${h['source_name']??Uri.tryParse(h['source_url']?.toString()??'')?.host??'Источник'} · ${h['listed_price']} ${h['currency']} · ${h['check_in']} → ${h['check_out']} · ${h['guests']} гостей\\n${h['observed_at']}',style:const TextStyle(color:_muted,fontSize:10,height:1.35)))),
      const Divider(color:Colors.white12,height:25),
      const Text('МОИ ОБЪЕКТЫ ДЛЯ СРАВНЕНИЯ',style:TextStyle(color:_accent,fontSize:10,letterSpacing:1.3,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      if (_apartments.isEmpty) const Text('Сначала создайте объявление в кабинете владельца.',style:TextStyle(color:_muted,fontSize:11))
      else DropdownButtonFormField<String>(value:_apartmentId,dropdownColor:const Color(0xFF172333),decoration:const InputDecoration(labelText:'Выберите объект'),items:_apartments.map((a)=>DropdownMenuItem(value:a['id'].toString(),child:Text(a['title']?.toString()??'Объект',overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>_apartmentId=v)),
      const Divider(color:Colors.white12,height:25),
      const Text('РЕКОМЕНДАЦИИ АГЕНТА',style:TextStyle(color:_accent,fontSize:10,letterSpacing:1.3,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      if (_recommendations.isEmpty) const Text('Рекомендации появятся после накопления минимум трёх сопоставимых независимых цен.',style:TextStyle(color:_muted,fontSize:11,height:1.4))
      else ..._recommendations.take(8).map((r)=>Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_panel,borderRadius:BorderRadius.circular(14),border:Border.all(color:Colors.white10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(_recommendationLabel(r['recommendation']),style:const TextStyle(fontWeight:FontWeight.bold)),
        const SizedBox(height:5),
        Text('Ваша цена: ${r['owner_nightly_price']} ${r['currency']} · медиана рынка: ${r['market_median']??'—'} · источников: ${r['sample_count']}',style:const TextStyle(color:_muted,fontSize:10)),
        const SizedBox(height:5),Text(r['rationale']?.toString()??'',style:const TextStyle(fontSize:11,height:1.4)),
        if (r['status']=='pending') Row(children:[TextButton(onPressed:()=>_recommendationStatus(r['id'].toString(),'accepted'),child:const Text('Принять')),TextButton(onPressed:()=>_recommendationStatus(r['id'].toString(),'dismissed'),child:const Text('Отклонить'))])
        else Text('Решение владельца: ${r['status']}',style:const TextStyle(color:_accent,fontSize:10))
      ]))),
      const SizedBox(height:5),
      const Text('Цены берутся только из доступных публичных данных. Booking.com Demand API требует отдельного партнёрского доступа и не является открытым API всех цен конкурентов.',style:TextStyle(color:_muted,fontSize:10,height:1.4)),
    ]),
  );
}
