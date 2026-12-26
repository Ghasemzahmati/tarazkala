import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/tarazkala_backend.dart';

class CustomerFeaturesPage extends StatefulWidget {
 const CustomerFeaturesPage({super.key});
 @override State<CustomerFeaturesPage> createState()=>_CustomerFeaturesPageState();
}
class _CustomerFeaturesPageState extends State<CustomerFeaturesPage> with SingleTickerProviderStateMixin {
 late final TabController tabs;
 bool loading=true; String? error; String referral='';
 int points=0,credit=0;
 List<Map<String,dynamic>> products=[],rewards=[],requests=[],sales=[],pointRows=[],creditRows=[];
 @override void initState(){super.initState();tabs=TabController(length:5,vsync:this);load();}
 @override void dispose(){tabs.dispose();super.dispose();}
 Future<void> load() async {
  if(!TarazKalaBackend.isSignedIn){setState(()=>loading=false);return;}
  setState(()=>loading=true);
  try {
   final r=await Future.wait([TarazKalaBackend.myProfile(),TarazKalaBackend.products(),TarazKalaBackend.rewardProducts(),TarazKalaBackend.myPurchaseRequests(),TarazKalaBackend.mySales(),TarazKalaBackend.myPointsLedger(),TarazKalaBackend.myCreditLedger()]);
   final p=r[5] as List<Map<String,dynamic>>; final c=r[6] as List<Map<String,dynamic>>;
   if(!mounted)return;
   setState(() {
    referral=(r[0] as Map<String,dynamic>?)?['referral_code']?.toString()??'';
    products=r[1] as List<Map<String,dynamic>>;
    rewards=r[2] as List<Map<String,dynamic>>;
    requests=r[3] as List<Map<String,dynamic>>;
    sales=r[4] as List<Map<String,dynamic>>;
    pointRows=p; creditRows=c;
    points=p.fold<int>(0,(s,x)=>s+((x['points'] as num?)?.toInt()??0));
    credit=c.fold<int>(0,(s,x)=>s+((x['amount'] as num?)?.toInt()??0));
    loading=false; error=null;
   });
  } catch(e){if(mounted)setState(() {loading=false;error=e.toString();});}
 }
 void msg(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));
 Future<void> request() async {
  if(products.isEmpty){msg('محصول فعالی وجود ندارد.');return;}
  int? id=(products.first['id'] as num).toInt(); final qty=TextEditingController(text:'1');final note=TextEditingController();
  await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,sd)=>AlertDialog(title:const Text('درخواست خرید'),content:Column(mainAxisSize:MainAxisSize.min,children:[
   DropdownButtonFormField<int>(value:id,items:products.map((p)=>DropdownMenuItem(value:(p['id'] as num).toInt(),child:Text(p['title'].toString()))).toList(),onChanged:(v)=>sd(()=>id=v),decoration:const InputDecoration(labelText:'محصول')),
   TextField(controller:qty,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تعداد')),
   TextField(controller:note,decoration:const InputDecoration(labelText:'توضیحات')),
   const Text('درخواست ابتدا برای بررسی مدیریت ارسال می‌شود و خرید قطعی نیست.',style:TextStyle(fontSize:11)),
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('انصراف')),FilledButton(onPressed:() async {final n=int.tryParse(qty.text);if(id==null||n==null||n<1){msg('تعداد معتبر وارد کنید.');return;}final p=products.firstWhere((x)=>(x['id'] as num).toInt()==id);try{await TarazKalaBackend.createPurchaseRequest(productId:id,title:p['title'].toString(),quantity:n,note:note.text);if(ctx.mounted)Navigator.pop(ctx);await load();msg('درخواست ارسال شد.');}catch(e){msg('خطا: $e');}},child:const Text('ارسال'))])));
  qty.dispose();note.dispose();
 }
 Future<void> review() async {
  if(products.isEmpty){msg('محصولی وجود ندارد.');return;}
  int? id=(products.first['id'] as num).toInt();int rating=5;final body=TextEditingController();
  await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,sd)=>AlertDialog(title:const Text('ثبت نظر محصول'),content:Column(mainAxisSize:MainAxisSize.min,children:[
   DropdownButtonFormField<int>(value:id,items:products.map((p)=>DropdownMenuItem(value:(p['id'] as num).toInt(),child:Text(p['title'].toString()))).toList(),onChanged:(v)=>sd(()=>id=v)),
   DropdownButtonFormField<int>(value:rating,items:List.generate(5,(i)=>DropdownMenuItem(value:i+1,child:Text('${i+1} از ۵ ستاره'))),onChanged:(v)=>sd(()=>rating=v??5)),
   TextField(controller:body,maxLines:3,decoration:const InputDecoration(labelText:'نظر شما')),
   const Text('نظر پس از تأیید مدیریت منتشر می‌شود.',style:TextStyle(fontSize:11)),
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('انصراف')),FilledButton(onPressed:() async {if(id==null||body.text.trim().length<3){msg('متن نظر را وارد کنید.');return;}try{await TarazKalaBackend.submitReview(productId:id!,rating:rating,body:body.text.trim());if(ctx.mounted)Navigator.pop(ctx);msg('نظر در انتظار تأیید است.');}catch(e){msg('خطا: $e');}},child:const Text('ثبت نظر'))])));
  body.dispose();
 }
 @override Widget build(BuildContext context){
  if(loading)return const Center(child:CircularProgressIndicator());
  if(!TarazKalaBackend.isSignedIn)return const Center(child:Text('ابتدا وارد حساب کاربری شوید.'));
  if(error!=null)return Center(child:Text('خطا: $error'));
  return Scaffold(appBar:AppBar(title:const Text('امکانات مشتری'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))],bottom:TabBar(controller:tabs,isScrollable:true,tabs:const[Tab(text:'امتیاز و اعتبار'),Tab(text:'کد معرفی'),Tab(text:'محصولات پاداش'),Tab(text:'درخواست خرید'),Tab(text:'صورت‌حساب‌ها')])),
  body:TabBarView(controller:tabs,children:[
   ListView(padding:const EdgeInsets.all(14),children:[Text('امتیاز فعلی: $points',style:const TextStyle(fontWeight:FontWeight.bold)),Text('اعتبار فعلی: $credit تومان',style:const TextStyle(fontWeight:FontWeight.bold)),const Divider(),const Text('گردش امتیازات'),...pointRows.map((x)=>ListTile(title:Text((x['description']??'').toString()),trailing:Text('${x['points']}'))),const Divider(),const Text('گردش اعتبار'),...creditRows.map((x)=>ListTile(title:Text((x['description']??'').toString()),trailing:Text('${x['amount']} تومان')))]),
   ListView(padding:const EdgeInsets.all(20),children:[const Text('کد اختصاصی معرفی شما',textAlign:TextAlign.center),const SizedBox(height:14),SelectableText(referral.isEmpty?'کد هنوز ایجاد نشده':referral,textAlign:TextAlign.center,style:const TextStyle(fontSize:28,fontWeight:FontWeight.bold)),FilledButton.icon(onPressed:referral.isEmpty?null:()=>Clipboard.setData(ClipboardData(text:referral)).then((_)=>msg('کپی شد')),icon:const Icon(Icons.copy),label:const Text('کپی کد')),const Text('امتیازدهی معرفی تا تصویب قوانین اقتصادی غیرفعال است.',textAlign:TextAlign.center)]),
   ListView(padding:const EdgeInsets.all(14),children:[
    Text('امتیاز قابل استفاده: $points',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
    const SizedBox(height:8),
    if(rewards.isEmpty)const ListTile(title:Text('مدیریت هنوز محصول پاداشی تعریف نکرده است.')),
    ...rewards.map((x){
      final rp=(x['required_points'] as num?)?.toInt()??0;
      final ok=points>=rp;
      final progress=rp<=0?1.0:(points/rp).clamp(0.0,1.0).toDouble();
      final remaining=(rp-points).clamp(0,rp);
      return Card(elevation:0,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Icon(ok?Icons.card_giftcard:Icons.lock_outline,color:ok?Colors.green:const Color(0xFF718096)),const SizedBox(width:8),Expanded(child:Text(x['title'].toString(),style:const TextStyle(fontWeight:FontWeight.bold))),Text(ok?'آماده دریافت':'در حال تکمیل')]),
        if((x['description']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(x['description'].toString())),
        const SizedBox(height:10),
        Text('نیاز: '+rp.toString()+' امتیاز'),
        const SizedBox(height:6),
        LinearProgressIndicator(value:progress,minHeight:7),
        const SizedBox(height:5),
        Text(ok?'امتیاز لازم تکمیل شده است.':'باقی‌مانده: '+remaining.toString()+' امتیاز',style:const TextStyle(fontSize:12)),
      ])));
    })
   ]),
   ListView(padding:const EdgeInsets.all(12),children:[FilledButton.icon(onPressed:request,icon:const Icon(Icons.add_shopping_cart),label:const Text('ثبت درخواست خرید')),if(requests.isEmpty)const ListTile(title:Text('درخواستی ثبت نشده است.')),...requests.map((x)=>ListTile(title:Text(x['product_title'].toString()),subtitle:Text('تعداد: ${x['quantity']} | وضعیت: ${_status(x['status'])}\n${x['admin_note']??''}'))),OutlinedButton.icon(onPressed:review,icon:const Icon(Icons.rate_review),label:const Text('ثبت نظر درباره محصول'))]),
   ListView(padding:const EdgeInsets.all(12),children:[
    if(sales.isEmpty)const ListTile(title:Text('صورت‌حسابی ثبت نشده است.')),
    ...sales.map((x){
      final saleId=(x['id'] as num?)?.toInt();
      final qty=(x['quantity'] as num?)?.toInt()??0;
      final unit=(x['unit_price'] as num?)?.toInt()??0;
      final total=qty*unit;
      final earned=pointRows.where((p)=>(p['sale_id'] as num?)?.toInt()==saleId).fold<int>(0,(sum,p)=>sum+((p['points'] as num?)?.toInt()??0));
      return Card(elevation:0,child:ListTile(
        leading:const Icon(Icons.receipt_long),
        title:Text((x['product_title']??'خرید').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
        subtitle:Text('تعداد: '+qty.toString()+' | مبلغ واحد: '+unit.toString()+' تومان\nامتیاز این خرید: '+earned.toString()),
        isThreeLine:true,
        trailing:Text(total.toString()+' تومان',style:const TextStyle(fontWeight:FontWeight.bold)),
      ));
    })
   ])
  ]));
 }
 String _status(dynamic s)=>switch(s?.toString()){'pending'=>'در انتظار بررسی','approved'=>'تأیید شده','rejected'=>'رد شده','invoiced'=>'فاکتور ثبت شده',_=>'نامشخص'};
}
