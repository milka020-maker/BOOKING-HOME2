import 'package:flutter/material.dart';
import 'booking_backend.dart';

const _calendarAccent=Color(0xFFB9C8D8),_calendarMuted=Color(0xFFB8C4D4),_calendarPanel=Color(0xB81D2A3A);
class LiveCalendarPage extends StatefulWidget{
 const LiveCalendarPage({super.key});
 @override State<LiveCalendarPage> createState()=>_LiveCalendarPageState();
}
class _LiveCalendarPageState extends State<LiveCalendarPage>{
 List<Map<String,dynamic>> _apartments=[];List<Map<String,dynamic>> _busy=[];List<Map<String,dynamic>> _blocks=[];List<Map<String,dynamic>> _rates=[];
 String? _selected;bool _loading=false;DateTime _start=DateTime.now(),_end=DateTime.now().add(const Duration(days:30));String? _message;
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{
  setState(()=>_loading=true);
  try{
   final a=await BookingBackend.instance.ownerApartments();
   if(!mounted)return;
   setState(()=>_apartments=a);
   if(_selected==null&&a.isNotEmpty)_selected=a.first['id'].toString();
   await _loadCalendar();
  }catch(e){if(mounted)setState(()=>_message='Не удалось загрузить календарь: $e');}
  finally{if(mounted)setState(()=>_loading=false);}
 }
 Future<void> _loadCalendar()async{
  final id=_selected;if(id==null)return;
  final v=await Future.wait([
   BookingBackend.instance.busyDates(id,_start,_end),
   BookingBackend.instance.availabilityBlocks(id,_start,_end),
   BookingBackend.instance.apartmentRateOverrides(id,_start,_end),
  ]);
  if(!mounted)return;
  setState(()=>_busy=v[0]);
  setState(()=>_blocks=v[1]);
  setState(()=>_rates=v[2]);
 }
 bool _isBusy(DateTime day)=>_busy.any((b){final a=DateTime.tryParse(b['check_in'].toString())?.toLocal();final z=DateTime.tryParse(b['check_out'].toString())?.toLocal();return a!=null&&z!=null&&!day.isBefore(DateTime(a.year,a.month,a.day))&&day.isBefore(DateTime(z.year,z.month,z.day));});
 bool _isBlocked(DateTime day)=>_blocks.any((b){final a=DateTime.tryParse(b['start_date'].toString());final z=DateTime.tryParse(b['end_date'].toString());return a!=null&&z!=null&&!day.isBefore(DateTime(a.year,a.month,a.day))&&day.isBefore(DateTime(z.year,z.month,z.day));});
 Map<String,dynamic>? _rate(DateTime day){for(final r in _rates){if(r['stay_date']==_key(day))return r;}return null;}
 String _key(DateTime d)=>'${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
 Future<void> _toggle(DateTime day)async{
  final id=_selected;if(id==null)return;
  final blocked=_isBlocked(day);final reserved=_isBusy(day)&&!blocked;
  if(reserved){setState(()=>_message='Эта дата занята действующим бронированием. Изменить её вручную нельзя.');return;}
  try{await BookingBackend.instance.setAvailabilityBlock(id,day,day.add(const Duration(days:1)),!blocked,reason:'Закрыто владельцем');await _loadCalendar();setState(()=>_message=blocked?'Дата открыта для бронирования.':'Дата закрыта для бронирования.');}
  catch(e){setState(()=>_message='Не удалось изменить доступность: $e');}
 }
 Future<void> _editRate(DateTime day)async{
  final id=_selected;if(id==null)return;
  final current=_rate(day)?['nightly_price']?.toString()??'';
  final controller=TextEditingController(text:current);
  await showDialog<void>(context:context,builder:(c)=>AlertDialog(backgroundColor:_calendarPanel,title:Text('Цена на ${_key(day)}'),content:TextField(controller:controller,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Цена за ночь, UZS')),actions:[
   TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Отмена')),
   TextButton(onPressed:()async{try{await BookingBackend.instance.setApartmentRate(id,day,null);if(c.mounted)Navigator.pop(c);await _loadCalendar();}catch(e){setState(()=>_message=e.toString());}},child:const Text('Сбросить')),
   FilledButton(onPressed:()async{final p=int.tryParse(controller.text);if(p==null||p<1)return;try{await BookingBackend.instance.setApartmentRate(id,day,p);if(c.mounted)Navigator.pop(c);await _loadCalendar();}catch(e){setState(()=>_message=e.toString());}},child:const Text('Сохранить')),
  ]));
  controller.dispose();
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
  const Text('Календарь и цены',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
  const Text('Свободные даты, блокировки и индивидуальная цена за ночь',style:TextStyle(color:_calendarMuted,fontSize:11)),
  const SizedBox(height:12),
  if(_apartments.isNotEmpty)DropdownButtonFormField<String>(value:_selected,decoration:const InputDecoration(labelText:'Объект'),dropdownColor:const Color(0xFF172333),items:_apartments.map((a)=>DropdownMenuItem(value:a['id'].toString(),child:Text(a['title']?.toString()??'Объект'))).toList(),onChanged:(v)async{setState(()=>_selected=v);await _loadCalendar();}),
  if(_message!=null)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(_message!,style:const TextStyle(color:_calendarAccent,fontSize:11))),
  if(_loading)const Center(child:CircularProgressIndicator(color:_calendarAccent))
  else if(_selected==null)const Text('Сначала создайте объект.',style:TextStyle(color:_calendarMuted))
  else ...List.generate(30,(i){final day=DateTime(_start.year,_start.month,_start.day+i);final blocked=_isBlocked(day);final busy=_isBusy(day);final rate=_rate(day);
   return Container(margin:const EdgeInsets.only(bottom:7),padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:_calendarPanel,borderRadius:BorderRadius.circular(13),border:Border.all(color:Colors.white10)),child:Row(children:[
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${day.day.toString().padLeft(2,'0')}.${day.month.toString().padLeft(2,'0')}.${day.year}',style:const TextStyle(fontWeight:FontWeight.bold)),Text(busy?(blocked?'Закрыто владельцем':'Занято бронированием'):'Свободно',style:TextStyle(color:busy?const Color(0xFFE58A7E):blocked?_calendarMuted:Colors.greenAccent,fontSize:10))])),
    if(rate!=null)Text('${rate['nightly_price']} UZS',style:const TextStyle(color:_calendarAccent,fontSize:10)),
    IconButton(onPressed:()=>_editRate(day),icon:const Icon(Icons.sell_outlined,color:_calendarAccent,size:18),tooltip:'Цена'),
    IconButton(onPressed:busy&&!blocked?null:()=>_toggle(day),icon:Icon(blocked?Icons.lock_open:Icons.lock_outline,color:busy&&!blocked?_calendarMuted:_calendarAccent,size:18),tooltip:blocked?'Открыть':'Закрыть'),
   ]));
  }),
  const SizedBox(height:10),
  const Text('Красный: занято бронированием. Серый: закрыто владельцем. Зелёный: свободно. Изменение цены действует только на выбранную дату; базовая цена объявления не меняется.',style:TextStyle(color:_calendarMuted,fontSize:10,height:1.4))
 ]);
}
