import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'booking_backend.dart';
import 'admin_panel.dart';

const _liveAccent = Color(0xFFB9C8D8);
const _liveMuted = Color(0xFFCBD5E1);
const _livePanel = Color(0x66131B27);
const _liveBg = Color(0xFF080B10);



class LiveGuestPage extends StatefulWidget {
  final bool wide;
  const LiveGuestPage({super.key,required this.wide});
  @override State<LiveGuestPage> createState()=>_LiveGuestPageState();
}
class _LiveGuestPageState extends State<LiveGuestPage> {
  bool _loading=false;
  String? _error;
  List<Map<String,dynamic>> _items=[];
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    if(!BookingBackend.instance.configured){
      if(mounted)setState(()=>_error='Каталог временно недоступен. Сервер Booking Home ещё не подключён.');
      return;
    }
    if(mounted)setState(()=>_loading=true);
    try{
      // Home is a discovery page. Availability is checked after opening an apartment.
      final rows=await BookingBackend.instance.apartments();
      final visible=rows;
      final stats=await BookingBackend.instance.apartmentReviewStats(visible.map((a)=>a['id'].toString()).toList());
      final byId={for(final x in stats)x['apartment_id'].toString():x};
      for(final a in visible){final r=byId[a['id'].toString()];a['average_rating']=r==null?null:r['average_rating'];a['review_count']=r==null?0:r['review_count'];}
      if(mounted)setState(()=>_items=visible);
    }catch(e){
      if(mounted)setState(()=>_error='Не удалось загрузить апартаменты: $e');
    }finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _report(Map<String,dynamic> apartment)async{
    final reason=TextEditingController();
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      backgroundColor:_livePanel,title:const Text('Пожаловаться на объявление'),
      content:TextField(controller:reason,maxLines:4,decoration:const InputDecoration(labelText:'Причина жалобы')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Отправить'))],
    ));
    if(accepted==true){
      try{
        await BookingBackend.instance.submitListingReport(apartment['id'].toString(),reason.text.trim());
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Жалоба отправлена модераторам.')));
      }catch(e){
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить жалобу: $e')));
      }
    }
    reason.dispose();
  }
  Widget _listingCard(BuildContext context,Map<String,dynamic> apartment){
    final photos=(apartment['image_urls'] as List?)??const [];
    final cover=photos.isNotEmpty?photos.first.toString():'';
    final price=apartment['nightly_price']??0;
    return Card(
      color:_livePanel,clipBehavior:Clip.antiAlias,margin:EdgeInsets.zero,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:BorderSide(color:Colors.white.withValues(alpha:.10))),
      child:InkWell(
        onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>LiveBookingPage(
          apartment:apartment,
          arrival:DateTime.now().add(const Duration(days:1)),
          departure:DateTime.now().add(const Duration(days:3)),
          guests:2,
        ))),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          AspectRatio(
            aspectRatio:widget.wide?1.9:1.75,
            child:cover.isEmpty
              ?Container(color:const Color(0xFF171E29),child:const Center(child:Icon(Icons.apartment_rounded,size:52,color:_liveAccent)))
              :Image.network(cover,fit:BoxFit.cover,cacheWidth:1600,filterQuality:FilterQuality.high,
                errorBuilder:(_,__,___)=>Container(color:const Color(0xFF171E29),child:const Center(child:Icon(Icons.apartment_rounded,size:48,color:_liveAccent)))),
          ),
          Padding(padding:const EdgeInsets.fromLTRB(15,13,15,12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(apartment['title']?.toString()??'Апартаменты',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700)),
            const SizedBox(height:4),
            Text('${apartment['city']??''} · до ${apartment['max_guests']??2} гостей',style:const TextStyle(color:_liveMuted,fontSize:11)),
            const SizedBox(height:5),
            _ApartmentRatingLine(average:apartment['average_rating'],count:apartment['review_count']),
            const SizedBox(height:7),
            Text('$price ${apartment['currency']??'UZS'} / ночь',style:const TextStyle(color:_liveAccent,fontSize:14,fontWeight:FontWeight.w700)),
            if(photos.length>1)Padding(padding:const EdgeInsets.only(top:5),child:Text('${photos.length} фотографий · открыть галерею',style:const TextStyle(color:_liveMuted,fontSize:10))),
            Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>_report(apartment),child:const Text('Пожаловаться',style:TextStyle(color:_liveMuted,fontSize:10)))),
          ])),
        ]),
      ),
    );
  }
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,constraints){
    final wide=constraints.maxWidth>=760;
    final first=_items.isNotEmpty?_items.first: null;
    final heroPhotos=(first?['image_urls'] as List?)??const [];
    final heroImage=heroPhotos.isNotEmpty?heroPhotos.first.toString():'';
    return ListView(padding:EdgeInsets.fromLTRB(widget.wide?30:18,widget.wide?22:14,widget.wide?30:18,30),children:[
      if(first!=null)Container(
        height:wide?300:245,margin:const EdgeInsets.only(bottom:22),clipBehavior:Clip.antiAlias,
        decoration:BoxDecoration(borderRadius:BorderRadius.circular(27),border:Border.all(color:Colors.white.withValues(alpha:.12))),
        child:Stack(fit:StackFit.expand,children:[
          if(heroImage.isNotEmpty)Image.network(heroImage,fit:BoxFit.cover,cacheWidth:1800,errorBuilder:(_,__,___)=>const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[Color(0xFF34465B),Color(0xFF101722)])))),
          const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x11080B10),Color(0xE8080B10)],stops:[.15,1]))),
          Padding(padding:EdgeInsets.all(wide?27:20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('ЧАСТНЫЕ АПАРТАМЕНТЫ В УЗБЕКИСТАНЕ',style:TextStyle(color:Color(0xFFE2D0AE),fontSize:9,letterSpacing:1.35,fontWeight:FontWeight.w700)),
            const Spacer(),
            Text('Заселяйся.\nВыдыхай.',style:TextStyle(fontSize:wide?36:29,height:1.04,fontWeight:FontWeight.w800,letterSpacing:-.7)),
            const SizedBox(height:7),const Text('Пространство для вашего путешествия',style:TextStyle(color:Colors.white70,fontSize:12)),
            const SizedBox(height:14),
            Container(padding:const EdgeInsets.symmetric(horizontal:13,vertical:9),decoration:BoxDecoration(color:Color(0x66131B27),borderRadius:BorderRadius.circular(14),border:Border.all(color:Colors.white24)),child:Text((first['city']??'Узбекистан').toString()+'  ·  '+(first['nightly_price']??0).toString()+' '+(first['currency']??'UZS').toString()+' / ночь',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w600))),
          ])),
        ]),
      ),
      Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Апартаменты',style:TextStyle(fontSize:widget.wide?36:28,fontWeight:FontWeight.w700,letterSpacing:-.5)),
          const SizedBox(height:5),const Text('Частные апартаменты по всему Узбекистану',style:TextStyle(color:_liveMuted,fontSize:12)),
        ])),
        if(_items.isNotEmpty)Text(_items.length.toString()+' объекта',style:const TextStyle(color:_liveAccent,fontSize:10)),
      ]),
      const SizedBox(height:19),
      if(_loading)const Center(child:Padding(padding:EdgeInsets.all(30),child:CircularProgressIndicator(color:_liveAccent)))
      else if(_error!=null)Column(children:[Text(_error!,style:const TextStyle(color:_liveMuted)),const SizedBox(height:10),OutlinedButton.icon(onPressed:_load,icon:const Icon(Icons.refresh),label:const Text('Повторить'))])
      else if(_items.isEmpty)const Text('Опубликованных апартаментов пока нет.',style:TextStyle(color:_liveMuted))
      else GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:_items.length,
        gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:wide?3:2,crossAxisSpacing:10,mainAxisSpacing:12,childAspectRatio:wide?1.08:.72),
        itemBuilder:(context,index)=>_listingCard(context,_items[index]),
      ),
    ]);
  });
}

class LiveBookingPage extends StatefulWidget {
  final Map<String,dynamic> apartment;final DateTime arrival,departure;final int guests;
  const LiveBookingPage({super.key,required this.apartment,required this.arrival,required this.departure,required this.guests});
  @override State<LiveBookingPage> createState()=>_LiveBookingPageState();
}
class _LiveBookingPageState extends State<LiveBookingPage>{
  late DateTime _in=widget.arrival,_out=widget.departure;
  late int _guests=widget.guests;
  List<Map<String,dynamic>> _services=[];
  final Set<String> _selected={};
  final _groceryItems=TextEditingController(),_groceryBudget=TextEditingController(),_guestWish=TextEditingController();
  bool _groceryEnabled=false;
  bool _driverPickup=false,_driverReturn=false,_cityDriver=false,_guide=false;
  String _pickupPoint='Аэропорт',_returnPoint='Аэропорт';
  DateTime _pickupDate=DateTime.now().add(const Duration(days:1)),_returnDate=DateTime.now().add(const Duration(days:3));
  TimeOfDay _pickupTime=const TimeOfDay(hour:12,minute:0),_returnTime=const TimeOfDay(hour:12,minute:0);
  final _pickupFlight=TextEditingController(),_cityRoute=TextEditingController(),_cityDuration=TextEditingController(text:'2');
  final _pickupPassengers=TextEditingController(text:'1'),_pickupLuggage=TextEditingController(text:'0');
  final _returnPassengers=TextEditingController(text:'1'),_returnLuggage=TextEditingController(text:'0');
  String _guideGender='Неважно';
  DateTime? _groceryDeadline;
  bool _loading=true,_sending=false;
  bool _availabilityChecked=false,_availabilityConflict=false;
  DateTime _guideDate=DateTime.now().add(const Duration(days:1));
  TimeOfDay _guideTime=const TimeOfDay(hour:10,minute:0),_cityTime=const TimeOfDay(hour:10,minute:0);
  final _guideDuration=TextEditingController(text:'3'),_guideLanguage=TextEditingController(text:'Русский'),_guideWishes=TextEditingController();
  String? _message;
  @override void initState(){super.initState();_groceryDeadline=DateTime(_in.year,_in.month,_in.day,9);_load();}
  @override void dispose(){_groceryItems.dispose();_groceryBudget.dispose();_guestWish.dispose();_pickupFlight.dispose();_pickupPassengers.dispose();_pickupLuggage.dispose();_returnPassengers.dispose();_returnLuggage.dispose();_cityRoute.dispose();_cityDuration.dispose();_guideDuration.dispose();_guideLanguage.dispose();_guideWishes.dispose();super.dispose();}
  Future<void> _pickGroceryDeadline()async{
    final t=await showTimePicker(context:context,initialTime:TimeOfDay.fromDateTime(_groceryDeadline??DateTime(_in.year,_in.month,_in.day,9)));
    if(t!=null&&mounted)setState(()=>_groceryDeadline=DateTime(_in.year,_in.month,_in.day,t.hour,t.minute));
  }
  String _ampm(TimeOfDay t){final hour=t.hourOfPeriod==0?12:t.hourOfPeriod;final minute=t.minute.toString().padLeft(2,'0');final period=t.period==DayPeriod.am?'AM':'PM';return '$hour:$minute $period';}
  Future<void> _pickStayDate(bool arrival)async{
    final current=arrival?_in:_out;
    final value=await showDatePicker(context:context,initialDate:current.isBefore(DateTime.now())?DateTime.now():current,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)));
    if(value==null||!mounted)return;
    BookingBackend.diagnosticEvent('ФОРМА · ИЗМЕНЕНИЕ','Дата ${arrival?'заезда':'выезда'} изменена');
    setState(()=>arrival?_in=value:_out=value);
    if(!_out.isAfter(_in))setState(()=>_out=_in.add(const Duration(days:1)));
    await _load();
  }
  Future<void> _pickTransferDate(bool pickup)async{
    final current=pickup?_pickupDate:_returnDate;
    final value=await showDatePicker(context:context,initialDate:current.isBefore(DateTime.now())?DateTime.now():current,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)));
    if(value!=null&&mounted)setState(()=>pickup?_pickupDate=value:_returnDate=value);
  }
  Future<void> _pickTransferTime(bool pickup)async{
    final value=await showTimePicker(context:context,initialTime:pickup?_pickupTime:_returnTime);
    if(value!=null&&mounted)setState(()=>pickup?_pickupTime=value:_returnTime=value);
  }
  Future<void> _pickGuideDate()async{
    final value=await showDatePicker(context:context,initialDate:_guideDate.isBefore(DateTime.now())?DateTime.now():_guideDate,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)));
    if(value!=null&&mounted)setState(()=>_guideDate=value);
  }
  Future<void> _pickExtraTime({required bool city})async{
    final value=await showTimePicker(context:context,initialTime:city?_cityTime:_guideTime);
    if(value!=null&&mounted)setState(()=>city?_cityTime=value:_guideTime=value);
  }
  Future<void> _load()async{
    if(mounted)setState(()=>_loading=true);
    try{
      final busy=await BookingBackend.instance.busyDates(widget.apartment['id'].toString(),_in,_out);
      final conflict=busy.any((b){final start=DateTime.tryParse(b['check_in'].toString());final end=DateTime.tryParse(b['check_out'].toString());return start!=null&&end!=null&&start.isBefore(_out)&&end.isAfter(_in);});
      if(mounted)setState((){_availabilityChecked=true;_availabilityConflict=conflict;_message=conflict?'На выбранные даты есть занятый период. Выберите другие даты.':null;});
    }catch(e){if(mounted)setState((){_availabilityChecked=false;_availabilityConflict=false;_message='Не удалось проверить доступность: $e';});}
    try{
      final services=await BookingBackend.instance.availableServices();
      if(mounted)setState(()=>_services=services.where((s)=>s['owner_id']==null||s['owner_id']==widget.apartment['owner_id']).toList());
    }catch(e){if(mounted&&_message==null)setState(()=>_message='Не удалось загрузить дополнительные услуги: $e');}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  String _date(DateTime d)=>d.toIso8601String().substring(0,10);
  int get _nights=>_out.difference(_in).inDays;
  int get _base=>(widget.apartment['nightly_price'] as num? ?? 0).toInt()*_nights;
  int get _extras=>_services.where((s)=>_selected.contains(s['id'].toString())).fold(0,(sum,s)=>sum+((s['price'] as num? ?? 0).toInt()));
  Future<void> _submit()async{
    BookingBackend.diagnosticEvent('БРОНИРОВАНИЕ · ПОПЫТКА', 'apartment_id=${widget.apartment['id']}; guests=$_guests; nights=$_nights; extras=${_selected.length}; grocery=$_groceryEnabled; pickup=$_driverPickup; return=$_driverReturn; city_driver=$_cityDriver; guide=$_guide');
    if(_out.isBefore(_in)||_out.isAtSameMomentAs(_in)){BookingBackend.diagnosticEvent('ДЕЙСТВИЕ · НЕ ВЫПОЛНЕНО','Бронирование: неверный диапазон дат');setState(()=>_message='Проверьте даты проживания.');return;}
    if(!_availabilityChecked){BookingBackend.diagnosticEvent('ДЕЙСТВИЕ · НЕ ВЫПОЛНЕНО','Бронирование: доступность не подтверждена');setState(()=>_message='Сначала необходимо успешно проверить доступность апартаментов.');return;}
    if(_availabilityConflict){BookingBackend.diagnosticEvent('ДЕЙСТВИЕ · НЕ ВЫПОЛНЕНО','Бронирование: даты заняты');setState(()=>_message='На выбранные даты есть занятый период. Выберите другие даты.');return;}
    if(_guests>(widget.apartment['max_guests'] as num? ?? 20).toInt()){BookingBackend.diagnosticEvent('ДЕЙСТВИЕ · НЕ ВЫПОЛНЕНО','Бронирование: превышена вместимость');setState(()=>_message='Количество гостей превышает вместимость апартаментов.');return;}
    if(_driverPickup&&_pickupFlight.text.trim().isEmpty){BookingBackend.diagnosticEvent('ВАЛИДАЦИЯ · ОШИБКА','Трансфер по прибытии: не указан рейс и маршрут');setState(()=>_message='Для встречи укажите номер рейса и маршрут, например: 808 Москва — Бухара.');return;}
    if(_driverPickup){final people=int.tryParse(_pickupPassengers.text),bags=int.tryParse(_pickupLuggage.text);if(people==null||people<1||people>20||bags==null||bags<0||bags>30){BookingBackend.diagnosticEvent('ВАЛИДАЦИЯ · ОШИБКА','Трансфер по прибытии: проверьте число пассажиров и багажа');setState(()=>_message='Для встречи укажите от 1 до 20 пассажиров и от 0 до 30 чемоданов.');return;}}
    if(_driverReturn){final people=int.tryParse(_returnPassengers.text),bags=int.tryParse(_returnLuggage.text);if(people==null||people<1||people>20||bags==null||bags<0||bags>30){BookingBackend.diagnosticEvent('ВАЛИДАЦИЯ · ОШИБКА','Обратный трансфер: проверьте число пассажиров и багажа');setState(()=>_message='Для обратной поездки укажите от 1 до 20 пассажиров и от 0 до 30 чемоданов.');return;}}
    if(_cityDriver){final hours=int.tryParse(_cityDuration.text);if(_cityRoute.text.trim().isEmpty||hours==null||hours<1||hours>24){BookingBackend.diagnosticEvent('ВАЛИДАЦИЯ · ОШИБКА','Запрос городского водителя: маршрут или длительность не заполнены корректно');setState(()=>_message='Для поездки по городу укажите маршрут и продолжительность от 1 до 24 часов.');return;}}
    if(_guide){final hours=int.tryParse(_guideDuration.text);if(hours==null||hours<1||hours>12||_guideLanguage.text.trim().isEmpty){BookingBackend.diagnosticEvent('ВАЛИДАЦИЯ · ОШИБКА','Запрос гида: язык или длительность не заполнены корректно');setState(()=>_message='Укажите язык экскурсии и продолжительность от 1 до 12 часов.');return;}}
    final groceryItems=<Map<String,dynamic>>[];
    if(_groceryEnabled){
      try{
        for(final line in _groceryItems.text.split(RegExp(r'\r?\n'))){
          final row=line.trim();if(row.isEmpty)continue;
          final parts=row.split('|').map((v)=>v.trim()).toList();
          if(parts.isEmpty||parts[0].isEmpty)throw Exception('Укажите название товара');
          final qty=parts.length>1?double.tryParse(parts[1].replaceAll(',','.'))??1:1;
          if(qty<=0||qty>100)throw Exception('Проверьте количество товаров');
          groceryItems.add({'name':parts[0],'quantity':qty});
        }
        if(groceryItems.isEmpty)throw Exception('Добавьте хотя бы один товар в список продуктов');
      }catch(e){BookingBackend.diagnosticEvent('ВАЛИДАЦИЯ · ОШИБКА','Список продуктов: ${e.runtimeType}');setState(()=>_message=e.toString().replaceFirst('Exception: ',''));return;}
    }
    BookingBackend.diagnosticEvent('БРОНИРОВАНИЕ · ОТПРАВКА','Все проверки пройдены; отправка заявки владельцу');
    setState(()=>_sending=true);
    try{
      final id=await BookingBackend.instance.createBooking(widget.apartment['id'].toString(),DateTime.parse(_date(_in)),DateTime.parse(_date(_out)),_guests);
      if(_guestWish.text.trim().isNotEmpty){
        await BookingBackend.instance.createGeneralWish(id,_guestWish.text.trim());
      }
      for(final service in _services.where((s)=>_selected.contains(s['id'].toString()))){
        await BookingBackend.instance.addReservationService(id,service['id'].toString());
      }
      if(_groceryEnabled){
        await BookingBackend.instance.createGroceryOrder(id,groceryItems,deadline:_groceryDeadline,budget:int.tryParse(_groceryBudget.text.replaceAll(' ','')));
      }
      final wishes=<Map<String,dynamic>>[];
      if(_driverPickup)wishes.add({'category':'driver_transfer','details':{'direction':'pickup','point':_pickupPoint,'date':_date(_pickupDate),'time':_ampm(_pickupTime),'flight_or_train':_pickupFlight.text.trim(),'passengers':int.parse(_pickupPassengers.text),'luggage_count':int.parse(_pickupLuggage.text)}});
      if(_driverReturn)wishes.add({'category':'driver_transfer','details':{'direction':'return','point':_returnPoint,'date':_date(_returnDate),'time':_ampm(_returnTime),'passengers':int.parse(_returnPassengers.text),'luggage_count':int.parse(_returnLuggage.text)}});
      if(_cityDriver)wishes.add({'category':'driver_city','details':{'route':_cityRoute.text.trim(),'duration_hours':int.tryParse(_cityDuration.text)??2,'date':_date(_pickupDate),'time':_ampm(_cityTime)}});
      if(_guide)wishes.add({'category':'guide','details':{'date':_date(_guideDate),'time':_ampm(_guideTime),'duration_hours':int.tryParse(_guideDuration.text)??3,'language':_guideLanguage.text.trim(),'gender_preference':_guideGender,'wishes':_guideWishes.text.trim()}});
      if(wishes.isNotEmpty)await BookingBackend.instance.createWishRequests(id,wishes);
      BookingBackend.diagnosticEvent('БРОНИРОВАНИЕ · УСПЕХ','Заявка создана; id=$id; extras=${_selected.length}; wishes=${wishes.length}; grocery=$_groceryEnabled');
      if(!mounted)return;
      showDialog<void>(context:context,builder:(c)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Заявка отправлена'),content:Text('Номер бронирования: $id\nВладелец получит запрос. После подтверждения владельцем вы сможете подтвердить итоговый заказ и оплатить в течение 15 минут.'),actions:[TextButton(onPressed:()=>Navigator.popUntil(c,(r)=>r.isFirst),child:const Text('Готово'))]));
    }catch(e){BookingBackend.diagnosticEvent('БРОНИРОВАНИЕ · НЕ УДАЛОСЬ','${e.runtimeType}');if(mounted)setState(()=>_message='Не удалось отправить бронирование: $e');}
    finally{if(mounted)setState(()=>_sending=false);}
  }
  @override Widget build(BuildContext context){
    final photos=(widget.apartment['image_urls'] as List?)??const [];
    final amenities=(widget.apartment['amenities'] as List?)??const [];
    final description=widget.apartment['description']?.toString().trim()??'';
    return Scaffold(
      backgroundColor:Colors.transparent,
      appBar:AppBar(title:const Text('Бронирование'),backgroundColor:Colors.transparent),
      body:Center(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:980),
        child:ListView(padding:const EdgeInsets.fromLTRB(18,10,18,30),children:[
          if(photos.isNotEmpty)SizedBox(
            height:MediaQuery.sizeOf(context).width>=850?330:230,
            child:ClipRRect(
              borderRadius:BorderRadius.circular(22),
              child:PageView.builder(
                itemCount:photos.length,
                itemBuilder:(context,index)=>Image.network(
                  photos[index].toString(),fit:BoxFit.cover,cacheWidth:1800,filterQuality:FilterQuality.high,
                  errorBuilder:(_,__,___)=>Container(color:const Color(0xFF171E29),child:const Center(child:Icon(Icons.broken_image_outlined,color:_liveAccent,size:42))),
                ),
              ),
            ),
          ),
          if(photos.length>1)Padding(padding:const EdgeInsets.only(top:7,bottom:7),child:Text('${photos.length} фотографий · листайте влево и вправо',textAlign:TextAlign.center,style:const TextStyle(color:_liveMuted,fontSize:10))),
          Text(widget.apartment['title']?.toString()??'Апартаменты',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w700,letterSpacing:-.4)),
          Text('${widget.apartment['city']??''} · до ${widget.apartment['max_guests']??2} гостей',style:const TextStyle(color:_liveMuted)),
          if(description.isNotEmpty)Padding(padding:const EdgeInsets.only(top:10),child:Text(description,style:const TextStyle(color:_liveMuted,fontSize:13,height:1.45))),
          if(amenities.isNotEmpty)...[
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 7),
              child: Text('ВКЛЮЧЕНО', style: TextStyle(color: _liveMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
            ),
            Wrap(spacing:7,runSpacing:7,children:amenities.map((item)=>Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:7),decoration:BoxDecoration(color:_livePanel,borderRadius:BorderRadius.circular(18),border:Border.all(color:Colors.white12)),child:Text(item.toString(),style:const TextStyle(color:_liveMuted,fontSize:10)))).toList()),
          ],
          const SizedBox(height:13),
          Card(color:_livePanel,child:Padding(padding:const EdgeInsets.all(13),child:Column(children:[
            Row(children:[
              Expanded(child:InkWell(onTap:()=>_pickStayDate(true),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Заезд',style:TextStyle(color:_liveMuted,fontSize:10)),Text(_date(_in),style:const TextStyle(fontWeight:FontWeight.w700))]))),
              const SizedBox(width:12),
              Expanded(child:InkWell(onTap:()=>_pickStayDate(false),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Выезд',style:TextStyle(color:_liveMuted,fontSize:10)),Text(_date(_out),style:const TextStyle(fontWeight:FontWeight.w700))]))),
            ]),
            const Divider(color:Colors.white12,height:22),
            Row(children:[
              const Expanded(child:Text('Количество гостей',style:TextStyle(color:_liveMuted))),
              IconButton(onPressed:_guests>1?()=>setState(()=>_guests--):null,icon:const Icon(Icons.remove_circle_outline,color:_liveAccent)),
              Text('$_guests',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:16)),
              IconButton(onPressed:_guests<(widget.apartment['max_guests'] as num? ?? 20).toInt()?()=>setState(()=>_guests++):null,icon:const Icon(Icons.add_circle_outline,color:_liveAccent)),
            ]),
            Text('$_nights ночей',style:const TextStyle(color:_liveMuted,fontSize:11)),
          ]))),
          const SizedBox(height:14),
          const Text('ДЕТАЛИ СЕРВИСА',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:13,letterSpacing:1)),
          const SizedBox(height:5),
          const Text('Укажите детали, которые помогут подготовить апартаменты к вашему приезду. Владелец увидит ваши пожелания.',style:TextStyle(color:_liveMuted,fontSize:11)),
          const SizedBox(height:8),
          TextField(
            controller:_guestWish,minLines:3,maxLines:6,maxLength:2000,
            textCapitalization:TextCapitalization.sentences,
            decoration:const InputDecoration(
              hintText:'Например: нам понадобится рабочее место, дополнительное одеяло или раннее заселение...',
              filled:true,border:OutlineInputBorder(borderRadius:BorderRadius.all(Radius.circular(16))),
            ),
          ),
          const SizedBox(height:12),
          const Text('ДОПОЛНИТЕЛЬНЫЕ УСЛУГИ',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:13,letterSpacing:1)),
          const Text('Магазин, водитель, гид и услуги владельца. Это отдельные запросы, не заменяющие ваши личные пожелания.',style:TextStyle(color:_liveMuted,fontSize:11)),

    Card(color:_livePanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('ПРОДУКТЫ К ПРИЕЗДУ',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:11)),
      SwitchListTile(contentPadding:EdgeInsets.zero,value:_groceryEnabled,onChanged:(v){setState(()=>_groceryEnabled=v);BookingBackend.diagnosticEvent('ВЫБОР УСЛУГИ','Продукты к приезду: $v');},activeColor:_liveAccent,title:const Text('Подготовить продукты к приезду')),
      if(_groceryEnabled)...[
        TextField(controller:_groceryItems,minLines:2,maxLines:5,decoration:const InputDecoration(hintText:'Молоко | 2\\nВода | 6\\nХлеб | 1',helperText:'Товар | количество. Проверка по каталогу OptoGo.')),
        TextField(controller:_groceryBudget,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Бюджет, UZS (необязательно)')),
        TextButton.icon(onPressed:_pickGroceryDeadline,icon:const Icon(Icons.schedule,color:_liveAccent),label:Text('Подготовить к: ${_groceryDeadline==null?'время не задано':_groceryDeadline!.toString().substring(0,16)}')),
      ],
      const Divider(color:Colors.white12),
      const Text('ВОДИТЕЛЬ',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:11)),
      SwitchListTile(contentPadding:EdgeInsets.zero,value:_driverPickup,onChanged:(v){setState(()=>_driverPickup=v);BookingBackend.diagnosticEvent('ВЫБОР УСЛУГИ','Встреча по прибытии: $v');},title:const Text('Встретить по прибытии')),
      if(_driverPickup)...[
        DropdownButtonFormField<String>(value:_pickupPoint,decoration:const InputDecoration(labelText:'Место встречи'),items:['Аэропорт','Железнодорожный вокзал','Автовокзал'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>_pickupPoint=v??'Аэропорт')),
        TextButton(onPressed:()=>_pickTransferDate(true),child:Text('Дата: ${_date(_pickupDate)}')),
        TextButton(onPressed:()=>_pickTransferTime(true),child:Text('Время: ${_ampm(_pickupTime)}')),
        TextField(controller:_pickupFlight,decoration:const InputDecoration(labelText:'Номер рейса и маршрут (например, 808 Москва — Бухара)')),
        TextField(controller:_pickupPassengers,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Количество пассажиров')),
        TextField(controller:_pickupLuggage,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Количество чемоданов')), 
      ],
      SwitchListTile(contentPadding:EdgeInsets.zero,value:_driverReturn,onChanged:(v){setState(()=>_driverReturn=v);BookingBackend.diagnosticEvent('ВЫБОР УСЛУГИ','Обратный трансфер: $v');},title:const Text('Отвезти после окончания поездки')),
      if(_driverReturn)...[
        DropdownButtonFormField<String>(value:_returnPoint,decoration:const InputDecoration(labelText:'Куда отвезти'),items:['Аэропорт','Железнодорожный вокзал','Автовокзал'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>_returnPoint=v??'Аэропорт')),
        TextButton(onPressed:()=>_pickTransferDate(false),child:Text('Дата: ${_date(_returnDate)}')),
        TextButton(onPressed:()=>_pickTransferTime(false),child:Text('Время: ${_ampm(_returnTime)}')),
        TextField(controller:_returnPassengers,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Количество пассажиров')),
        TextField(controller:_returnLuggage,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Количество чемоданов')), 
      ],
      SwitchListTile(contentPadding:EdgeInsets.zero,value:_cityDriver,onChanged:(v){setState(()=>_cityDriver=v);BookingBackend.diagnosticEvent('ВЫБОР УСЛУГИ','Автомобиль с водителем: $v');},title:const Text('Автомобиль с водителем по городу')),
      if(_cityDriver)...[
        TextField(controller:_cityRoute,decoration:const InputDecoration(labelText:'Маршрут / места посещения')),
        TextButton(onPressed:()=>_pickTransferDate(true),child:Text('Дата поездки: ${_date(_pickupDate)}')),
        TextButton(onPressed:()=>_pickExtraTime(city:true),child:Text('Время начала: ${_ampm(_cityTime)}')),
        TextField(controller:_cityDuration,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Продолжительность, часов')),
      ],
      const Divider(color:Colors.white12),
      const Text('ГИД',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:11)),
      SwitchListTile(contentPadding:EdgeInsets.zero,value:_guide,onChanged:(v){setState(()=>_guide=v);BookingBackend.diagnosticEvent('ВЫБОР УСЛУГИ','Гид: $v');},title:const Text('Заказать гида')),
      if(_guide)...[
        TextButton(onPressed:_pickGuideDate,child:Text('Дата экскурсии: ${_date(_guideDate)}')),
        TextButton(onPressed:()=>_pickExtraTime(city:false),child:Text('Время начала: ${_ampm(_guideTime)}')),
        TextField(controller:_guideDuration,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Продолжительность, часов')),
        DropdownButtonFormField<String>(value:_guideGender,decoration:const InputDecoration(labelText:'Предпочтение по полу гида'),items:['Неважно','Женщина','Мужчина'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>_guideGender=v??'Неважно')),
        TextField(controller:_guideLanguage,decoration:const InputDecoration(labelText:'Язык экскурсии')), 
        TextField(controller:_guideWishes,maxLines:2,decoration:const InputDecoration(labelText:'Пожелания к экскурсии')),
      ],
    ]))),
    const SizedBox(height:8),const Text('ДОПОЛНИТЕЛЬНЫЕ УСЛУГИ ВЛАДЕЛЬЦА',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:10,letterSpacing:1)),
    if(_loading)const Center(child:CircularProgressIndicator(color:_liveAccent))
    else if(_services.isEmpty)const Text('Дополнительные услуги пока не опубликованы владельцем.',style:TextStyle(color:_liveMuted))
    else ..._services.map((s)=>CheckboxListTile(value:_selected.contains(s['id'].toString()),onChanged:(v){setState(()=>v==true?_selected.add(s['id'].toString()):_selected.remove(s['id'].toString()));BookingBackend.diagnosticEvent('ВЫБОР УСЛУГИ ВЛАДЕЛЬЦА','service_id=${s['id']}; selected=${v==true}');},activeColor:_liveAccent,title:Text(s['name']?.toString()??'Услуга'),subtitle:Text('${s['price']} ${s['currency']??'UZS'}',style:const TextStyle(color:_liveMuted)),contentPadding:EdgeInsets.zero)),
    const Divider(color:Colors.white12,height:25),
    const Divider(color:Colors.white12,height:25),
    ApartmentReviewsSection(apartmentId:widget.apartment['id'].toString()),
    const Divider(color:Colors.white12,height:25),
    _sum('Проживание','$_base UZS'),_sum('Услуги','$_extras UZS'),
    _sum('Итого','${_base+_extras} UZS',strong:true),
    if(_message!=null)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(_message!,style:const TextStyle(color:Colors.orangeAccent))),
    const SizedBox(height:12),
    FilledButton(onPressed:_sending||_loading?null:_submit,style:FilledButton.styleFrom(backgroundColor:_liveAccent,foregroundColor:_liveBg,padding:const EdgeInsets.all(15)),child:_sending?const CircularProgressIndicator(color:_liveBg):const Text('Отправить запрос владельцу')),
    const Text('Бронирование подтверждается владельцем. После подтверждения действует 15-минутный срок оплаты.',textAlign:TextAlign.center,style:TextStyle(color:_liveMuted,fontSize:10)),
        ]),
      )),
    );
  }
  Widget _sum(String title,String value,{bool strong=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[Text(title,style:TextStyle(fontWeight:strong?FontWeight.bold:FontWeight.normal,color:strong?_liveAccent:null)),const Spacer(),Text(value,style:TextStyle(fontWeight:FontWeight.bold,color:strong?_liveAccent:null))]));
}

class OwnerListingsPage extends StatefulWidget {
  const OwnerListingsPage({super.key});
  @override State<OwnerListingsPage> createState()=>_OwnerListingsPageState();
}
class _OwnerListingsPageState extends State<OwnerListingsPage>{
  final _title=TextEditingController(),_city=TextEditingController(text:'Бухара'),_address=TextEditingController(),_description=TextEditingController(),_price=TextEditingController(),_guests=TextEditingController(text:'2'),_photos=TextEditingController(),_amenities=TextEditingController();
  bool _loading=false;String? _message;List<Map<String,dynamic>> _items=[];
  @override void initState(){super.initState();_load();}
  @override void dispose(){_title.dispose();_city.dispose();_address.dispose();_description.dispose();_price.dispose();_guests.dispose();_photos.dispose();_amenities.dispose();super.dispose();}
  Future<void> _load()async{setState(()=>_loading=true);try{final x=await BookingBackend.instance.ownerApartments();final stats=await BookingBackend.instance.apartmentReviewStats(x.map((a)=>a['id'].toString()).toList());final byId={for(final r in stats)r['apartment_id'].toString():r};for(final a in x){final r=byId[a['id'].toString()];a['average_rating']=r==null?null:r['average_rating'];a['review_count']=r==null?0:r['review_count'];}if(mounted)setState(()=>_items=x);}catch(e){if(mounted)setState(()=>_message='Ошибка загрузки объектов: $e');}finally{if(mounted)setState(()=>_loading=false);}}
  Future<void> _create()async{
    final price=int.tryParse(_price.text.trim());final guests=int.tryParse(_guests.text.trim());
    if(_title.text.trim().isEmpty||_city.text.trim().isEmpty||_address.text.trim().isEmpty||price==null||price<1||guests==null||guests<1){setState(()=>_message='Заполните название, город, адрес, цену и вместимость корректно.');return;}
    setState(()=>_loading=true);
    try{
      await BookingBackend.instance.createApartment(title:_title.text,city:_city.text,address:_address.text,description:_description.text,nightlyPrice:price,maxGuests:guests,imageUrls:_photos.text.split(RegExp(r'[\n,;]+')).map((e)=>e.trim()).where((e)=>e.startsWith('https://')).toList(),amenities:_amenities.text.split(RegExp(r'[,;\n]+')).map((e)=>e.trim()).where((e)=>e.isNotEmpty).toList());
      _title.clear();_address.clear();_description.clear();_price.clear();_photos.clear();_amenities.clear();
      setState(()=>_message='Объект сохранён как черновик. Проверьте информацию и опубликуйте его.');
      await _load();
    }catch(e){if(mounted)setState(()=>_message='Не удалось создать объект: $e');}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _edit(Map<String,dynamic> a)async{
    final title=TextEditingController(text:a['title']?.toString()??'');
    final city=TextEditingController(text:a['city']?.toString()??'');
    final address=TextEditingController(text:a['address']?.toString()??'');
    final description=TextEditingController(text:a['description']?.toString()??'');
    final price=TextEditingController(text:a['nightly_price']?.toString()??'');
    final guests=TextEditingController(text:a['max_guests']?.toString()??'2');
    final photos=List<String>.from((a['image_urls'] as List?)?.map((e)=>e.toString())??const []);
    final amenities=TextEditingController(text:((a['amenities'] as List?)??const []).join(', '));
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Изменить объявление'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:title,decoration:const InputDecoration(labelText:'Название')),
      TextField(controller:city,decoration:const InputDecoration(labelText:'Город')),
      TextField(controller:address,decoration:const InputDecoration(labelText:'Адрес')),
      TextField(controller:description,maxLines:3,decoration:const InputDecoration(labelText:'Описание')),
      TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Цена за ночь UZS')),
      TextField(controller:guests,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Максимум гостей')),
      TextField(controller:amenities,maxLines:2,decoration:const InputDecoration(labelText:'Удобства через запятую (Wi-Fi, кондиционер, кухня...)')),
      const SizedBox(height:8),
      Align(alignment:Alignment.centerLeft,child:Text('Фотографии: ${photos.length}',style:const TextStyle(color:_liveAccent,fontWeight:FontWeight.bold))),
      Wrap(spacing:6,runSpacing:6,children:photos.asMap().entries.map((entry)=>SizedBox(width:92,child:Column(children:[ClipRRect(borderRadius:BorderRadius.circular(8),child:Image.network(entry.value,width:88,height:66,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox(width:88,height:66,child:Icon(Icons.broken_image)))),Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(visualDensity:VisualDensity.compact,onPressed:entry.key==0?null:(){setDialog((){final x=photos.removeAt(entry.key);photos.insert(entry.key-1,x);});},icon:const Icon(Icons.arrow_back,size:16)),IconButton(visualDensity:VisualDensity.compact,onPressed:()async{final url=photos[entry.key];try{await BookingBackend.instance.deleteApartmentPhoto(url);}catch(_){}if(ctx.mounted)setDialog(()=>photos.remove(url));},icon:const Icon(Icons.delete_outline,size:16,color:Colors.redAccent)),IconButton(visualDensity:VisualDensity.compact,onPressed:entry.key==photos.length-1?null:(){setDialog((){final x=photos.removeAt(entry.key);photos.insert(entry.key+1,x);});},icon:const Icon(Icons.arrow_forward,size:16))])]))).toList()),
      Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()async{try{final picked=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:84,maxWidth:1920);if(picked==null)return;final url=await BookingBackend.instance.uploadApartmentPhoto(a['id'].toString(),await picked.readAsBytes(),picked.name);if(ctx.mounted)setDialog(()=>photos.add(url));}catch(e){if(mounted)setState(()=>_message='Не удалось загрузить фото: $e');}},icon:const Icon(Icons.add_a_photo_outlined,color:_liveAccent),label:const Text('Добавить фото'))),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:()async{
      final p=int.tryParse(price.text),g=int.tryParse(guests.text);
      if(title.text.trim().isEmpty||city.text.trim().isEmpty||p==null||p<1||g==null||g<1)return;
      try{
        await BookingBackend.instance.updateApartment(a['id'].toString(),{'title':title.text.trim(),'city':city.text.trim(),'address':address.text.trim(),'description':description.text.trim(),'nightly_price':p,'max_guests':g,'image_urls':photos,'amenities':amenities.text.split(RegExp(r'[,;\n]+')).map((e)=>e.trim()).where((e)=>e.isNotEmpty).toList(),'active':false,'review_status':'pending_review'});
        if(ctx.mounted)Navigator.pop(ctx);await _load();
      }catch(e){if(mounted)setState(()=>_message='Не удалось изменить объявление: $e');}
    },child:const Text('Сохранить'))])));
    title.dispose();city.dispose();address.dispose();description.dispose();price.dispose();guests.dispose();amenities.dispose();
  }
  Future<void> _publish(Map<String,dynamic> a,bool submitReview)async{try{await BookingBackend.instance.updateApartment(a['id'].toString(),{'active':false,'review_status':submitReview?'pending_review':'draft'});if(mounted)setState(()=>_message=submitReview?'Объявление отправлено на модерацию.':'Объявление снято с публикации.');await _load();}catch(e){setState(()=>_message='Не удалось изменить публикацию: $e');}}
  Future<void> _preview(Map<String,dynamic> a)async{final photos=(a['image_urls'] as List?)??const [];await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_livePanel,title:Text(a['title']?.toString()??'Предпросмотр'),content:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[if(photos.isNotEmpty)SizedBox(height:170,child:PageView(children:photos.map((p)=>Image.network(p.toString(),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image))).toList())),Text('${a['city']??''} · ${a['nightly_price']} UZS / ночь'),const SizedBox(height:8),Text(a['description']?.toString()??''),const SizedBox(height:8),Text('Удобства: ${((a['amenities'] as List?)??const []).join(' · ')}',style:const TextStyle(color:_liveMuted))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Закрыть'))]));}
  Future<void> _delete(Map<String,dynamic> a)async{try{await BookingBackend.instance.deleteApartment(a['id'].toString());await _load();}catch(e){setState(()=>_message='Не удалось удалить объект: $e');}}
  Widget _field(TextEditingController c,String label,{int lines=1})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,maxLines:lines,decoration:InputDecoration(labelText:label,filled:true,fillColor:_livePanel,border:OutlineInputBorder(borderRadius:BorderRadius.circular(12)))));
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Мои объекты',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
    const Text('Создание, публикация и управление объявлениями',style:TextStyle(color:_liveMuted,fontSize:11)),
    const SizedBox(height:14),
    Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:_livePanel,borderRadius:BorderRadius.circular(18)),child:Column(children:[
      _field(_title,'Название объекта'),_field(_city,'Город'),_field(_address,'Адрес'),_field(_description,'Описание',lines:3),_field(_price,'Цена за ночь, UZS'),_field(_guests,'Максимум гостей'),_field(_photos,'HTTPS-ссылки на фотографии, каждая с новой строки',lines:2),_field(_amenities,'Удобства через запятую',lines:2),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:_loading?null:_create,style:FilledButton.styleFrom(backgroundColor:_liveAccent,foregroundColor:_liveBg),child:const Text('Сохранить объект'))),
    ])),
    if(_message!=null)Padding(padding:const EdgeInsets.all(8),child:Text(_message!,style:const TextStyle(color:_liveAccent,fontSize:11))),
    const SizedBox(height:12),
    if(_loading)const Center(child:CircularProgressIndicator(color:_liveAccent))
    else if(_items.isEmpty)const Text('Объявлений пока нет.',style:TextStyle(color:_liveMuted))
    else ..._items.map((a)=>Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:_livePanel,borderRadius:BorderRadius.circular(15),border:Border.all(color:Colors.white10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(a['title']?.toString()??'Объект',style:const TextStyle(fontWeight:FontWeight.bold)),
      Text('${a['city']} · ${a['nightly_price']} ${a['currency']} / ночь',style:const TextStyle(color:_liveMuted,fontSize:11)),
      _ApartmentRatingLine(average:a['average_rating'],count:a['review_count']),
      Text(a['active']==true?'Опубликовано':(a['review_status']=='pending_review'?'На проверке':(a['review_status']=='rejected'?'Отклонено':'Черновик')),style:TextStyle(color:a['active']==true?Colors.greenAccent:_liveAccent,fontSize:10)),
      Wrap(children:[TextButton(onPressed:()=>_edit(a),child:const Text('Изменить')),TextButton(onPressed:()=>_preview(a),child:const Text('Предпросмотр')),TextButton(onPressed:()=>_publish(a,a['active']!=true),child:Text(a['active']==true?'Снять с публикации':'Отправить на проверку')),TextButton(onPressed:()=>_delete(a),child:const Text('Удалить',style:TextStyle(color:Colors.redAccent)))])
    ]))),
  ]);
}

class LiveServicesPage extends StatefulWidget {
  const LiveServicesPage({super.key});
  @override State<LiveServicesPage> createState()=>_LiveServicesPageState();
}
class _LiveServicesPageState extends State<LiveServicesPage>{
  List<Map<String,dynamic>> _items=[];bool _loading=false;String? _message;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{setState(()=>_loading=true);try{final v=await BookingBackend.instance.ownerServices();if(mounted)setState(()=>_items=v);}catch(e){if(mounted)setState(()=>_message='Не удалось загрузить услуги: $e');}finally{if(mounted)setState(()=>_loading=false);}}
  Future<void> _edit({Map<String,dynamic>? item,String? preset})async{
    final name=TextEditingController(text:item?['name']?.toString()??preset??'');
    final desc=TextEditingController(text:item?['description']?.toString()??'');
    final price=TextEditingController(text:item?['price']?.toString()??'');
    bool enabled=item?['enabled']!=false;
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(backgroundColor:_livePanel,title:Text(item==null?'Новая услуга':'Изменить услугу'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:name,decoration:const InputDecoration(labelText:'Название')),
      TextField(controller:desc,decoration:const InputDecoration(labelText:'Описание')),
      TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Цена UZS')),
      SwitchListTile(value:enabled,onChanged:(v)=>setDialog(()=>enabled=v),title:const Text('Услуга доступна')),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:()async{
      final p=int.tryParse(price.text);if(name.text.trim().isEmpty||p==null||p<0)return;
      try{await BookingBackend.instance.saveService(id:item?['id']?.toString(),name:name.text,description:desc.text,price:p,enabled:enabled);if(ctx.mounted)Navigator.pop(ctx);await _load();}
      catch(e){if(mounted)setState(()=>_message='Ошибка сохранения: $e');}
    },child:const Text('Сохранить'))])));
    name.dispose();desc.dispose();price.dispose();
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Дополнительные услуги',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
    const Text('Каждая услуга имеет отдельную цену и доступность.',style:TextStyle(color:_liveMuted,fontSize:11)),
    const SizedBox(height:12),
    ...['Встреча и трансфер из аэропорта или вокзала','Отвоз в аэропорт или на вокзал','Поиск экскурсионного гида','Автомобиль с водителем для поездок по городу'].map((s)=>Padding(padding:const EdgeInsets.only(bottom:7),child:OutlinedButton.icon(onPressed:()=>_edit(preset:s),icon:const Icon(Icons.add,color:_liveAccent),label:Text('Добавить: $s')))),
    FilledButton.icon(onPressed:()=>_edit(),icon:const Icon(Icons.add),label:const Text('Добавить другую услугу'),style:FilledButton.styleFrom(backgroundColor:_liveAccent,foregroundColor:_liveBg)),
    if(_message!=null)Text(_message!,style:const TextStyle(color:Colors.orangeAccent)),
    if(_loading)const Center(child:CircularProgressIndicator(color:_liveAccent))
    else ..._items.map((s)=>Card(color:_livePanel,child:ListTile(title:Text(s['name']?.toString()??''),subtitle:Text('${s['price']} ${s['currency']??'UZS'} · ${s['enabled']==true?'доступна':'выключена'}',style:const TextStyle(color:_liveMuted)),trailing:Wrap(children:[IconButton(onPressed:()=>_edit(item:s),icon:const Icon(Icons.edit_outlined,color:_liveAccent)),IconButton(onPressed:()async{try{await BookingBackend.instance.deleteService(s['id'].toString());await _load();}catch(e){setState(()=>_message='Не удалось удалить услугу: $e');}},icon:const Icon(Icons.delete_outline,color:Colors.redAccent))]))))
  ]);
}

class PaymentDeadlineCountdown extends StatefulWidget {
  final DateTime deadline;
  const PaymentDeadlineCountdown({super.key,required this.deadline});
  @override State<PaymentDeadlineCountdown> createState()=>_PaymentDeadlineCountdownState();
}
class _PaymentDeadlineCountdownState extends State<PaymentDeadlineCountdown>{
  Timer? _timer;
  Duration _remaining=Duration.zero;
  @override void initState(){super.initState();_tick();_timer=Timer.periodic(const Duration(seconds:1),(_)=>_tick());}
  @override void didUpdateWidget(covariant PaymentDeadlineCountdown oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.deadline!=widget.deadline)_tick();
  }
  void _tick(){
    final next=widget.deadline.difference(DateTime.now());
    if(mounted)setState(()=>_remaining=next.isNegative?Duration.zero:next);
  }
  @override void dispose(){_timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context){
    if(_remaining==Duration.zero)return const Padding(
      padding:EdgeInsets.only(top:5),
      child:Text('Срок оплаты истёк · сервер освобождает даты',style:TextStyle(color:Colors.orangeAccent,fontSize:11,fontWeight:FontWeight.w600)),
    );
    final minutes=_remaining.inMinutes.toString().padLeft(2,'0');
    final seconds=(_remaining.inSeconds%60).toString().padLeft(2,'0');
    final urgent=_remaining.inSeconds<=120;
    return Padding(
      padding:const EdgeInsets.only(top:5),
      child:Row(children:[
        Icon(Icons.timer_outlined,size:14,color:urgent?Colors.orangeAccent:_liveAccent),
        const SizedBox(width:5),
        Text('Оплатить в течение $minutes:$seconds',style:TextStyle(color:urgent?Colors.orangeAccent:_liveAccent,fontSize:11,fontWeight:FontWeight.w700)),
      ]),
    );
  }
}

class LiveBookingListPage extends StatefulWidget {
  const LiveBookingListPage({super.key});
  @override State<LiveBookingListPage> createState()=>_LiveBookingListPageState();
}
class _LiveBookingListPageState extends State<LiveBookingListPage>{
  List<Map<String,dynamic>> _items=[],_grocery=[];bool _loading=false;String? _error;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{setState(()=>_loading=true);try{final values=await Future.wait([BookingBackend.instance.bookings(),BookingBackend.instance.guestGroceryOrders()]);if(mounted)setState((){_items=values[0];_grocery=values[1];});}catch(e){if(mounted)setState(()=>_error='Не удалось загрузить бронирования: $e');}finally{if(mounted)setState(()=>_loading=false);}}
  Future<void> _decideGroceryQuote(String id,bool accept)async{try{await BookingBackend.instance.guestDecideGroceryQuote(id,accept);await _load();final order=_grocery.firstWhere((g)=>g['id']==id,orElse:()=>{});final expired=order['quote_status']=='expired';if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(expired?'Цена устарела. Владелец должен проверить её заново.':accept?'Заказ продуктов добавлен к бронированию.':'Предложение отклонено.')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось обработать предложение: $e')));}}
  Future<void> _missingItem(String reservationId)async{
    final product=TextEditingController(),quantity=TextEditingController(text:'1'),details=TextEditingController();
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Не нашли нужный товар?'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Оставьте запрос. Booking Home уточнит возможность покупки и передаст его владельцу. Личный номер владельца не показывается.'),
        TextField(controller:product,decoration:const InputDecoration(labelText:'Название товара')),
        TextField(controller:quantity,decoration:const InputDecoration(labelText:'Количество')),
        TextField(controller:details,maxLines:2,decoration:const InputDecoration(labelText:'Бренд, размер или пожелания')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),
        FilledButton(onPressed:()async{try{
          await BookingBackend.instance.createGrocerySupportRequest(reservationId,product.text,quantity:quantity.text,details:details.text);
          if(ctx.mounted)Navigator.pop(ctx);
          if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Запрос отправлен в Booking Home.')));
        }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить запрос: $e')));}},child:const Text('Отправить'))]
    ));
    product.dispose();quantity.dispose();details.dispose();
  }
  Future<void> _supportContact()async{
    try{
      final s=await BookingBackend.instance.bookingHomeSupportContact();
      final phone=s['phone']?.toString()??'',wa=s['whatsapp_url']?.toString()??'',tg=s['telegram_url']?.toString()??'';
      if(phone.isEmpty&&wa.isEmpty&&tg.isEmpty){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Контакт Booking Home пока настраивается. Запрос можно отправить через форму.')));return;}
      if(!mounted)return;
      showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Связаться с Booking Home'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        if(phone.isNotEmpty)ListTile(leading:const Icon(Icons.call,color:_liveAccent),title:Text(phone),onTap:()async{await launchUrl(Uri(scheme:'tel',path:phone));}),
        if(wa.isNotEmpty)ListTile(leading:const Icon(Icons.chat,color:_liveAccent),title:const Text('WhatsApp'),onTap:()async{final u=Uri.tryParse(wa);if(u!=null)await launchUrl(u,mode:LaunchMode.externalApplication);}),
        if(tg.isNotEmpty)ListTile(leading:const Icon(Icons.send,color:_liveAccent),title:const Text('Telegram'),onTap:()async{final u=Uri.tryParse(tg);if(u!=null)await launchUrl(u,mode:LaunchMode.externalApplication);}),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Закрыть'))]));
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Не удалось загрузить контакты Booking Home.')));}
  }
  Future<void> _cancel(String id)async{
    try{await BookingBackend.instance.setBookingStatus(id,'cancelled');await _load();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отменить бронирование: $e')));}
  }
  Future<void> _pay(String id)async{
    try{
      final result=await BookingBackend.instance.createPaymeCheckout(id);
      final uri=Uri.tryParse(result['checkout_url']?.toString()??'');
      if(uri==null||!await launchUrl(uri,mode:LaunchMode.externalApplication)){
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Не удалось открыть страницу Payme')));
      }
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось начать оплату: $e')));}
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Мои бронирования',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
    IconButton(alignment:Alignment.centerLeft,onPressed:_load,icon:const Icon(Icons.refresh,color:_liveAccent)),
    if(_loading)const Center(child:CircularProgressIndicator(color:_liveAccent))
    else if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.orangeAccent))
    else if(_items.isEmpty)const Text('Бронирований пока нет.',style:TextStyle(color:_liveMuted))
    else ..._items.map((b)=>Card(color:_livePanel,child:ListTile(
      title:Text((b['apartments'] as Map?)?['title']?.toString()??'Бронирование'),
      subtitle:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${b['check_in']} → ${b['check_out']} · ${b['status']}\nИтого: ${b['total']} ${b['currency']} · Оплата: ${b['payment_status']}',style:const TextStyle(color:_liveMuted,fontSize:11)),if(b['status']=='confirmed'&&b['payment_status']!='paid'&&b['payment_deadline']!=null)PaymentDeadlineCountdown(deadline:DateTime.parse(b['payment_deadline'].toString()).toLocal()),Container(margin:const EdgeInsets.only(top:8,bottom:6),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.035),borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('ИТОГОВЫЙ ЗАКАЗ',style:TextStyle(color:_liveAccent,fontSize:9,fontWeight:FontWeight.bold,letterSpacing:1)),Text('Проживание: ${((b['total'] as num? ?? 0)-(b['services_total'] as num? ?? 0))} ${b['currency']}',style:const TextStyle(color:_liveMuted,fontSize:10)),Text('Принятые дополнительные услуги: ${b['services_total']??0} ${b['currency']}',style:const TextStyle(color:_liveMuted,fontSize:10)),Text('Общая сумма: ${b['total']} ${b['currency']}',style:const TextStyle(color:_liveAccent,fontSize:12,fontWeight:FontWeight.bold))])),..._grocery.where((g)=>g['reservation_id']==b['id']).map((g)=>GuestGrocerySelectionPanel(order:g,onChanged:_load)),GuestWishQuotePanel(reservationId:b['id'].toString(),onChanged:_load),GuestFinalOrderQuotePanel(reservationId:b['id'].toString(),onChanged:_load,onPay:()=>_pay(b['id'].toString()),canPay:b['status']=='confirmed'&&b['payment_status']!='paid'&&b['payment_deadline']!=null,isPaid:b['payment_status']=='paid',bookingStatus:b['status'].toString()), if(b['status']=='checked_out')GuestReviewPrompt(reservationId:b['id'].toString(),onChanged:_load)]),
      isThreeLine:true,
      trailing:Column(mainAxisSize:MainAxisSize.min,children:[
        IconButton(icon:const Icon(Icons.chat_bubble_outline,color:_liveAccent),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>LiveConversationPage(reservationId:b['id'].toString())))),
        if(b['status']=='requested'||b['status']=='confirmed')TextButton(onPressed:()=>_cancel(b['id'].toString()),child:const Text('Отменить')),
        if(b['status']=='requested'||b['status']=='confirmed')TextButton(onPressed:()=>_missingItem(b['id'].toString()),child:const Text('Не нашли нужный товар?')),
        if(b['status']=='requested'||b['status']=='confirmed')TextButton(onPressed:_supportContact,child:const Text('Связаться с Booking Home')),
        ..._grocery.where((g)=>g['reservation_id']==b['id']&&g['quote_status']=='pending_guest').map((g)=>Wrap(children:[TextButton(onPressed:()=>_decideGroceryQuote(g['id'].toString(),true),child:Text('Подтвердить ${g['customer_quote_total']} UZS')),TextButton(onPressed:()=>_decideGroceryQuote(g['id'].toString(),false),child:const Text('Отклонить цену'))]))
      ])
    )))
  ]);
}



class _ApartmentRatingLine extends StatelessWidget {
  final dynamic average; final dynamic count;
  const _ApartmentRatingLine({this.average,this.count});
  @override Widget build(BuildContext context){
    final n=(count as num? ?? 0).toInt();
    if(n==0)return const Text('Пока нет отзывов',style:TextStyle(color:_liveMuted,fontSize:10));
    return Row(children:[const Icon(Icons.star_rounded,color:Color(0xFFD6A84B),size:17),const SizedBox(width:3),Text((average as num? ?? 0).toStringAsFixed(1),style:const TextStyle(color:Color(0xFFD6A84B),fontWeight:FontWeight.bold,fontSize:12)),const SizedBox(width:5),Text('· $n отзывов',style:const TextStyle(color:_liveMuted,fontSize:10))]);
  }
}
class ApartmentReviewsSection extends StatefulWidget {
  final String apartmentId;
  const ApartmentReviewsSection({super.key,required this.apartmentId});
  @override State<ApartmentReviewsSection> createState()=>_ApartmentReviewsSectionState();
}
class _ApartmentReviewsSectionState extends State<ApartmentReviewsSection>{
  List<Map<String,dynamic>> _reviews=[];bool _loading=true;String? _error;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{final rows=await BookingBackend.instance.apartmentReviews(widget.apartmentId);if(mounted)setState(()=>_reviews=rows);}
    catch(e){if(mounted)setState(()=>_error=e.toString());}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('ОТЗЫВЫ ГОСТЕЙ',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:13,letterSpacing:1)),
    const SizedBox(height:8),
    if(_loading)const LinearProgressIndicator()
    else if(_error!=null)Text('Отзывы временно недоступны: $_error',style:const TextStyle(color:_liveMuted,fontSize:11))
    else if(_reviews.isEmpty)const Text('Пока нет отзывов об этих апартаментах.',style:TextStyle(color:_liveMuted,fontSize:11))
    else ..._reviews.map((r)=>Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_livePanel,borderRadius:BorderRadius.circular(14),border:Border.all(color:Colors.white10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[...List.generate(5,(i)=>Icon(Icons.star_rounded,size:16,color:i<(r['rating'] as num? ?? 0).toInt()?const Color(0xFFD6A84B):Colors.white24)),const Spacer(),Text((r['created_at']?.toString()??'').split('T').first,style:const TextStyle(color:_liveMuted,fontSize:9))]),
      const SizedBox(height:6),Text(r['body']?.toString()??'',style:const TextStyle(fontSize:12,height:1.4)),
      if((r['owner_reply']?.toString()??'').isNotEmpty)Container(margin:const EdgeInsets.only(top:9),padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.04),borderRadius:BorderRadius.circular(10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('ОТВЕТ ВЛАДЕЛЬЦА',style:TextStyle(color:_liveAccent,fontSize:9,fontWeight:FontWeight.bold)),Text(r['owner_reply'].toString(),style:const TextStyle(color:_liveMuted,fontSize:11))]))
    ]))),
  ]);
}
class GuestReviewPrompt extends StatefulWidget {
  final String reservationId; final VoidCallback onChanged;
  const GuestReviewPrompt({super.key,required this.reservationId,required this.onChanged});
  @override State<GuestReviewPrompt> createState()=>_GuestReviewPromptState();
}
class _GuestReviewPromptState extends State<GuestReviewPrompt>{
  bool _loading=true;String? _reviewId,_error;
  @override void initState(){super.initState();_check();}
  Future<void> _check()async{
    try{_reviewId=await BookingBackend.instance.guestReviewForReservation(widget.reservationId);}
    catch(e){_error=e.toString();}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _write()async{
    var rating=5;final body=TextEditingController();
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Оцените проживание'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Оценка относится только к этой квартире.',style:TextStyle(color:_liveMuted,fontSize:11)),
      Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(5,(i)=>IconButton(onPressed:()=>setDialog(()=>rating=i+1),icon:Icon(Icons.star_rounded,color:i<rating?const Color(0xFFD6A84B):Colors.white24,size:28)))),
      TextField(controller:body,minLines:3,maxLines:6,maxLength:2000,decoration:const InputDecoration(labelText:'Ваш отзыв',hintText:'Расскажите, как прошло проживание')),
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:()async{
      try{await BookingBackend.instance.submitApartmentReview(widget.reservationId,rating,body.text);if(ctx.mounted)Navigator.pop(ctx);if(mounted){setState(()=>_reviewId='submitted');ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Спасибо! Отзыв опубликован.')));widget.onChanged();}}
      catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить отзыв: $e')));}
    },child:const Text('Опубликовать'))])));
    body.dispose();
  }
  @override Widget build(BuildContext context){
    if(_loading)return const SizedBox.shrink();
    if(_error!=null)return Text('Не удалось проверить отзыв: $_error',style:const TextStyle(color:_liveMuted,fontSize:10));
    if(_reviewId!=null)return const Padding(padding:EdgeInsets.only(top:6),child:Text('★ Отзыв оставлен. Спасибо за вашу оценку!',style:TextStyle(color:_liveAccent,fontSize:11)));
    return Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:_write,icon:const Icon(Icons.star_outline,color:_liveAccent),label:const Text('Оставить отзыв о квартире')));
  }
}
class GuestGrocerySelectionPanel extends StatefulWidget {
  final Map<String,dynamic> order;
  final VoidCallback onChanged;
  const GuestGrocerySelectionPanel({super.key,required this.order,required this.onChanged});
  @override State<GuestGrocerySelectionPanel> createState()=>_GuestGrocerySelectionPanelState();
}
class _GuestGrocerySelectionPanelState extends State<GuestGrocerySelectionPanel>{
  bool _busy=false;
  Future<void> _select(bool value)async{
    setState(()=>_busy=true);
    try{await BookingBackend.instance.guestSelectGroceryQuote(widget.order['id'].toString(),value);widget.onChanged();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось изменить корзину: $e')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context){
    final order=widget.order;final accepted=order['quote_status']=='accepted';
    final products=(order['items'] as List? ?? const []);
    return Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(products.isNotEmpty)Padding(padding:const EdgeInsets.only(top:5),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:products.map((x)=>Row(children:[
        Icon(x['matched']==true?Icons.check_circle:Icons.cancel,color:x['matched']==true?Colors.greenAccent:Colors.redAccent,size:14),
        const SizedBox(width:6),Expanded(child:Text('${x['name']} × ${x['quantity']}',style:const TextStyle(color:_liveMuted,fontSize:10))),
      ])).toList())),
      if(order['quote_status']=='pending_guest')Text('Итоговая цена магазина: ${order['customer_quote_total']} UZS · требуется подтверждение',style:const TextStyle(color:_liveAccent,fontSize:10)),
      if(accepted)CheckboxListTile(
        dense:true,contentPadding:EdgeInsets.zero,activeColor:_liveAccent,
        value:order['included_in_booking']==true,onChanged:_busy?null:(v)=>_select(v==true),
        title:Text('Добавить магазин в бронирование · ${order['customer_quote_total']} UZS',style:const TextStyle(fontSize:11)),
      ),
    ]);
  }
}

class GuestWishQuotePanel extends StatefulWidget {
  final String reservationId;
  final VoidCallback onChanged;
  const GuestWishQuotePanel({super.key,required this.reservationId,required this.onChanged});
  @override State<GuestWishQuotePanel> createState()=>_GuestWishQuotePanelState();
}
class _GuestWishQuotePanelState extends State<GuestWishQuotePanel>{
  List<Map<String,dynamic>> _items=[];bool _loading=true;String? _error;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{final rows=await BookingBackend.instance.guestWishRequests(widget.reservationId);if(mounted)setState(()=>_items=rows);}
    catch(e){if(mounted)setState(()=>_error=e.toString());}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _decide(Map<String,dynamic> item,bool accept)async{
    try{
      await BookingBackend.instance.guestDecideWishQuote(item['id'].toString(),accept);
      await _load();widget.onChanged();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(accept?'Услуга добавлена в общий заказ.':'Предложение владельца отклонено.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось принять решение по услуге: '+e.toString())));}
  }
  Future<void> _select(Map<String,dynamic> item,bool selected)async{
    try{await BookingBackend.instance.guestSelectWishRequest(item['id'].toString(),selected);await _load();widget.onChanged();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось изменить выбор: $e')));}
  }
  @override Widget build(BuildContext context){
    if(_loading)return const Padding(padding:EdgeInsets.all(6),child:LinearProgressIndicator());
    if(_error!=null)return Text('Не удалось загрузить желания: $_error',style:const TextStyle(color:Colors.orangeAccent,fontSize:10));
    if(_items.isEmpty)return const SizedBox.shrink();
    return Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('ЖЕЛАНИЯ И ИХ СТОИМОСТЬ',style:TextStyle(color:_liveAccent,fontSize:10,fontWeight:FontWeight.bold)),
      ..._items.map((item){
        final category=item['category']=='guide'?'Гид':item['category']=='driver_city'?'Водитель по городу':'Трансфер';
        final canSelect=(item['status']=='quoted'||item['status']=='accepted')&&item['quoted_price']!=null;
        final d=(item['details'] as Map?)??{};
        return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          CheckboxListTile(
            dense:true,contentPadding:EdgeInsets.zero,activeColor:_liveAccent,
            value:item['selected']==true,
            onChanged:canSelect?(v)=>_select(item,v==true):null,
            title:Text(category+' · '+(item['quoted_price']==null?'цена ожидается':item['quoted_price'].toString()+' UZS'),style:const TextStyle(fontSize:11)),
            subtitle:Text(d.entries.map((e)=>e.key.toString()+': '+e.value.toString()).join(' · '),style:const TextStyle(color:_liveMuted,fontSize:9)),
          ),
          if(item['status']=='quoted')Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>_decide(item,false),child:const Text('Отклонить предложение'))),
        ]);
      })
    ]);
  }
}

class GuestFinalOrderQuotePanel extends StatefulWidget {
  final String reservationId;
  final VoidCallback onChanged;
  final VoidCallback onPay;
  final bool canPay;
  final bool isPaid;
  final String bookingStatus;
  const GuestFinalOrderQuotePanel({super.key,required this.reservationId,required this.onChanged,required this.onPay,required this.canPay,required this.isPaid,required this.bookingStatus});
  @override State<GuestFinalOrderQuotePanel> createState()=>_GuestFinalOrderQuotePanelState();
}
class _GuestFinalOrderQuotePanelState extends State<GuestFinalOrderQuotePanel>{
  Map<String,dynamic>? _quote;
  bool _loading=false;
  String? _error;
  Future<void> _loadQuote()async{
    setState(()=>_loading=true);_error=null;
    try{
      final quote=await BookingBackend.instance.guestGetFinalOrderQuote(widget.reservationId);
      if(mounted)setState(()=>_quote=quote);
      BookingBackend.diagnosticEvent('ИТОГОВЫЙ ЗАКАЗ · РАСЧЁТ','reservation='+widget.reservationId+'; total='+quote['total'].toString()+'; pending='+quote['pending_items'].toString());
    }catch(e){
      _error=e.toString();
      BookingBackend.diagnosticEvent('ИТОГОВЫЙ ЗАКАЗ · ОШИБКА РАСЧЁТА','reservation='+widget.reservationId+'; error='+e.toString());
    }finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _confirm()async{
    final id=_quote?['quote_id']?.toString();
    if(id==null||id.isEmpty)return;
    setState(()=>_loading=true);
    try{
      final result=await BookingBackend.instance.guestConfirmFinalOrderQuote(id);
      if(mounted)setState(()=>_quote=result);
      BookingBackend.diagnosticEvent('ИТОГОВЫЙ ЗАКАЗ · ПОДТВЕРЖДЁН','reservation='+widget.reservationId+'; total='+result['total'].toString()+'; quote='+id);
      widget.onChanged();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Единая сумма заказа подтверждена.')));
    }catch(e){
      _error=e.toString();
      BookingBackend.diagnosticEvent('ИТОГОВЫЙ ЗАКАЗ · НЕ ПОДТВЕРЖДЁН','reservation='+widget.reservationId+'; quote='+id+'; error='+e.toString());
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось подтвердить итог: '+e.toString())));
    }finally{if(mounted)setState(()=>_loading=false);}
  }
  @override Widget build(BuildContext context){
    final q=_quote;
    final lines=(q?['line_items'] as List? ?? const []);
    final pending=(q?['pending_items'] as num? ?? 0).toInt();
    final confirmed=q?['status']=='confirmed';
    return Container(
      margin:const EdgeInsets.only(top:9),
      padding:const EdgeInsets.all(11),
      decoration:BoxDecoration(color:Colors.white.withValues(alpha:.035),borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white12)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('ЕДИНЫЙ ИТОГ ВСЕХ ПОЖЕЛАНИЙ',style:TextStyle(color:_liveAccent,fontSize:9,fontWeight:FontWeight.bold,letterSpacing:1)),
        if(q==null)TextButton.icon(onPressed:_loading?null:_loadQuote,icon:const Icon(Icons.calculate_outlined,color:_liveAccent),label:const Text('Рассчитать общий итог')),
        if(_loading)const Padding(padding:EdgeInsets.all(5),child:LinearProgressIndicator(color:_liveAccent)),
        if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.orangeAccent,fontSize:10)),
        if(q!=null)...[
          ...lines.map((line)=>Padding(padding:const EdgeInsets.only(top:5),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Expanded(child:Text((line['label']??line['type']??'Позиция').toString()+(line['quantity']==null?'':' × '+line['quantity'].toString()),style:const TextStyle(color:_liveMuted,fontSize:10))),
            Text((line['amount']??0).toString()+' UZS',style:const TextStyle(fontSize:10,fontWeight:FontWeight.w600)),
          ]))),
          const Divider(color:Colors.white12,height:16),
          Row(children:[const Expanded(child:Text('ИТОГО',style:TextStyle(color:_liveAccent,fontWeight:FontWeight.bold))),Text((q['total']??0).toString()+' UZS',style:const TextStyle(color:_liveAccent,fontWeight:FontWeight.bold,fontSize:14))]),
          if(pending>0)Padding(padding:const EdgeInsets.only(top:6),child:Text('Ожидают решения владельца или вашего подтверждения: '+pending.toString()+'. После согласования пересчитайте итог.',style:const TextStyle(color:_liveMuted,fontSize:10))),
          if(confirmed)const Padding(padding:EdgeInsets.only(top:6),child:Text('Итог подтверждён гостем · можно переходить к оплате после подтверждения бронирования.',style:TextStyle(color:Colors.greenAccent,fontSize:10))),
          if(!confirmed&&pending==0)Align(alignment:Alignment.centerRight,child:TextButton(onPressed:_loading?null:_confirm,child:const Text('Подтвердить итог перед оплатой'))),
          if(!confirmed)Align(alignment:Alignment.centerRight,child:TextButton(onPressed:_loading?null:_loadQuote,child:const Text('Пересчитать итог'))),
          if(confirmed)Padding(padding:const EdgeInsets.only(top:9),child:Text(
            'Условие бронирования: если гость не заселяется после оплаты, возврат не предусмотрен. Изменение срока проживания согласовывается с владельцем.',
            style:const TextStyle(color:_liveMuted,fontSize:10,height:1.4),
          )),
          if(confirmed)Wrap(alignment:WrapAlignment.end,spacing:8,children:[
            TextButton(onPressed:_loading?null:_loadQuote,child:const Text('Обновить расчёт')),
            if(widget.isPaid)const Padding(padding:EdgeInsets.all(8),child:Text('Оплата подтверждена',style:TextStyle(color:Colors.greenAccent,fontSize:11,fontWeight:FontWeight.bold))),
            if(widget.canPay&&!widget.isPaid)FilledButton.icon(onPressed:_loading?null:widget.onPay,icon:const Icon(Icons.lock_outline,size:16),label:const Text('Перейти к оплате')),
            if(!widget.canPay&&!widget.isPaid)Padding(padding:const EdgeInsets.all(8),child:Text(
              widget.bookingStatus=='requested'?'Оплата станет доступна после подтверждения бронирования владельцем.':(widget.bookingStatus=='cancelled'||widget.bookingStatus=='declined')?'Бронирование отменено. Свяжитесь с владельцем.':'Срок оплаты не получен от сервера. Обратитесь к владельцу.',
              style:const TextStyle(color:_liveMuted,fontSize:10),
            )),
          ]),
        ],
      ]),
    );
  }
}

class LiveOwnerDashboard extends StatefulWidget {
  const LiveOwnerDashboard({super.key});
  @override State<LiveOwnerDashboard> createState()=>_LiveOwnerDashboardState();
}
class _LiveOwnerDashboardState extends State<LiveOwnerDashboard>{
  List<Map<String,dynamic>> _items=[],_payouts=[],_groceryOrders=[],_notifications=[],_tasks=[],_supportRequests=[],_wishRequests=[],_generalWishes=[],_reviews=[];bool _loading=false;bool _isAdmin=false;String? _error;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{setState(()=>_loading=true);try{final values=await Future.wait([BookingBackend.instance.bookings(),BookingBackend.instance.profile(),BookingBackend.instance.ownerPayouts(),BookingBackend.instance.ownerGroceryOrders(),BookingBackend.instance.ownerNotifications(),BookingBackend.instance.ownerTasks(),BookingBackend.instance.grocerySupportRequests(owner:true),BookingBackend.instance.ownerWishRequests(),BookingBackend.instance.ownerGeneralWishes().catchError((_) => <Map<String,dynamic>>[]),BookingBackend.instance.ownerApartmentReviews().catchError((_) => <Map<String,dynamic>>[])]);if(mounted)setState((){_items=values[0] as List<Map<String,dynamic>>;_isAdmin=(values[1] as Map<String,dynamic>)['role']=='admin';_payouts=values[2] as List<Map<String,dynamic>>;_groceryOrders=values[3] as List<Map<String,dynamic>>;_notifications=values[4] as List<Map<String,dynamic>>;_tasks=values[5] as List<Map<String,dynamic>>;_supportRequests=values[6] as List<Map<String,dynamic>>;_wishRequests=values[7] as List<Map<String,dynamic>>;_generalWishes=values[8] as List<Map<String,dynamic>>;_reviews=values[9] as List<Map<String,dynamic>>;});}catch(e){if(mounted)setState(()=>_error='Не удалось загрузить заявки: $e');}finally{if(mounted)setState(()=>_loading=false);}}
  Future<void> _requestPayout(String reservationId)async{
    try{await BookingBackend.instance.requestOwnerPayout(reservationId);await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Запрос на выплату создан.')));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось запросить выплату: $e')));}
  }
  Future<void> _status(String id,String value)async{try{await BookingBackend.instance.setBookingStatus(id,value);await _load();}catch(e){setState(()=>_error='Не удалось обновить бронь: $e');}}

  Future<void> _replySupportRequest(Map<String,dynamic> request)async{
    final reply=TextEditingController(text:request['owner_reply']?.toString()??'');
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Ответ на запрос товара'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      Text('${request['product_name']} × ${request['quantity']}'),
      if((request['details']?.toString()??'').isNotEmpty)Text(request['details'].toString()),
      TextField(controller:reply,maxLines:3,decoration:const InputDecoration(labelText:'Наличие или уточнение для Booking Home')),
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:()async{try{
      await BookingBackend.instance.ownerReplyGrocerySupportRequest(request['id'].toString(),reply.text);
      if(ctx.mounted)Navigator.pop(ctx);await _load();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить ответ: $e')));}},child:const Text('Отправить ответ'))]));
    reply.dispose();
  }
  Future<void> _completeTask(String id)async{try{await BookingBackend.instance.completeOwnerTask(id);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось закрыть задачу: $e')));}}
  Future<void> _acknowledge(String id)async{try{await BookingBackend.instance.acknowledgeOwnerNotification(id);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось подтвердить уведомление: $e')));}}
  Future<void> _submitGroceryQuote(Map<String,dynamic> order)async{
    final requested=(order['items'] as List? ?? const []).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
    final matched=requested.map((x)=>x['matched']==true).toList();
    final prices=requested.map((x)=>TextEditingController(text:x['unit_price']?.toString()??'')).toList();
    final fee=TextEditingController(text:'0'),note=TextEditingController();
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      backgroundColor:_livePanel,title:const Text('Проверка товаров в OptoGo'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Отметьте товары, которые есть в каталоге OptoGo и имеют указанную цену. Фактический остаток проверять не нужно. Гость увидит только отметки и общую сумму.'),
        const SizedBox(height:10),
        for(var i=0;i<requested.length;i++)...[
          CheckboxListTile(contentPadding:EdgeInsets.zero,value:matched[i],onChanged:(v)=>setDialog(()=>matched[i]=v==true),title:Text('${requested[i]['name']} × ${requested[i]['quantity']}'),subtitle:Text(matched[i]?'Найдено в каталоге':'Не найдено / нет цены',style:const TextStyle(color:_liveMuted,fontSize:10))),
          if(matched[i])TextField(controller:prices[i],keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Цена за единицу в OptoGo, UZS')),
          const Divider(color:Colors.white12),
        ],
        TextField(controller:fee,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Дополнительный сбор, UZS')),
        TextField(controller:note,maxLines:2,decoration:const InputDecoration(labelText:'Комментарий владельца (внутренний)')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:()async{try{
        final extra=int.tryParse(fee.text.replaceAll(' ',''));
        if(extra==null||extra<0)throw Exception('Проверьте дополнительный сбор');
        final payload=<Map<String,dynamic>>[];
        for(var i=0;i<requested.length;i++){
          final item=<String,dynamic>{'name':requested[i]['name'],'quantity':requested[i]['quantity'],'matched':matched[i]};
          if(matched[i]){
            final price=int.tryParse(prices[i].text.replaceAll(' ',''));
            if(price==null||price<=0)throw Exception('Укажите цену для каждого найденного товара');
            item['unit_price']=price;
          }
          payload.add(item);
        }
        await BookingBackend.instance.ownerSubmitGroceryQuoteItems(order['id'].toString(),payload,checkedAt:DateTime.now(),serviceFee:extra,note:note.text);
        if(ctx.mounted)Navigator.pop(ctx);await _load();
      }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить расчёт: $e')));}},child:const Text('Отправить итоговую цену'))]
    )));
    for(final p in prices){p.dispose();}
    fee.dispose();note.dispose();
  }
  Future<void> _replyReview(Map<String,dynamic> review)async{
    final reply=TextEditingController(text:review['owner_reply']?.toString()??'');
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_livePanel,title:const Text('Ответить на отзыв'),content:TextField(controller:reply,minLines:3,maxLines:6,maxLength:2000,decoration:const InputDecoration(labelText:'Ответ владельца')),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),
      FilledButton(onPressed:()async{try{await BookingBackend.instance.ownerReplyApartmentReview(review['id'].toString(),reply.text);if(ctx.mounted)Navigator.pop(ctx);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось сохранить ответ: $e')));}},child:const Text('Опубликовать ответ'))
    ]));
    reply.dispose();
  }
  String _formatWishDetails(Map details){
    const labels={
      'direction':'Направление','point':'Точка встречи','date':'Дата','time':'Время',
      'flight_or_train':'Рейс и маршрут','passengers':'Пассажиры','luggage_count':'Чемоданы',
      'route':'Маршрут','duration_hours':'Продолжительность, ч.','hours':'Часы',
      'gender_preference':'Предпочтение по гиду','language':'Язык','wishes':'Пожелания'
    };
    const values={'pickup':'По прибытии','return':'Обратно','airport':'Аэропорт',
      'railway':'Железнодорожный вокзал','bus_station':'Автовокзал',
      'Женщина':'Женщина','Мужчина':'Мужчина','Неважно':'Без предпочтения'};
    return details.entries.map((e){
      final key=labels[e.key]??e.key;
      final raw=e.value;
      final value=values[raw?.toString()]??raw?.toString()??'';
      return '$key: $value';
    }).where((s)=>!s.endsWith(': ')).join(' · ');
  }
  Future<void> _quoteWish(Map<String,dynamic> request)async{
    final price=TextEditingController();
    final details=(request['details'] as Map?)??{};
    final category=request['category']=='guide'?'Гид':request['category']=='driver_city'?'Водитель по городу':'Трансфер';
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_livePanel,title:Text('Цена: $category'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(details.entries.map((e)=>'${e.key}: ${e.value}').join('\\n'),style:const TextStyle(color:_liveMuted,fontSize:11)),
      TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Цена для гостя, UZS')),
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:()async{try{
      final amount=int.tryParse(price.text.replaceAll(' ',''));
      if(amount==null||amount<0)throw Exception('Введите корректную цену');
      await BookingBackend.instance.ownerQuoteWishRequest(request['id'].toString(),amount);
      if(ctx.mounted)Navigator.pop(ctx);await _load();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить цену: $e')));}},child:const Text('Отправить цену'))]));
    price.dispose();
  }
  Future<void> _advanceGrocery(Map<String,dynamic> order,String status)async{
    try{await BookingBackend.instance.ownerAdvanceGroceryOrder(order['id'].toString(),status);await _load();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось обновить заказ: $e')));}
  }
  int get _todayCheckIns=>_items.where((b){
    final date=DateTime.tryParse(b['check_in']?.toString()??'');
    if(date==null)return false;
    final now=DateTime.now();
    return date.year==now.year&&date.month==now.month&&date.day==now.day&&b['status']!='cancelled'&&b['status']!='declined';
  }).length;
  int get _paidRevenue=>_items.where((b)=>b['payment_status']=='paid').fold(0,(sum,b)=>sum+((b['total'] as num? ?? 0).toInt()));
  Widget _premiumOwnerMetric(String title,String value,IconData icon,{String? subtitle})=>Container(
    padding:const EdgeInsets.all(15),
    decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xAA273344),Color(0x66131B27)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:Colors.white.withValues(alpha:.10))),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Icon(icon,color:_liveAccent,size:17),const SizedBox(width:7),Expanded(child:Text(title,style:const TextStyle(color:_liveMuted,fontSize:10))) ]),
      const SizedBox(height:12),Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w800,letterSpacing:-.5)),
      if(subtitle!=null)Padding(padding:const EdgeInsets.only(top:4),child:Text(subtitle,style:const TextStyle(color:_liveMuted,fontSize:9))),
    ]),
  );
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Кабинет владельца',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
    const Text('Заявки гостей и управление проживанием',style:TextStyle(color:_liveMuted,fontSize:11)),
    if(_isAdmin)FilledButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AdminPanelPage())),icon:const Icon(Icons.admin_panel_settings),label:const Text('Администрирование'),style:FilledButton.styleFrom(backgroundColor:_livePanel,foregroundColor:_liveAccent)),
    const SizedBox(height:12),GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,crossAxisSpacing:10,mainAxisSpacing:10,childAspectRatio:1.38,children:[_premiumOwnerMetric('Заезды сегодня',_todayCheckIns.toString(),Icons.login_rounded,subtitle:'По действующим заявкам'),_premiumOwnerMetric('Оплаченная выручка',_paidRevenue.toString()+' UZS',Icons.account_balance_wallet_outlined,subtitle:'Фактически оплачено'),_premiumOwnerMetric('Всего заявок',_items.length.toString(),Icons.calendar_month_outlined),_premiumOwnerMetric('Ожидают ответа',_items.where((b)=>b['status']=='requested').length.toString(),Icons.notifications_active_outlined)]),
    if(_payouts.isNotEmpty) ...[
      const SizedBox(height:12),const Text('ВЫПЛАТЫ',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._payouts.take(5).map((p)=>Padding(padding:const EdgeInsets.only(top:6),child:Text('${p['net_amount']} ${p['currency']} · ${p['status']}',style:const TextStyle(color:_liveMuted,fontSize:11))))
    ],
    if(_notifications.isNotEmpty)...[
      const SizedBox(height:16),const Text('УВЕДОМЛЕНИЯ И НАПОМИНАНИЯ',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._notifications.map((n)=>Card(color:_livePanel,child:ListTile(title:Text(n['title']?.toString()??'Напоминание'),subtitle:Text(n['body']?.toString()??'',style:const TextStyle(color:_liveMuted,fontSize:11)),trailing:IconButton(onPressed:()=>_acknowledge(n['id'].toString()),icon:const Icon(Icons.done,color:_liveAccent),tooltip:'Подтвердить получение'))))
    ],
    if(_supportRequests.isNotEmpty)...[
      const SizedBox(height:16),const Text('ЗАПРОСЫ ТОВАРОВ ЧЕРЕЗ BOOKING HOME',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._supportRequests.map((q)=>Card(color:_livePanel,child:ListTile(
        title:Text('${q['product_name']} × ${q['quantity']}'),
        subtitle:Text('${q['details']??''} · ${q['status']}',style:const TextStyle(color:_liveMuted,fontSize:11)),
        trailing:IconButton(onPressed:()=>_replySupportRequest(q),icon:const Icon(Icons.reply,color:_liveAccent),tooltip:'Ответить Booking Home'),
      )))
    ],
    if(_tasks.isNotEmpty)...[
      const SizedBox(height:16),const Text('ПОДГОТОВКА КВАРТИРЫ',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._tasks.map((t)=>Card(color:_livePanel,child:ListTile(title:Text(t['title']?.toString()??'Задача'),subtitle:Text(t['details']?.toString()??'',style:const TextStyle(color:_liveMuted,fontSize:11)),trailing:IconButton(onPressed:()=>_completeTask(t['id'].toString()),icon:const Icon(Icons.check_circle_outline,color:_liveAccent),tooltip:'Отметить выполненной'))))
    ],
    if(_reviews.isNotEmpty)...[
      const SizedBox(height:16),const Text('ОТЗЫВЫ ГОСТЕЙ ПО ВАШИМ КВАРТИРАМ',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._reviews.map((r)=>Card(color:_livePanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(r['apartment_title']?.toString()??'Квартира',style:const TextStyle(fontWeight:FontWeight.bold)),
        Row(children:[...List.generate(5,(i)=>Icon(Icons.star_rounded,size:15,color:i<(r['rating'] as num? ?? 0).toInt()?const Color(0xFFD6A84B):Colors.white24)),const Spacer(),Text((r['created_at']?.toString()??'').split('T').first,style:const TextStyle(color:_liveMuted,fontSize:9))]),
        const SizedBox(height:6),Text(r['body']?.toString()??'',style:const TextStyle(fontSize:12)),
        if((r['owner_reply']?.toString()??'').isNotEmpty)Padding(padding:const EdgeInsets.only(top:7),child:Text('Ваш ответ: ${r['owner_reply']}',style:const TextStyle(color:_liveMuted,fontSize:11))),
        Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>_replyReview(r),child:Text((r['owner_reply']?.toString()??'').isEmpty?'Ответить':'Изменить ответ')))
      ])))),
    ],
    if(_wishRequests.isNotEmpty)...[
      const SizedBox(height:16),const Text('ЖЕЛАНИЯ ГОСТЕЙ: ВОДИТЕЛЬ И ГИД',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._wishRequests.map((w){final d=(w['details'] as Map?)??{};final category=w['category']=='guide'?'Гид':w['category']=='driver_city'?'Водитель по городу':'Трансфер';return Card(color:_livePanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${w['apartment_title']??'Бронирование'} · $category',style:const TextStyle(fontWeight:FontWeight.bold)),
        Text(_formatWishDetails(d),style:const TextStyle(color:_liveMuted,fontSize:11)),
        Text('Статус: ${w['status']}',style:const TextStyle(color:_liveAccent,fontSize:11)),
        if(w['status']=='requested'||w['status']=='quoted')Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>_quoteWish(w),child:const Text('Указать / изменить цену'))),
      ])));})
    ],
    if(_generalWishes.isNotEmpty)...[
      const SizedBox(height:16),
      const Text('ДЕТАЛИ СЕРВИСА ОТ ГОСТЕЙ',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._generalWishes.map((w)=>Card(
        color:_livePanel,
        child:Padding(padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(w['apartment_title']?.toString()??'Бронирование',style:const TextStyle(fontWeight:FontWeight.w700)),
          const SizedBox(height:5),
          Text(w['message']?.toString()??'',style:const TextStyle(fontSize:13,height:1.4)),
          const SizedBox(height:5),
          Text('${w['check_in']??''} → ${w['check_out']??''} · ${w['guest_count']??''} гостей',style:const TextStyle(color:_liveMuted,fontSize:10)),
        ])),
      )),
    ],
    if(_groceryOrders.isNotEmpty)...[
      const SizedBox(height:16),const Text('ЗАКАЗЫ ПРОДУКТОВ',style:TextStyle(color:_liveAccent,fontSize:10,letterSpacing:1)),
      ..._groceryOrders.map((o){final items=(o['items'] as List? ?? const []).map((x)=>'• ${x['name']} × ${x['quantity']}').join('\n');final st=o['status']?.toString()??'';return Card(color:_livePanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text((o['apartments'] as Map?)?['title']?.toString()??'Квартира',style:const TextStyle(fontWeight:FontWeight.bold)),
        Text(items,style:const TextStyle(color:_liveMuted,fontSize:11)),
        Text('Статус: $st · Источник цены: OptoGo',style:const TextStyle(color:_liveAccent,fontSize:11)),
        if(o['deadline']!=null)Text('Срок: ${o['deadline']}',style:const TextStyle(color:_liveMuted,fontSize:10)),
        if((o['quote_status']=='not_sent'||o['quote_status']=='declined'||o['quote_status']=='expired')&&st=='requested')TextButton(onPressed:()=>_submitGroceryQuote(o),child:const Text('Проверить OptoGo и отправить цену')),
        if(o['quote_status']=='accepted'&&st=='accepted')TextButton(onPressed:()=>_advanceGrocery(o,'preparing'),child:const Text('Начать сбор')),
        if(st=='preparing')TextButton(onPressed:()=>_advanceGrocery(o,'ready'),child:const Text('Продукты готовы')),
      ])));})
    ],
    const SizedBox(height:14),if(_loading)const Center(child:CircularProgressIndicator(color:_liveAccent))else if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.orangeAccent))else if(_items.isEmpty)const Text('Новых бронирований пока нет.',style:TextStyle(color:_liveMuted))
    else ..._items.map((b){final s=b['status']?.toString()??'';final id=b['id'].toString();final apt=(b['apartments'] as Map?)??{};final actions=<Widget>[];
      if(s=='requested'){actions.add(TextButton(onPressed:()=>_status(id,'confirmed'),child:const Text('Подтвердить')));actions.add(TextButton(onPressed:()=>_status(id,'declined'),child:const Text('Отклонить')));}
      if(s=='confirmed'&&b['payment_status']=='paid')actions.add(TextButton(onPressed:()=>_status(id,'preparing'),child:const Text('Подготовка')));
      if(s=='confirmed'&&b['payment_status']!='paid')actions.add(const Padding(padding:EdgeInsets.all(8),child:Text('Ожидает оплаты гостя',style:TextStyle(color:_liveMuted,fontSize:11))));
      if(s=='preparing')actions.add(TextButton(onPressed:()=>_status(id,'ready_for_arrival'),child:const Text('Готово к заезду')));
      if(s=='ready_for_arrival')actions.add(TextButton(onPressed:()=>_status(id,'checked_in'),child:const Text('Заселён')));
      if(s=='checked_in')actions.add(TextButton(onPressed:()=>_status(id,'checked_out'),child:const Text('Выезд завершён')));
      if(s=='checked_out'&&b['payment_status']=='paid')actions.add(TextButton(onPressed:()=>_requestPayout(id),child:const Text('Запросить выплату')));
      return Card(color:_livePanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(apt['title']?.toString()??'Объект',style:const TextStyle(fontWeight:FontWeight.bold)),
        Text('${b['check_in']} → ${b['check_out']} · ${b['guest_count']} гостей · ${b['total']} ${b['currency']}',style:const TextStyle(color:_liveMuted,fontSize:10)),
        Text('Гость: ${b['guest_category']=='vip'?'VIP':'Regular'}',style:const TextStyle(color:_liveAccent,fontSize:11,fontWeight:FontWeight.w600)),
        Text('Статус: $s',style:const TextStyle(color:_liveAccent,fontSize:11)),
        if(s=='confirmed'&&b['payment_status']!='paid'&&b['payment_deadline']!=null)PaymentDeadlineCountdown(deadline:DateTime.parse(b['payment_deadline'].toString()).toLocal()),
        Wrap(children:actions),
        Align(alignment:Alignment.centerRight,child:IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>LiveConversationPage(reservationId:id))),icon:const Icon(Icons.chat_bubble_outline,color:_liveAccent)))
      ])));
    })
  ]);
}

class LiveConversationPage extends StatefulWidget {
  final String reservationId;
  const LiveConversationPage({super.key,required this.reservationId});
  @override State<LiveConversationPage> createState()=>_LiveConversationPageState();
}
class _LiveConversationPageState extends State<LiveConversationPage>{
  final _text=TextEditingController();List<Map<String,dynamic>> _messages=[];String? _sender;bool _loading=false;
  @override void initState(){super.initState();_load();}
  @override void dispose(){_text.dispose();super.dispose();}
  Future<void> _load()async{setState(()=>_loading=true);try{final values=await Future.wait([BookingBackend.instance.messages(widget.reservationId),BookingBackend.instance.profile()]);if(mounted)setState(()=>_messages=values[0] as List<Map<String,dynamic>>);_sender=(values[1] as Map<String,dynamic>)['id'].toString();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Ошибка сообщений: $e')));}finally{if(mounted)setState(()=>_loading=false);}}
  Future<void> _send()async{final body=_text.text.trim();if(body.isEmpty||_sender==null)return;try{await BookingBackend.instance.sendMessage(widget.reservationId,_sender!,body);_text.clear();await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось отправить сообщение: $e')));}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Переписка по бронированию')),body:Column(children:[
    Expanded(child:_loading?const Center(child:CircularProgressIndicator(color:_liveAccent)):ListView(padding:const EdgeInsets.all(14),children:_messages.map((m)=>Align(alignment:m['sender_id']==_sender?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),constraints:const BoxConstraints(maxWidth:320),decoration:BoxDecoration(color:_livePanel,borderRadius:BorderRadius.circular(14)),child:Text(m['body']?.toString()??'')))).toList())),
    SafeArea(child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[Expanded(child:TextField(controller:_text,decoration:const InputDecoration(hintText:'Сообщение'))),IconButton(onPressed:_send,icon:const Icon(Icons.send,color:_liveAccent))])))
  ]));
}
