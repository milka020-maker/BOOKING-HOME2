import 'package:flutter/material.dart';
import 'booking_backend.dart';

const _adminAccent=Color(0xFFB9C8D8),_adminMuted=Color(0xFFB8C4D4),_adminPanel=Color(0xB81D2A3A);
class AdminPanelPage extends StatefulWidget{
 const AdminPanelPage({super.key});
 @override State<AdminPanelPage> createState()=>_AdminPanelPageState();
}
class _AdminPanelPageState extends State<AdminPanelPage>{
 List<Map<String,dynamic>> _profiles=[],_apartments=[],_reports=[],_payouts=[],_payments=[];
 final _commission=TextEditingController(),_supportPhone=TextEditingController(),_supportWhatsApp=TextEditingController(),_supportTelegram=TextEditingController();
 List<Map<String,dynamic>> _supportRequests=[];
 bool _loading=false;String? _error;int? _commissionBps;
 @override void initState(){super.initState();_load();}
 @override void dispose(){_commission.dispose();_supportPhone.dispose();_supportWhatsApp.dispose();_supportTelegram.dispose();super.dispose();}
 Future<void> _load()async{
  setState(()=>_loading=true);
  try{
   final v=await Future.wait([
    BookingBackend.instance.adminProfiles(),BookingBackend.instance.adminApartments(),
    BookingBackend.instance.adminReports(),BookingBackend.instance.adminPayouts(),
    BookingBackend.instance.adminGetCommission(),BookingBackend.instance.adminPayments(),
    BookingBackend.instance.bookingHomeSupportContact(),BookingBackend.instance.grocerySupportRequests(owner:true),
   ]);
   if(mounted)setState((){
    _profiles=v[0] as List<Map<String,dynamic>>;_apartments=v[1] as List<Map<String,dynamic>>;_reports=v[2] as List<Map<String,dynamic>>;_payouts=v[3] as List<Map<String,dynamic>>;
    _commissionBps=v[4] as int?;_payments=v[5] as List<Map<String,dynamic>>;
    _commission.text=_commissionBps==null?'':(_commissionBps!/100).toStringAsFixed(2);
    final contact=v[6] as Map<String,dynamic>;_supportPhone.text=contact['phone']?.toString()??'';_supportWhatsApp.text=contact['whatsapp_url']?.toString()??'';_supportTelegram.text=contact['telegram_url']?.toString()??'';_supportRequests=v[7] as List<Map<String,dynamic>>;
   });
  }catch(e){if(mounted)setState(()=>_error='Административные данные недоступны: $e');}
  finally{if(mounted)setState(()=>_loading=false);}
 }
 Future<void> _role(Map<String,dynamic> p)async{
  final next=p['role']=='owner'?'guest':'owner';
  try{await BookingBackend.instance.adminSetUserRole(p['id'].toString(),next);await _load();}
  catch(e){setState(()=>_error='Не удалось изменить роль: $e');}
 }
 Future<void> _guestCategory(Map<String,dynamic> p,String category)async{
  try{await BookingBackend.instance.adminSetGuestCategory(p['id'].toString(),category);await _load();}
  catch(e){if(mounted)setState(()=>_error='Не удалось изменить категорию гостя: $e');}
 }
 Future<void> _active(Map<String,dynamic> a,bool value)async{
  try{await BookingBackend.instance.adminSetListingActive(a['id'].toString(),value);await _load();}
  catch(e){setState(()=>_error='Не удалось изменить публикацию: $e');}
 }
 Future<void> _report(Map<String,dynamic> r,String status)async{
  try{await BookingBackend.instance.adminResolveReport(r['id'].toString(),status);await _load();}
  catch(e){setState(()=>_error='Не удалось обновить жалобу: $e');}
 }
 Future<void> _saveCommission()async{
  final value=double.tryParse(_commission.text.replaceAll(',','.'));
  if(value==null||value<0||value>100){setState(()=>_error='Комиссия должна быть от 0 до 100%.');return;}
  try{await BookingBackend.instance.adminSetCommission((value*100).round());await _load();setState(()=>_error='Комиссия платформы сохранена.');}
  catch(e){setState(()=>_error='Не удалось сохранить комиссию: $e');}
 }
 Future<void> _saveSupportContact()async{
  try{await BookingBackend.instance.adminSetBookingHomeSupportContact(_supportPhone.text.trim(),whatsappUrl:_supportWhatsApp.text.trim(),telegramUrl:_supportTelegram.text.trim());await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Контакты Booking Home сохранены.')));}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось сохранить контакты: $e')));}
 }
 Future<void> _replySupport(Map<String,dynamic> q)async{
  final reply=TextEditingController(text:q['owner_reply']?.toString()??'');
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_adminPanel,title:const Text('Ответ по запросу товара'),content:TextField(controller:reply,maxLines:3,decoration:const InputDecoration(labelText:'Ответ владельца / результат проверки')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Сохранить'))]));
  if(ok==true){try{await BookingBackend.instance.ownerReplyGrocerySupportRequest(q['id'].toString(),reply.text);await _load();}catch(e){if(mounted)setState(()=>_error='Не удалось сохранить ответ: $e');}}
  reply.dispose();
 }
 Future<void> _refund(Map<String,dynamic> p)async{
  final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   backgroundColor:_adminPanel,title:const Text('Полный возврат Payme'),
   content:Text('Вернуть гостю ${p['amount']} ${p['currency']}? Операция будет отправлена в Payme и не может быть отменена.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Подтвердить возврат'))],
  ));
  if(confirmed!=true)return;
  try{await BookingBackend.instance.adminRefundPayme(p['reservation_id'].toString());await _load();}
  catch(e){setState(()=>_error='Возврат не выполнен: $e');}
 }
 Future<void> _payout(Map<String,dynamic> p)async{
  final id=p['id'].toString();
  if(p['status']=='requested'){
   try{await BookingBackend.instance.adminUpdatePayout(id,'approved');await _load();}
   catch(e){setState(()=>_error='Не удалось одобрить выплату: $e');}
   return;
  }
  if(p['status']=='approved'){
   final reference=TextEditingController();
   final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    backgroundColor:_adminPanel,title:const Text('Подтвердить перевод'),
    content:TextField(controller:reference,decoration:const InputDecoration(labelText:'Банковский референс / номер перевода')),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Отметить выплаченным'))],
   ));
   if(accepted==true){
    try{await BookingBackend.instance.adminUpdatePayout(id,'paid',reference:reference.text.trim());await _load();}
    catch(e){setState(()=>_error='Не удалось закрыть выплату: $e');}
   }
   reference.dispose();
  }
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Администрирование Booking Home'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh,color:_adminAccent))]),
  body:_loading?const Center(child:CircularProgressIndicator(color:_adminAccent)): _error!=null?Center(child:Padding(padding:const EdgeInsets.all(20),child:Text(_error!,style:const TextStyle(color:Colors.orangeAccent)))):DefaultTabController(length:6,child:Column(children:[
   const TabBar(isScrollable:true,tabs:[Tab(text:'Пользователи'),Tab(text:'Объявления'),Tab(text:'Жалобы'),Tab(text:'Выплаты'),Tab(text:'Платежи'),Tab(text:'Контакты и запросы')]),
   Expanded(child:TabBarView(children:[
    ListView(padding:const EdgeInsets.all(14),children:_profiles.map((p)=>Card(color:_adminPanel,child:ListTile(
     title:Text(p['display_name']?.toString().isNotEmpty==true?p['display_name'].toString():'Пользователь'),
     subtitle:Text('${p['phone']??'Телефон не указан'} · роль: ${p['role']} · категория: ${p['guest_category']??'regular'}',style:const TextStyle(color:_adminMuted,fontSize:11)),
     trailing:p['role']=='admin'?const Text('ADMIN',style:TextStyle(color:_adminAccent,fontSize:10)):Row(mainAxisSize:MainAxisSize.min,children:[
       if(p['role']=='guest')PopupMenuButton<String>(
         tooltip:'Категория гостя',
         onSelected:(value)=>_guestCategory(p,value),
         itemBuilder:(_)=>const [
           PopupMenuItem(value:'regular',child:Text('Regular')),
           PopupMenuItem(value:'vip',child:Text('VIP')),
         ],
         child:Chip(label:Text(p['guest_category']=='vip'?'VIP':'Regular'),backgroundColor:_adminAccent.withValues(alpha:.12),side:BorderSide.none),
       ),
       IconButton(tooltip:p['role']=='owner'?'Сделать гостем':'Назначить владельцем',onPressed:()=>_role(p),icon:Icon(p['role']=='owner'?Icons.person_remove_alt_1:Icons.person_add_alt_1,color:_adminAccent)),
     ])
    ))).toList()),
    ListView(padding:const EdgeInsets.all(14),children:_apartments.map((a)=>Card(color:_adminPanel,child:SwitchListTile(
     value:a['active']==true,onChanged:(v)=>_active(a,v),activeColor:_adminAccent,
     title:Text(a['title']?.toString()??'Объект'),
     subtitle:Text('${a['city']} · ${a['nightly_price']} ${a['currency']} · owner ${a['owner_id']}',style:const TextStyle(color:_adminMuted,fontSize:10))
    ))).toList()),
    ListView(padding:const EdgeInsets.all(14),children:_reports.map((r)=>Card(color:_adminPanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(r['title']?.toString()??'Объявление',style:const TextStyle(fontWeight:FontWeight.bold)),
     Text(r['reason']?.toString()??'',style:const TextStyle(color:_adminMuted,fontSize:11)),
     Text('Статус: ${r['status']}',style:const TextStyle(color:_adminAccent,fontSize:10)),
     Wrap(children:[
      TextButton(onPressed:()=>_report(r,'reviewing'),child:const Text('На проверке')),
      TextButton(onPressed:()=>_report(r,'resolved'),child:const Text('Решено')),
      TextButton(onPressed:()=>_report(r,'rejected'),child:const Text('Отклонить'))
     ])
    ])))).toList()),
    ListView(padding:const EdgeInsets.all(14),children:[
     Card(color:_adminPanel,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Комиссия платформы',style:TextStyle(fontWeight:FontWeight.bold)),
      const Text('Укажите процент комиссии. Пока значение не задано, владельцы не могут запрашивать выплаты.',style:TextStyle(color:_adminMuted,fontSize:11)),
      TextField(controller:_commission,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Комиссия, %')),
      const SizedBox(height:8),FilledButton(onPressed:_saveCommission,style:FilledButton.styleFrom(backgroundColor:_adminAccent,foregroundColor:Colors.black),child:const Text('Сохранить комиссию')),
     ]))),
     if(_payouts.isEmpty)const Text('Запросов на выплату пока нет.',style:TextStyle(color:_adminMuted))
     else ..._payouts.map((p)=>Card(color:_adminPanel,child:ListTile(
      title:Text('${p['net_amount']} ${p['currency']} к выплате'),
      subtitle:Text('Брутто: ${p['gross_amount']} · комиссия: ${p['commission_amount']} · статус: ${p['status']}',style:const TextStyle(color:_adminMuted,fontSize:10)),
      trailing:p['status']=='paid'||p['status']=='failed'?const Icon(Icons.check_circle_outline,color:_adminAccent):TextButton(onPressed:()=>_payout(p),child:Text(p['status']=='requested'?'Одобрить':'Отметить перевод'))
     )))
    ]),
    ListView(padding:const EdgeInsets.all(14),children:_payments.map((p)=>Card(color:_adminPanel,child:ListTile(
     title:Text('${p['amount']} ${p['currency']} · ${p['provider']}'),
     subtitle:Text('Статус: ${p['status']} · бронь ${p['reservation_id']}',style:const TextStyle(color:_adminMuted,fontSize:10)),
     trailing:p['status']=='paid'&&p['provider']=='payme'?TextButton(onPressed:()=>_refund(p),child:const Text('Полный возврат')):const SizedBox.shrink()
    ))).toList()),
    ListView(padding:const EdgeInsets.all(14),children:[
     Card(color:_adminPanel,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Контакты Booking Home',style:TextStyle(fontWeight:FontWeight.bold)),
      const Text('Эти контакты видят гости. Личные телефоны владельцев здесь не используются.',style:TextStyle(color:_adminMuted,fontSize:11)),
      TextField(controller:_supportPhone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Телефон Booking Home')),
      TextField(controller:_supportWhatsApp,decoration:const InputDecoration(labelText:'Ссылка WhatsApp')),
      TextField(controller:_supportTelegram,decoration:const InputDecoration(labelText:'Ссылка Telegram')),
      const SizedBox(height:8),FilledButton(onPressed:_saveSupportContact,style:FilledButton.styleFrom(backgroundColor:_adminAccent,foregroundColor:Colors.black),child:const Text('Сохранить контакты')),
     ]))),
     const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('ЗАПРОСЫ ТОВАРОВ',style:TextStyle(color:_adminAccent,fontWeight:FontWeight.bold))),
     if(_supportRequests.isEmpty)const Text('Новых запросов нет.',style:TextStyle(color:_adminMuted))
     else ..._supportRequests.map((q)=>Card(color:_adminPanel,child:ListTile(
      title:Text('${q['product_name']} × ${q['quantity']}'),
      subtitle:Text('${q['details']??''} · ${q['status']}\\nОтвет владельца: ${q['owner_reply']??'нет'}',style:const TextStyle(color:_adminMuted,fontSize:10)),
      trailing:IconButton(onPressed:()=>_replySupport(q),icon:const Icon(Icons.reply,color:_adminAccent)),
     )))
    ])
   ]))
  ]))
 );
}
