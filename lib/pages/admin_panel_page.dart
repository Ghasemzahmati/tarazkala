import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/tarazkala_backend.dart';

const _navy = Color(0xFF142B4A);
const _gold = Color(0xFFC9A34A);
const _muted = Color(0xFF718096);

class EnhancedAdminPanelPage extends StatefulWidget {
  const EnhancedAdminPanelPage({super.key});
  @override
  State<EnhancedAdminPanelPage> createState() => _EnhancedAdminPanelPageState();
}

class _EnhancedAdminPanelPageState extends State<EnhancedAdminPanelPage> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  bool loading = true;
  String? error;
  String search = '';
  List<Map<String,dynamic>> customers = [];
  List<Map<String,dynamic>> products = [];
  List<Map<String,dynamic>> sales = [];
  List<Map<String,dynamic>> requests = [];
  List<Map<String,dynamic>> reviews = [];
  List<Map<String,dynamic>> rewards = [];

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 7, vsync: this);
    refreshAll();
  }

  @override
  void dispose() { tabs.dispose(); super.dispose(); }

  Future<void> refreshAll() async {
    setState(() { loading = true; error = null; });
    try {
      final values = await Future.wait([
        TarazKalaBackend.customers(),
        TarazKalaBackend.adminProducts(),
        TarazKalaBackend.allSales(),
        TarazKalaBackend.adminPurchaseRequests(),
        TarazKalaBackend.adminReviews(),
        TarazKalaBackend.adminRewardProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        customers = values[0];
        products = values[1];
        sales = values[2];
        requests = values[3];
        reviews = values[4];
        rewards = values[5];
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> productDialog([Map<String,dynamic>? item]) async {
    final title = TextEditingController(text: (item?['title'] ?? '').toString());
    final subtitle = TextEditingController(text: (item?['subtitle'] ?? '').toString());
    final description = TextEditingController(text: (item?['description'] ?? '').toString());
    final pointsPerUnit = TextEditingController(text: ((item?['points_per_unit'] as num?)?.toInt() ?? 0).toString());
    final urls = (item?['image_urls'] as List?)?.cast<String>() ?? <String>[];
    final image = TextEditingController(text: urls.isEmpty ? '' : urls.first);
    XFile? selectedImage;
    bool active = item?['is_active'] != false;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx,setDialog) => AlertDialog(
      title: Text(item == null ? 'افزودن محصول' : 'ویرایش محصول'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'نام محصول')),
        TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'توضیح کوتاه')),
        TextField(controller: description, maxLines: 4, decoration: const InputDecoration(labelText: 'مشخصات و توضیحات')),
        TextField(controller: pointsPerUnit, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'امتیاز به ازای خرید هر عدد')),
        TextField(controller: image, decoration: const InputDecoration(labelText: 'آدرس تصویر (اختیاری)')),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await ImagePicker().pickImage(
              source: ImageSource.gallery,
              imageQuality: 85,
              maxWidth: 1800,
            );
            if (picked != null) {
              setDialog(() {
                selectedImage = picked;
                image.clear();
              });
            }
          },
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('انتخاب تصویر از گالری'),
        ),
        if (selectedImage != null) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(selectedImage!.path),
              height: 130,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          TextButton.icon(
            onPressed: () => setDialog(() => selectedImage = null),
            icon: const Icon(Icons.close),
            label: const Text('حذف تصویر انتخاب‌شده'),
          ),
        ],
        SwitchListTile(value: active, onChanged: (v)=>setDialog(()=>active=v), title: const Text('نمایش محصول برای مشتریان'), contentPadding: EdgeInsets.zero),
      ])),
      actions: [
        TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('انصراف')),
        FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('ذخیره')),
      ],
    )));
    if (saved == true && title.text.trim().isNotEmpty) {
      try {
        var imageUrl = image.text.trim();
        if (selectedImage != null) {
          imageUrl = await TarazKalaBackend.uploadProductImage(File(selectedImage!.path));
        }
        final pointValue = int.tryParse(pointsPerUnit.text.trim());
        if (pointValue == null || pointValue < 0) { message('امتیاز هر محصول باید عدد صفر یا بیشتر باشد.'); return; }
        if (item == null) {
          await TarazKalaBackend.addProduct(title:title.text.trim(),subtitle:subtitle.text.trim(),description:description.text.trim(),imageUrl:imageUrl,pointsPerUnit:pointValue);
          if (!active) {
            final latest = await TarazKalaBackend.adminProducts();
            final created = latest.firstWhere((p)=>p['title']==title.text.trim());
            await TarazKalaBackend.updateProduct(id:(created['id'] as num).toInt(),title:title.text.trim(),subtitle:subtitle.text.trim(),description:description.text.trim(),imageUrl:imageUrl,isActive:false,pointsPerUnit:pointValue);
          }
        } else {
          await TarazKalaBackend.updateProduct(id:(item['id'] as num).toInt(),title:title.text.trim(),subtitle:subtitle.text.trim(),description:description.text.trim(),imageUrl:imageUrl,isActive:active,pointsPerUnit:pointValue);
        }
        message('اطلاعات محصول ذخیره شد.');
        await refreshAll();
      } catch(e) { message('خطا در ذخیره محصول: $e'); }
    }
    title.dispose(); subtitle.dispose(); description.dispose(); pointsPerUnit.dispose(); image.dispose();
  }

  Future<void> deleteProduct(Map<String,dynamic> item) async {
    final ok = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title: const Text('حذف محصول'),
      content: Text('محصول «${item['title']}» حذف شود؟ اگر سابقه خرید داشته باشد، نام آن در سوابق خرید حفظ می‌شود.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))],
    ));
    if(ok==true) { try { await TarazKalaBackend.deleteProduct((item['id'] as num).toInt()); message('محصول حذف شد.'); await refreshAll(); } catch(e) { message('خطا: $e'); } }
  }

  Future<void> saleDialog(Map<String,dynamic> customer) async {
    if (products.isEmpty) { message('ابتدا محصول را در بخش محصولات ثبت کنید.'); return; }
    int? productId = (products.first['id'] as num).toInt();
    final quantity=TextEditingController(text:'1');
    final price=TextEditingController(); final note=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,sd)=>AlertDialog(
      title:Text('ثبت صورت‌حساب خرید تلفنی برای ${customer['full_name'] ?? 'مشتری'}'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<int>(
          value: productId,
          isExpanded: true,
          items: products.map((p)=>DropdownMenuItem<int>(
            value:(p['id'] as num).toInt(),
            child:Text((p['title']??'').toString(),overflow:TextOverflow.ellipsis),
          )).toList(),
          onChanged:(v)=>sd(()=>productId=v),
          decoration:const InputDecoration(labelText:'محصول'),
        ),
        TextField(controller:quantity,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تعداد')),
        TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'قیمت واحد (تومان)')),
        TextField(controller:note,decoration:const InputDecoration(labelText:'توضیحات (اختیاری)')),
        if(productId!=null) Text('امتیاز هر عدد: ${products.firstWhere((p)=>(p['id'] as num).toInt()==productId)['points_per_unit'] ?? 0}',style:const TextStyle(fontSize:12)),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ثبت صورت‌حساب'))],
    )));
    if(ok==true) {
      final q=int.tryParse(quantity.text.trim()); final p=int.tryParse(price.text.trim());
      if(productId==null || q==null || q<1 || p==null || p<0) { message('اطلاعات خرید معتبر نیست.'); }
      else { try {
        final selected=products.firstWhere((x)=>(x['id'] as num).toInt()==productId);
        await TarazKalaBackend.recordSale(customerId:customer['user_id'].toString(),productId:productId,productTitle:selected['title'].toString(),quantity:q,unitPrice:p,note:note.text.trim());
        final each=(selected['points_per_unit'] as num?)?.toInt()??0;
        message(each>0?'صورت‌حساب ثبت شد و ${q*each} امتیاز به مشتری تعلق گرفت.':'صورت‌حساب ثبت شد؛ برای این محصول امتیازی تعریف نشده است.');
        await refreshAll();
      } catch(e) { message('خطا در ثبت خرید: $e'); } }
    }
    quantity.dispose(); price.dispose(); note.dispose();
  }

  Future<void> pointsDialog(Map<String,dynamic> customer, {String initialDescription = ''}) async {
    final amount=TextEditingController(); final description=TextEditingController(text:initialDescription);
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('ثبت امتیاز برای ${customer['full_name'] ?? 'مشتری'}'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'مقدار امتیاز (منفی یا مثبت)')),
        TextField(controller:description,maxLines:2,decoration:const InputDecoration(labelText:'علت ثبت امتیاز')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ثبت'))],
    ));
    if(ok==true) {
      final value=int.tryParse(amount.text.trim());
      if(value==null || value==0 || description.text.trim().isEmpty) message('مقدار و علت امتیاز را کامل وارد کنید.');
      else { try { await TarazKalaBackend.addPoints(customerId:customer['user_id'].toString(),points:value,description:description.text.trim()); message('امتیاز ثبت شد.'); }
      catch(e) { message('خطا در ثبت امتیاز: $e'); } }
    }
    amount.dispose(); description.dispose();
  }

  Future<void> customerDetails(Map<String,dynamic> customer) async {
    showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>CustomerAdminDetails(customer:customer));
  }

  Future<void> showReferralSummary(Map<String,dynamic> customer) async {
    final referred=customers.where((x)=>x['referred_by']?.toString()==customer['user_id'].toString()).toList();
    final rows=referred.map((person) {
      final personSales=sales.where((s)=>s['customer_id']?.toString()==person['user_id'].toString()).toList();
      final amount=personSales.fold<int>(0,(sum,s)=>sum+(((s['unit_price'] as num?)?.toInt()??0)*((s['quantity'] as num?)?.toInt()??0)));
      return {'person':person,'sales':personSales,'amount':amount};
    }).toList();
    final total=rows.fold<int>(0,(sum,r)=>sum+(r['amount'] as int));
    if(!mounted) return;
    showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>FractionallySizedBox(
      heightFactor:.78,
      child:SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('گزارش معرفی‌های ${customer['full_name']??customer['phone']??'مشتری'}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
        const SizedBox(height:8),
        Text('تعداد افراد معرفی‌شده: ${rows.length} نفر'),
        Text('مجموع خرید ثبت‌شده: $total تومان',style:const TextStyle(fontWeight:FontWeight.bold)),
        const Divider(height:20),
        Expanded(child:ListView(children:rows.map((r) {
          final person=r['person'] as Map<String,dynamic>;
          final amount=r['amount'] as int;
          final personSales=r['sales'] as List<Map<String,dynamic>>;
          return Card(elevation:0,child:ListTile(
            title:Text((person['full_name']??'بدون نام').toString()),
            subtitle:Text('${person['phone']??''} | تعداد فاکتور: ${personSales.length}'),
            trailing:Text('$amount تومان',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:12)),
          ));
        }).toList())),
      ]))),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:AppBar(title:const Text('مدیریت ترازکالا'),actions:[IconButton(onPressed:refreshAll,icon:const Icon(Icons.refresh))],
        bottom:TabBar(controller:tabs,isScrollable:true,tabs:const[
          Tab(text:'محصولات'),Tab(text:'مشتریان'),Tab(text:'خریدها'),Tab(text:'امتیازها'),Tab(text:'درخواست خرید'),Tab(text:'نظرات'),Tab(text:'پاداش‌ها'),
        ])),
      body:loading ? const Center(child:CircularProgressIndicator()) : error!=null
        ? Center(child:Padding(padding:const EdgeInsets.all(20),child:Text('خطا در دریافت اطلاعات: $error')))
        : TabBarView(controller:tabs,children:[
          _productsTab(),_customersTab(),_salesTab(),_pointsTab(),_requestsTab(),_reviewsTab(),_rewardsTab(),
        ]),
    );
  }

  Widget _productsTab()=>ListView(padding:const EdgeInsets.all(14),children:[
    FilledButton.icon(onPressed:()=>productDialog(),icon:const Icon(Icons.add),label:const Text('افزودن محصول جدید')),
    const SizedBox(height:10),
    if(products.isEmpty) const Center(child:Padding(padding:EdgeInsets.all(20),child:Text('محصولی ثبت نشده است.'))),
    ...products.map((p)=>Card(elevation:0,child:ListTile(
      leading:const CircleAvatar(backgroundColor:Color(0xFFF0F3F8),child:Icon(Icons.inventory_2_outlined,color:_navy)),
      title:Text((p['title']??'').toString()),
      subtitle:Text(p['is_active']==true?'فعال و قابل نمایش':'غیرفعال'),
      trailing:PopupMenuButton<String>(onSelected:(v){if(v=='edit') productDialog(p); if(v=='delete') deleteProduct(p);},itemBuilder:(_)=>const[
        PopupMenuItem(value:'edit',child:Text('ویرایش / فعال‌سازی')),
        PopupMenuItem(value:'delete',child:Text('حذف')),
      ]),
    ))),
  ]);

  Widget _customersTab(){
    final filtered=customers.where((c){
      final q=search.trim().toLowerCase();
      return q.isEmpty || (c['full_name']??'').toString().toLowerCase().contains(q) || (c['phone']??'').toString().contains(q);
    }).toList();
    return Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'جست‌وجوی نام یا موبایل مشتری',border:OutlineInputBorder()))),
      Expanded(child:ListView.builder(itemCount:filtered.length,itemBuilder:(ctx,i){
        final c=filtered[i];
        final status=(c['approval_status']??'pending').toString();
        final referredBy=(c['referred_by']??'').toString();
        final referrerMatches=referredBy.isEmpty?<Map<String,dynamic>>[]:customers.where((x)=>x['user_id'].toString()==referredBy).toList();
        final referrer=referrerMatches.isEmpty?null:referrerMatches.first;
        final referredCustomers=customers.where((x)=>x['referred_by']?.toString()==c['user_id'].toString()).toList();
        final referredIds=referredCustomers.map((x)=>x['user_id'].toString()).toSet();
        final referredSales=sales.where((s)=>referredIds.contains(s['customer_id']?.toString())).toList();
        final referredTotal=referredSales.fold<int>(0,(sum,s)=>sum+(((s['unit_price'] as num?)?.toInt()??0)*((s['quantity'] as num?)?.toInt()??0)));
        final statusLabel=status=='approved'?'تأییدشده':status=='rejected'?'ردشده':'در انتظار تأیید';
        final subtitleParts=<String>[
          (c['phone']??'شماره ثبت نشده').toString(),
          'وضعیت: $statusLabel',
          if((c['referral_code']??'').toString().isNotEmpty) 'کد معرفی: ${c['referral_code']}',
          if(referrer!=null) 'معرف: ${referrer['full_name']??referrer['phone']??'مشتری'}',
          if(referredCustomers.isNotEmpty) 'زیرمجموعه: ${referredCustomers.length} نفر | خرید ثبت‌شده: $referredTotal تومان',
        ];
        return Card(elevation:0,margin:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:ListTile(
          leading:CircleAvatar(backgroundColor:status=='approved'?const Color(0xFFE7F4EC):const Color(0xFFFFF3DC),child:Icon(status=='approved'?Icons.person:Icons.hourglass_top,color:_navy)),
          title:Text((c['full_name']??'بدون نام').toString()),
          subtitle:Text(subtitleParts.join(' | ')),
          isThreeLine:subtitleParts.length>2,
          onTap:()=>customerDetails(c),
          trailing:PopupMenuButton<String>(onSelected:(v) async {
            if(v=='sale') saleDialog(c);
            if(v=='points') pointsDialog(c);
            if(v=='details') customerDetails(c);
            if(v=='approve'||v=='reject'||v=='pending') {
              try {
                await TarazKalaBackend.setCustomerApproval(userId:c['user_id'].toString(),status:v=='approve'?'approved':v=='reject'?'rejected':'pending');
                message(v=='approve'?'عضویت مشتری تأیید شد.':v=='reject'?'عضویت مشتری رد شد.':'وضعیت مشتری به انتظار تأیید تغییر کرد.');
                await refreshAll();
              } catch(e) { message('تغییر وضعیت ناموفق بود: $e'); }
            }
            if(v=='referralDetails') showReferralSummary(c);
            if(v=='referralPoints') pointsDialog(c,initialDescription:'پاداش معرفی مشتریان پس از خرید واقعی');
          },itemBuilder:(_)=>[
            const PopupMenuItem(value:'details',child:Text('جزئیات مشتری')),
            if(referredCustomers.isNotEmpty) const PopupMenuItem(value:'referralDetails',child:Text('گزارش خرید افراد معرفی‌شده')),
            if(status!='approved') const PopupMenuItem(value:'approve',child:Text('تأیید عضویت')),
            if(status!='rejected') const PopupMenuItem(value:'reject',child:Text('رد عضویت')),
            if(status!='pending') const PopupMenuItem(value:'pending',child:Text('بازگردانی به انتظار تأیید')),
            const PopupMenuItem(value:'sale',child:Text('ثبت خرید تلفنی')),
            const PopupMenuItem(value:'points',child:Text('ثبت امتیاز')),
            if(referredSales.isNotEmpty) const PopupMenuItem(value:'referralPoints',child:Text('ثبت پاداش معرفی پس از خرید')),
          ]),
        ));
      })),
    ]);
  }

  Widget _salesTab()=>ListView(padding:const EdgeInsets.all(12),children:[
    Text('تعداد خریدهای ثبت‌شده: ${sales.length}',style:const TextStyle(fontWeight:FontWeight.bold)),
    const SizedBox(height:8),
    if(sales.isEmpty) const Text('هنوز خریدی ثبت نشده است.'),
    ...sales.map((s)=>Card(elevation:0,child:ListTile(
      leading:const Icon(Icons.receipt_long,color:_navy),
      title:Text((s['product_title']??'خرید').toString()),
      subtitle:Text('تعداد: ${s['quantity']}  |  مشتری: ${s['customer_id']}'),
      trailing:Text('${((s['unit_price'] as num?)??0).toInt()*((s['quantity'] as num?)??0).toInt()} تومان',style:const TextStyle(fontSize:11)),
    ))),
  ]);


  Widget _requestsTab()=>ListView(padding:const EdgeInsets.all(12),children:[
    if(requests.isEmpty) const Text('درخواست خریدی ثبت نشده است.'),
    ...requests.map((r)=>Card(elevation:0,child:ListTile(
      title:Text((r['product_title']??'').toString()),
      subtitle:Text('تعداد: ${r['quantity']} | مشتری: ${r['customer_id']}\nوضعیت: ${r['status']}'),
      isThreeLine:true,
      trailing:PopupMenuButton<String>(onSelected:(v) async {try{await TarazKalaBackend.updatePurchaseRequest(id:(r['id'] as num).toInt(),status:v);message(v=='approved'?'درخواست تأیید شد.':'درخواست رد شد.');await refreshAll();}catch(e){message('خطا: $e');}},itemBuilder:(_)=>const[PopupMenuItem(value:'approved',child:Text('تأیید درخواست')),PopupMenuItem(value:'rejected',child:Text('رد درخواست'))]),
    ))),
  ]);

  Widget _reviewsTab()=>ListView(padding:const EdgeInsets.all(12),children:[
    if(reviews.isEmpty) const Text('نظری برای بررسی وجود ندارد.'),
    ...reviews.map((r)=>Card(elevation:0,child:ListTile(
      title:Text('امتیاز: ${r['rating']} از ۵'),
      subtitle:Text((r['body']??'').toString()),
      isThreeLine:true,
      trailing:PopupMenuButton<String>(onSelected:(v) async {try{await TarazKalaBackend.reviewModerate(id:(r['id'] as num).toInt(),status:v);message(v=='approved'?'نظر منتشر شد.':'نظر رد شد.');await refreshAll();}catch(e){message('خطا: $e');}},itemBuilder:(_)=>const[PopupMenuItem(value:'approved',child:Text('تأیید و انتشار')),PopupMenuItem(value:'rejected',child:Text('رد نظر'))]),
    ))),
  ]);

  Future<void> rewardDialog([Map<String,dynamic>? item]) async {
    final title=TextEditingController(text:(item?['title']??'').toString());
    final description=TextEditingController(text:(item?['description']??'').toString());
    final requiredPoints=TextEditingController(text:((item?['required_points'] as num?)?.toInt()??0).toString());
    bool active=item?['is_active']!=false;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,sd)=>AlertDialog(
      title:Text(item==null?'تعریف پاداش جدید':'ویرایش پاداش'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,decoration:const InputDecoration(labelText:'عنوان پاداش')),
        TextField(controller:description,maxLines:3,decoration:const InputDecoration(labelText:'توضیحات پاداش')),
        TextField(controller:requiredPoints,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'امتیاز موردنیاز')),
        SwitchListTile(value:active,onChanged:(v)=>sd(()=>active=v),title:const Text('فعال و قابل نمایش برای مشتری'),contentPadding:EdgeInsets.zero),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ذخیره'))],
    )));
    if(ok==true){
      final pts=int.tryParse(requiredPoints.text.trim());
      if(title.text.trim().isEmpty||pts==null||pts<0){message('عنوان و امتیاز معتبر وارد کنید.');}
      else{try{await TarazKalaBackend.saveRewardProduct(id:(item?['id'] as num?)?.toInt(),title:title.text.trim(),description:description.text.trim(),requiredPoints:pts,isActive:active);message('پاداش ذخیره شد.');await refreshAll();}catch(e){message('خطا در ذخیره پاداش: $e');}}
    }
    title.dispose();description.dispose();requiredPoints.dispose();
  }

  Future<void> deleteReward(Map<String,dynamic> item) async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('حذف پاداش'),
      content:Text('پاداش «${item['title']}» حذف شود؟'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))],
    ));
    if(ok==true){try{await TarazKalaBackend.deleteRewardProduct((item['id'] as num).toInt());message('پاداش حذف شد.');await refreshAll();}catch(e){message('خطا: $e');}}
  }

  Widget _rewardsTab()=>ListView(padding:const EdgeInsets.all(14),children:[
    const Text('برای هر پاداش، حداقل امتیاز لازم را تعیین کنید. مشتریان پاداش‌های فعال و میزان امتیاز موردنیاز را می‌بینند.',style:TextStyle(color:_muted,height:1.6)),
    const SizedBox(height:10),
    FilledButton.icon(onPressed:()=>rewardDialog(),icon:const Icon(Icons.card_giftcard),label:const Text('تعریف پاداش جدید')),
    const SizedBox(height:8),
    if(rewards.isEmpty)const Text('هنوز پاداشی تعریف نشده است.'),
    ...rewards.map((r)=>Card(elevation:0,child:ListTile(
      leading:const Icon(Icons.card_giftcard,color:_gold),
      title:Text((r['title']??'').toString()),
      subtitle:Text('${r['required_points']} امتیاز موردنیاز | ${r['is_active']==true?'فعال':'غیرفعال'}'),
      trailing:PopupMenuButton<String>(onSelected:(v){if(v=='edit')rewardDialog(r);if(v=='delete')deleteReward(r);},itemBuilder:(_)=>const[PopupMenuItem(value:'edit',child:Text('ویرایش')),PopupMenuItem(value:'delete',child:Text('حذف'))]),
    ))),
  ]);

  Widget _pointsTab()=>ListView(padding:const EdgeInsets.all(14),children:[
    const Icon(Icons.stars,size:42,color:_gold),
    const Text('امتیازها به‌صورت دستی ثبت می‌شوند؛ هیچ پاداش خودکاری در این نسخه محاسبه نمی‌شود.',textAlign:TextAlign.center,style:TextStyle(height:1.8,color:_muted)),
    const SizedBox(height:12),
    const Text('برای افزودن یا کسر امتیاز، مشتری را در بخش «مشتریان» انتخاب کنید و گزینه ثبت امتیاز را بزنید.'),
    const SizedBox(height:12),
    OutlinedButton.icon(onPressed:()=>tabs.animateTo(1),icon:const Icon(Icons.people_outline),label:const Text('رفتن به فهرست مشتریان')),
  ]);
}

class CustomerAdminDetails extends StatefulWidget {
  final Map<String,dynamic> customer;
  const CustomerAdminDetails({super.key,required this.customer});
  @override
  State<CustomerAdminDetails> createState()=>_CustomerAdminDetailsState();
}
class _CustomerAdminDetailsState extends State<CustomerAdminDetails>{
  bool loading=true; List<Map<String,dynamic>> sales=[]; List<Map<String,dynamic>> points=[]; String? error;
  @override void initState(){super.initState();load();}
  Future<void> load() async{
    try{
      final id=widget.customer['user_id'].toString();
      final all=await TarazKalaBackend.allSales();
      final pts=await TarazKalaBackend.customerPoints(id);
      if(!mounted)return;
      setState(() {
        sales = all.where((s) => s['customer_id'] == id).toList();
        points = pts;
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
  }
  @override Widget build(BuildContext context)=>SafeArea(child:Padding(
    padding:EdgeInsets.only(left:18,right:18,top:20,bottom:MediaQuery.of(context).viewInsets.bottom+20),
    child:loading?const SizedBox(height:180,child:Center(child:CircularProgressIndicator())):error!=null?Text('خطا: $error'):ListView(shrinkWrap:true,children:[
      Text((widget.customer['full_name']??'مشتری').toString(),style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      Text((widget.customer['phone']??'').toString(),style:const TextStyle(color:_muted)),
      Text('وضعیت عضویت: ${widget.customer['approval_status']=='approved'?'تأییدشده':widget.customer['approval_status']=='rejected'?'ردشده':'در انتظار تأیید'}',style:const TextStyle(color:_muted)),
      if((widget.customer['referral_code']??'').toString().isNotEmpty) Text('کد معرفی مشتری: ${widget.customer['referral_code']}'),
      if((widget.customer['referred_by']??'').toString().isNotEmpty) Text('معرف این مشتری: ${widget.customer['referred_by']}'),
      const SizedBox(height:14),
      Text('سوابق خرید: ${sales.length}',style:const TextStyle(fontWeight:FontWeight.bold)),
      ...sales.map((s)=>ListTile(dense:true,leading:const Icon(Icons.shopping_bag_outlined),title:Text((s['product_title']??'').toString()),subtitle:Text('تعداد: ${s['quantity']}'))),
      const Divider(),
      const Text('گردش امتیازات',style:TextStyle(fontWeight:FontWeight.bold)),
      ...points.map((p)=>ListTile(dense:true,leading:const Icon(Icons.stars,color:_gold),title:Text((p['description']??'').toString()),trailing:Text('${p['points']}'))),
    ]),
  ));
}
