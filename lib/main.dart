import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/arianet_config.dart';
import 'services/tarazkala_backend.dart';
import 'pages/admin_panel_page.dart';
import 'pages/customer_features_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: ArianetConfig.endpoint,
    anonKey: ArianetConfig.anonKey,
  );
  try {
    await TarazKalaBackend.enforceApprovalOnCurrentSession();
  } catch (_) {
    // Unapproved restored sessions are signed out by the backend guard.
  }
  runApp(const TarazKalaApp());
}

const navy = Color(0xFF142B4A);
const gold = Color(0xFFC9A34A);
const ink = Color(0xFF172235);
const muted = Color(0xFF718096);
const page = Color(0xFFF5F7FA);

class TarazKalaApp extends StatelessWidget {
  const TarazKalaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, secondary: gold),
      scaffoldBackgroundColor: page,
      textTheme: GoogleFonts.vazirmatnTextTheme(),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: navy, elevation: 0, centerTitle: false),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ترازکالا',
      theme: base,
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const MainShell(),
    );
  }
}

class Product {
  final int? id;
  final String title;
  final String subtitle;
  final String description;
  final String imageUrl;
  const Product({this.id, required this.title, this.subtitle = '', this.description = '', this.imageUrl = ''});

  factory Product.fromMap(Map<String, dynamic> row) {
    final rawImages = row['image_urls'];
    String image = '';
    if (rawImages is List && rawImages.isNotEmpty) {
      image = rawImages.first?.toString().trim() ?? '';
    } else if (rawImages is String && rawImages.trim().isNotEmpty) {
      image = rawImages.trim();
      if (image.startsWith('{') && image.endsWith('}')) {
        image = image.substring(1, image.length - 1).trim();
      }
      image = image.replaceAll('"', '').trim();
    }
    return Product(
      id: (row['id'] as num?)?.toInt(),
      title: (row['title'] ?? '').toString(),
      subtitle: (row['subtitle'] ?? '').toString(),
      description: (row['description'] ?? '').toString(),
      imageUrl: image,
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  final titles = const ['خانه', 'محصولات', 'درخواست‌های من', 'حساب من'];
  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onOpenProducts: () => setState(() => index = 1), onProduct: openProduct),
      ProductsPage(onProduct: openProduct),
      const EmptySection(title: 'درخواست‌های من', icon: Icons.receipt_long, message: 'پس از ثبت استعلام، وضعیت درخواست‌هایتان در این بخش نمایش داده می‌شود.'),
      const AccountPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const BrandMark(size: 34),
          const SizedBox(width: 10),
          Text(titles[index], style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthPage())), icon: const Icon(Icons.person_outline))],
      ),
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'محصولات'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'درخواست‌ها'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حساب من'),
        ],
      ),
    );
  }

  void openProduct(Product product) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductPage(product: product)));
  }
}

class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 42});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: SvgPicture.asset(
      'assets/images/tarazkala_logo.svg',
      fit: BoxFit.contain,
      semanticsLabel: 'لوگوی ترازکالا',
    ),
  );
}

class HomePage extends StatefulWidget {
  final VoidCallback onOpenProducts;
  final ValueChanged<Product> onProduct;
  const HomePage({super.key, required this.onOpenProducts, required this.onProduct});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  bool loading = true;
  List<Product> items = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final rows = await TarazKalaBackend.products();
      if (!mounted) return;
      setState(() { items = rows.map(Product.fromMap).toList(); loading = false; });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(18),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [navy, Color(0xFF24466E)]), borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ترازکالا', style: TextStyle(color: gold, fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('خرید مطمئن،\\nهمکاری هوشمندانه', style: TextStyle(color: Colors.white, fontSize: 24, height: 1.6, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('محصول موردنظرتان را انتخاب کنید و قیمت و شرایط را استعلام بگیرید.', style: TextStyle(color: Colors.white70, height: 1.9)),
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: widget.onOpenProducts, icon: const Icon(Icons.arrow_back), label: const Text('مشاهده محصولات'), style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: navy)),
          ]),
        ),
        const SizedBox(height: 24),
        const SectionHeading('محصولات منتخب'),
        const SizedBox(height: 12),
        if (loading && items.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
        if (!loading && items.isEmpty) const Text('هنوز محصول فعالی منتشر نشده است.'),
        ...items.take(4).map((p) => Padding(padding: const EdgeInsets.only(bottom: 10), child: ProductTile(product: p, onTap: () => widget.onProduct(p), featured: true))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _InfoCard(icon: Icons.price_check, title: 'استعلام قیمت', text: 'بدون نمایش عمومی قیمت')),
          const SizedBox(width: 10),
          Expanded(child: _InfoCard(icon: Icons.support_agent, title: 'پشتیبانی', text: 'پیگیری درخواست شما')),
        ]),
        const SizedBox(height: 22),
        OutlinedButton.icon(onPressed: widget.onOpenProducts, icon: const Icon(Icons.grid_view), label: const Text('مشاهده همه محصولات')),
      ],
    ),
  );
}

class ProductsPage extends StatefulWidget {
  final ValueChanged<Product> onProduct;
  const ProductsPage({super.key, required this.onProduct});
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}
class _ProductsPageState extends State<ProductsPage> {
  bool loading = true;
  String? error;
  List<Product> items = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final rows = await TarazKalaBackend.products();
      if (!mounted) return;
      setState(() { items = rows.map(Product.fromMap).toList(); loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: load,
    child: ListView(padding: const EdgeInsets.all(18), physics: const AlwaysScrollableScrollPhysics(), children: [
      const Text('محصولات ترازکالا', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
      const SizedBox(height: 6),
      const Text('برای دریافت قیمت، وارد صفحه محصول شوید و استعلام ثبت کنید.', style: TextStyle(color: muted, height: 1.8)),
      const SizedBox(height: 14),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
      if (error != null) Text('خطا در دریافت محصولات: $error'),
      if (!loading && error == null && items.isEmpty) const Text('هنوز محصول فعالی منتشر نشده است.'),
      ...items.map((p) => Padding(padding: const EdgeInsets.only(bottom: 10), child: ProductTile(product: p, onTap: () => widget.onProduct(p)))),
    ]),
  );
}

class ProductImage extends StatefulWidget {
  final String url;
  final double height;
  final double width;
  final BoxFit fit;
  const ProductImage({super.key, required this.url, required this.height, required this.width, this.fit = BoxFit.cover});

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  Future<Uint8List>? storageImage;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant ProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _prepare();
  }

  void _prepare() {
    final value = widget.url.trim();
    final uri = Uri.tryParse(value);
    if (value.isNotEmpty && uri != null && uri.pathSegments.contains('product-images')) {
      storageImage = TarazKalaBackend.downloadProductImage(value);
    } else {
      storageImage = null;
    }
  }

  Widget _placeholder({bool failed = false}) => Container(
    height: widget.height,
    width: widget.width,
    color: const Color(0xFFF0F3F8),
    alignment: Alignment.center,
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(failed ? Icons.broken_image_outlined : Icons.inventory_2_outlined, color: navy, size: 30),
      if (failed) const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text('بارگذاری تصویر ناموفق بود', textAlign: TextAlign.center, style: TextStyle(fontSize: 9, color: muted)),
      ),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final value = widget.url.trim();
    if (value.isEmpty) return _placeholder();
    if (storageImage != null) {
      return FutureBuilder<Uint8List>(
        future: storageImage,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Container(
              height: widget.height,
              width: widget.width,
              color: const Color(0xFFF0F3F8),
              alignment: Alignment.center,
              child: const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          if (snapshot.hasData) {
            return Image.memory(
              snapshot.data!,
              height: widget.height,
              width: widget.width,
              fit: widget.fit,
              errorBuilder: (_, __, ___) => _placeholder(failed: true),
            );
          }
          // Fallback to the public URL if Storage's authenticated download fails.
          return Image.network(
            value,
            height: widget.height,
            width: widget.width,
            fit: widget.fit,
            errorBuilder: (_, __, ___) => _placeholder(failed: true),
          );
        },
      );
    }
    if (Uri.tryParse(value)?.hasScheme != true) return _placeholder(failed: true);
    return Image.network(
      value,
      height: widget.height,
      width: widget.width,
      fit: widget.fit,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : Container(height: widget.height, width: widget.width, color: const Color(0xFFF0F3F8), alignment: Alignment.center, child: const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
      errorBuilder: (_, __, ___) => _placeholder(failed: true),
    );
  }
}

class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final bool featured;
  const ProductTile({super.key, required this.product, required this.onTap, this.featured = false});
  @override
  Widget build(BuildContext context) => Card(
    elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE7ECF2))),
    child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: ProductImage(url: product.imageUrl, width: featured ? 74 : 58, height: featured ? 74 : 58),
      ),
      const SizedBox(width: 13),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(product.title, style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
        const SizedBox(height: 4),
        Text(product.subtitle, style: const TextStyle(color: muted, fontSize: 12, height: 1.6)),
        const SizedBox(height: 5),
        const Text('استعلام قیمت', style: TextStyle(color: navy, fontWeight: FontWeight.bold, fontSize: 12)),
      ])),
      const Icon(Icons.chevron_left, color: muted),
    ]))),
  );
}

class ProductPage extends StatefulWidget {
  final Product product;
  const ProductPage({super.key, required this.product});
  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  List<Map<String, dynamic>> reviews = [];
  bool reviewsLoading = true;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    loadReviews();
  }

  Future<void> loadReviews() async {
    final id = widget.product.id;
    if (id == null) {
      if (mounted) setState(() => reviewsLoading = false);
      return;
    }
    try {
      final rows = await TarazKalaBackend.reviewsForProduct(id);
      if (mounted) setState(() { reviews = rows; reviewsLoading = false; });
    } catch (_) {
      if (mounted) setState(() => reviewsLoading = false);
    }
  }

  Future<void> writeReview() async {
    if (!TarazKalaBackend.isSignedIn) {
      final go = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('ورود به حساب کاربری'),
        content: const Text('برای ثبت نظر ابتدا وارد حساب کاربری ترازکالا شوید.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ورود / ثبت‌نام')),
        ],
      ));
      if (go == true && mounted) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthPage()));
      }
      if (!TarazKalaBackend.isSignedIn || !mounted) return;
    }

    int rating = 5;
    final body = TextEditingController();
    final sent = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: const Text('ثبت نظر درباره محصول'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<int>(
          value: rating,
          decoration: const InputDecoration(labelText: 'امتیاز شما'),
          items: List.generate(5, (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1} از ۵ ستاره'))),
          onChanged: (v) => setDialog(() => rating = v ?? 5),
        ),
        const SizedBox(height: 10),
        TextField(controller: body, maxLines: 4, decoration: const InputDecoration(labelText: 'متن نظر شما', border: OutlineInputBorder())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ارسال نظر')),
      ],
    )));
    if (sent == true) {
      if (body.text.trim().length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('متن نظر باید حداقل ۳ حرف باشد.')));
      } else {
        setState(() => sending = true);
        try {
          await TarazKalaBackend.submitReview(productId: widget.product.id!, rating: rating, body: body.text.trim());
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نظر شما ثبت شد و پس از تأیید مدیریت نمایش داده می‌شود.')));
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ثبت نظر ناموفق بود: $e')));
        } finally {
          if (mounted) setState(() => sending = false);
        }
      }
    }
    body.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('جزئیات محصول')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 230,
          width: double.infinity,
          color: const Color(0xFFE9EEF5),
          alignment: Alignment.center,
          child: ProductImage(url: widget.product.imageUrl, height: 230, width: double.infinity, fit: BoxFit.contain),
        ),
      ),
      const SizedBox(height: 20),
      Text(widget.product.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)),
      const SizedBox(height: 8),
      Text(widget.product.description, style: const TextStyle(color: muted, height: 2)),
      const SizedBox(height: 18),
      const _Notice(text: 'قیمت محصولات در اپلیکیشن به‌صورت عمومی نمایش داده نمی‌شود. پس از بررسی درخواست، قیمت و شرایط برای شما ارسال خواهد شد.'),
      const SizedBox(height: 22),
      FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QuotePage(product: widget.product))), icon: const Icon(Icons.request_quote_outlined), label: const Text('درخواست استعلام قیمت')),
      const SizedBox(height: 26),
      const Divider(),
      const Text('نظرات مشتریان', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
      const SizedBox(height: 8),
      if (reviewsLoading) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
      if (!reviewsLoading && reviews.isEmpty) const Text('هنوز نظری برای این محصول منتشر نشده است.', style: TextStyle(color: muted)),
      ...reviews.map((r) => Card(
        elevation: 0,
        child: ListTile(
          leading: const Icon(Icons.account_circle_outlined, color: navy),
          title: Text('${r['rating']} از ۵ ستاره'),
          subtitle: Text((r['body'] ?? '').toString()),
        ),
      )),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: sending ? null : writeReview,
        icon: const Icon(Icons.rate_review_outlined),
        label: Text(sending ? 'در حال ارسال...' : 'ثبت نظر درباره این محصول'),
      ),
    ]),
  );
}

class QuotePage extends StatefulWidget {
  final Product product;
  const QuotePage({super.key, required this.product});
  @override
  State<QuotePage> createState() => _QuotePageState();
}
class _QuotePageState extends State<QuotePage> {
  final quantity=TextEditingController(text:'1');
  final note=TextEditingController();
  bool sending=false;
  @override void dispose(){quantity.dispose();note.dispose();super.dispose();}
  Future<void> openLogin() async {
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>const AuthPage()));
    if(mounted)setState((){});
  }
  Future<void> sendRequest() async {
    if(!TarazKalaBackend.isSignedIn){await openLogin();if(!TarazKalaBackend.isSignedIn||!mounted)return;}
    final count=int.tryParse(quantity.text.trim());
    if(count==null||count<1){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعداد معتبر وارد کنید.')));return;}
    setState(()=>sending=true);
    try{
      await TarazKalaBackend.createPurchaseRequest(productId:widget.product.id,title:widget.product.title,quantity:count,note:note.text.trim());
      if(!mounted)return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('درخواست استعلام شما ثبت شد و برای بررسی مدیریت ارسال شد.')));
      Navigator.pop(context);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('ثبت درخواست ناموفق بود: $e')));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  @override Widget build(BuildContext context){
    final signedIn=TarazKalaBackend.isSignedIn;
    return Scaffold(appBar:AppBar(title:const Text('ثبت درخواست استعلام')),body:ListView(padding:const EdgeInsets.all(20),children:[
      Text(widget.product.title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:19,color:ink)),
      const SizedBox(height:12),
      const _Notice(text:'قیمت عمومی نمایش داده نمی‌شود. پس از بررسی درخواست، مدیریت با شما تماس می‌گیرد.'),
      const SizedBox(height:18),
      if(!signedIn)...[
        const Text('برای ثبت درخواست، ابتدا وارد حساب کاربری شوید.'),
        const SizedBox(height:12),
        FilledButton(onPressed:openLogin,child:const Text('ورود به حساب کاربری')),
      ]else...[
        const Text('شما وارد حساب کاربری هستید؛ درخواست استعلام را ثبت کنید.'),
        const SizedBox(height:12),
        TextField(controller:quantity,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تعداد',border:OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:note,maxLines:3,decoration:const InputDecoration(labelText:'توضیحات (اختیاری)',border:OutlineInputBorder())),
        const SizedBox(height:18),
        FilledButton.icon(onPressed:sending?null:sendRequest,icon:sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send),label:Text(sending?'در حال ثبت...':'ثبت درخواست استعلام')),
      ],
    ]));
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final fullName = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  final referralCode = TextEditingController();
  final otp = TextEditingController();
  final recoveryOtp = TextEditingController();
  final newPassword = TextEditingController();
  bool register = false;
  bool awaitingOtp = false;
  bool verifyingExistingPhone = false;
  bool recovering = false;
  bool recoveryOtpSent = false;
  bool loading = false;

  @override
  void dispose() {
    fullName.dispose();
    phone.dispose();
    password.dispose();
    referralCode.dispose();
    otp.dispose();
    recoveryOtp.dispose();
    newPassword.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (awaitingOtp && otp.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کد تأیید پیامکی را وارد کنید.')));
      return;
    }
    if (!awaitingOtp && (phone.text.trim().isEmpty || password.text.isEmpty ||
        (register && fullName.text.trim().isEmpty))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لطفاً همه فیلدهای ضروری را تکمیل کنید.')));
      return;
    }
    setState(() => loading = true);
    try {
      if (awaitingOtp) {
        await TarazKalaBackend.verifyPhoneOtp(
          phone: phone.text.trim(),
          token: otp.text.trim(),
          fullName: fullName.text.trim(),
          referralCode: referralCode.text.trim(),
        );
        await TarazKalaBackend.signOut();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(verifyingExistingPhone
              ? 'شماره موبایل حساب قبلی تأیید شد. اکنون با رمز عبور وارد شوید.'
              : 'شماره موبایل تأیید شد. حساب شما پس از تأیید مدیریت فعال می‌شود.'),
          duration: Duration(seconds: 4),
        ));
        if (verifyingExistingPhone) {
          setState(() { awaitingOtp = false; verifyingExistingPhone = false; otp.clear(); });
        } else {
          Navigator.pop(context);
        }
      } else if (register) {
        final response = await TarazKalaBackend.signUp(
          phone: phone.text.trim(),
          password: password.text,
          fullName: fullName.text.trim(),
          referralCode: referralCode.text.trim(),
        );
        if (!mounted) return;
        if (response.session == null) {
          setState(() => awaitingOtp = true);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کد تأیید به شماره شما ارسال شد؛ آن را وارد کنید.')));
        } else {
          await TarazKalaBackend.signOut();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ثبت‌نام انجام شد؛ حساب پس از تأیید مدیریت فعال می‌شود.')));
          Navigator.pop(context);
        }
      } else {
        await TarazKalaBackend.signIn(identifier: phone.text.trim(), password: password.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('با موفقیت وارد شدید.')));
        Navigator.pop(context);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $error')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> requestExistingPhoneVerification() async {
    if (phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ابتدا شماره موبایل حساب را وارد کنید.')));
      return;
    }
    setState(() => loading = true);
    try {
      await TarazKalaBackend.requestExistingPhoneVerification(phone.text.trim());
      if (!mounted) return;
      setState(() { awaitingOtp = true; verifyingExistingPhone = true; otp.clear(); });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کد تأیید برای شماره ثبت‌شده ارسال شد.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال کد تأیید ناموفق بود: $error')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> requestRecoveryCode() async {
    if (phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ابتدا شماره موبایل خود را وارد کنید.')));
      return;
    }
    setState(() => loading = true);
    try {
      await TarazKalaBackend.requestPasswordRecoveryOtp(phone.text.trim());
      if (!mounted) return;
      setState(() => recoveryOtpSent = true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اگر این شماره در ترازکالا ثبت شده باشد، کد بازیابی ارسال می‌شود.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال کد بازیابی ناموفق بود: $error')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> finishPasswordRecovery() async {
    if (recoveryOtp.text.trim().isEmpty || newPassword.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کد را وارد کنید و رمز جدید حداقل ۶ کاراکتر باشد.')));
      return;
    }
    setState(() => loading = true);
    try {
      await TarazKalaBackend.completePasswordRecovery(
        phone: phone.text.trim(),
        token: recoveryOtp.text.trim(),
        newPassword: newPassword.text,
      );
      if (!mounted) return;
      setState(() {
        recovering = false;
        recoveryOtpSent = false;
        register = false;
        password.clear();
        recoveryOtp.clear();
        newPassword.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رمز عبور با موفقیت تغییر کرد. اکنون با رمز جدید وارد شوید.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('بازیابی رمز انجام نشد: $error')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> resendOtp() async {
    setState(() => loading = true);
    try {
      await TarazKalaBackend.resendPhoneOtp(phone.text.trim());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کد تأیید دوباره ارسال شد.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال مجدد کد ناموفق بود: $error')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(awaitingOtp ? 'تأیید شماره موبایل' : register ? 'ثبت‌نام' : 'ورود به ترازکالا')),
    body: ListView(padding: const EdgeInsets.all(22), children: [
      const Center(child: BrandMark(size: 68)),
      const SizedBox(height: 18),
      Text(awaitingOtp ? 'کد پیامکی را وارد کنید' : register ? 'ساخت حساب کاربری' : 'خوش آمدید',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink)),
      const SizedBox(height: 22),
      if (awaitingOtp) ...[
        Text('کد تأیید ارسال‌شده به شماره ${phone.text} را وارد کنید.', textAlign: TextAlign.center),
        const SizedBox(height: 14),
        TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 6,
          decoration: const InputDecoration(labelText: 'کد تأیید پیامکی', hintText: 'کد دریافتی', border: OutlineInputBorder())),
        FilledButton(onPressed: loading ? null : submit, child: loading ? const CircularProgressIndicator() : const Text('تأیید شماره موبایل')),
        TextButton(onPressed: loading ? null : resendOtp, child: const Text('ارسال مجدد کد')),
      ] else if (recovering) ...[
        const Text('بازیابی رمز عبور با شماره موبایل', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(controller: phone, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'شماره موبایل', hintText: '09123456789', border: OutlineInputBorder())),
        if (recoveryOtpSent) ...[
          const SizedBox(height: 12),
          TextField(controller: recoveryOtp, keyboardType: TextInputType.number, maxLength: 6,
            decoration: const InputDecoration(labelText: 'کد بازیابی پیامکی', border: OutlineInputBorder())),
          TextField(controller: newPassword, obscureText: true,
            decoration: const InputDecoration(labelText: 'رمز عبور جدید (حداقل ۶ کاراکتر)', border: OutlineInputBorder())),
        ],
        const SizedBox(height: 14),
        FilledButton(onPressed: loading ? null : recoveryOtpSent ? finishPasswordRecovery : requestRecoveryCode,
          child: loading ? const CircularProgressIndicator() : Text(recoveryOtpSent ? 'ثبت رمز جدید' : 'ارسال کد بازیابی')),
        if (recoveryOtpSent) TextButton(
          onPressed: loading ? null : requestRecoveryCode,
          child: const Text('ارسال مجدد کد بازیابی'),
        ),
        TextButton(onPressed: loading ? null : () => setState(() { recovering = false; recoveryOtpSent = false; }),
          child: const Text('بازگشت به ورود')),
      ] else ...[
        if (register) ...[
          const Text('نام و نام خانوادگی', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 7),
          TextField(controller: fullName, decoration: const InputDecoration(hintText: 'نام شما', border: OutlineInputBorder())),
          const SizedBox(height: 14),
        ],
        const Text('شماره موبایل', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 7),
        TextField(controller: phone, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: '09123456789', border: OutlineInputBorder())),
        const SizedBox(height: 14),
        const Text('رمز عبور', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 7),
        TextField(controller: password, obscureText: true,
          decoration: const InputDecoration(hintText: 'رمز عبور', border: OutlineInputBorder())),
        if (register) ...[
          const SizedBox(height: 14),
          const Text('کد معرف (اختیاری)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 7),
          TextField(controller: referralCode, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'در صورت داشتن کد معرف وارد کنید', border: OutlineInputBorder())),
          const SizedBox(height: 5),
          const Text('اختیاری است؛ اگر شخصی شما را معرفی کرده، کد او را اینجا وارد کنید.', style: TextStyle(color: muted, fontSize: 11)),
        ],
        const SizedBox(height: 18),
        FilledButton(onPressed: loading ? null : submit,
          child: loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(register ? 'ثبت‌نام و دریافت کد تأیید' : 'ورود')),
        TextButton(onPressed: loading ? null : () => setState(() => register = !register),
          child: Text(register ? 'قبلاً حساب دارید؟ ورود' : 'حساب ندارید؟ ثبت‌نام کنید')),
        if (!register) TextButton(
          onPressed: loading ? null : () => setState(() { recovering = true; recoveryOtpSent = false; }),
          child: const Text('فراموشی رمز عبور؟'),
        ),
        if (!register) TextButton(
          onPressed: loading ? null : requestExistingPhoneVerification,
          child: const Text('تأیید شماره موبایل (برای خطای تأییدنشده)'),
        ),
        const SizedBox(height: 8),
        const Text('شماره را با ۰۹ وارد کنید؛ پیش‌شماره کشور به‌صورت خودکار مدیریت می‌شود.',
          textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12, height: 1.8)),
      ],
    ]),
  );
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool loading = true;
  bool admin = false;
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> sales = [];
  List<Map<String, dynamic>> points = [];
  String? error;

  @override
  void initState() {
    super.initState();
    loadAccount();
  }

  Future<void> loadAccount() async {
    setState(() { loading = true; error = null; });
    try {
      if (!TarazKalaBackend.isSignedIn) {
        setState(() { loading = false; profile = null; });
        return;
      }
      final results = await Future.wait([
        TarazKalaBackend.myProfile(),
        TarazKalaBackend.isCurrentUserAdmin(),
        TarazKalaBackend.mySales(),
        TarazKalaBackend.myPointsLedger(),
      ]);
      if (!mounted) return;
      setState(() {
        profile = results[0] as Map<String, dynamic>?;
        admin = results[1] as bool;
        sales = results[2] as List<Map<String, dynamic>>;
        points = results[3] as List<Map<String, dynamic>>;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> openAuth() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthPage()));
    if (mounted) loadAccount();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('خطا در دریافت حساب: $error')));
    if (!TarazKalaBackend.isSignedIn) {
      return ListView(padding: const EdgeInsets.all(18), children: [
        const _Notice(text: 'برای مشاهده سوابق خرید و امتیازات، وارد حساب کاربری خود شوید.'),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: openAuth, icon: const Icon(Icons.login), label: const Text('ورود / ثبت‌نام')),
      ]);
    }
    final name = (profile?['full_name'] ?? 'مشتری ترازکالا').toString();
    final totalPoints = points.fold<int>(0, (sum, row) => sum + ((row['points'] as num?)?.toInt() ?? 0));
    return RefreshIndicator(
      onRefresh: loadAccount,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)), child: Row(children: [
          const CircleAvatar(backgroundColor: Colors.white24, child: Icon(Icons.person, color: Colors.white)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            Text(TarazKalaBackend.currentUser?.phone ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ])),
        ])),
        const SizedBox(height: 14),
        if (admin) ...[
          FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EnhancedAdminPanelPage())), icon: const Icon(Icons.admin_panel_settings), label: const Text('ورود به پنل مدیریت')),
          const SizedBox(height: 14),
        ],
        Card(elevation: 0, child: ListTile(leading: const Icon(Icons.stars, color: gold), title: const Text('امتیازهای من'), trailing: Text('$totalPoints', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)))),
        const SizedBox(height: 8),
        FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerFeaturesPage())), icon: const Icon(Icons.dashboard_customize_outlined), label: const Text('امکانات مشتری: معرفی، امتیاز، درخواست و صورت‌حساب')),
        const SizedBox(height: 14),
        const Text('سوابق خرید', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ink)),
        if (sales.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('هنوز خریدی برای حساب شما ثبت نشده است.', style: TextStyle(color: muted))),
        ...sales.map((s) => Card(elevation: 0, child: ListTile(
          leading: const Icon(Icons.receipt_long, color: navy),
          title: Text((s['product_title'] ?? 'خرید').toString()),
          subtitle: Text('تعداد: ${s['quantity']}'),
          trailing: Text('${s['unit_price']} تومان', style: const TextStyle(fontSize: 11)),
        ))),
        const SizedBox(height: 12),
        const Text('گردش امتیازات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ink)),
        if (points.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('هنوز امتیازی ثبت نشده است.', style: TextStyle(color: muted))),
        ...points.map((p) => ListTile(dense: true, leading: const Icon(Icons.stars, color: gold), title: Text((p['description'] ?? 'ثبت امتیاز').toString()), trailing: Text('${p['points']}'))),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () async { await TarazKalaBackend.signOut(); if (mounted) loadAccount(); }, icon: const Icon(Icons.logout), label: const Text('خروج از حساب')),
      ]),
    );
  }
}

class AdminPanelPage extends StatefulWidget {
  const AdminPanelPage({super.key});
  @override
  State<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<AdminPanelPage> {
  bool loading = true;
  List<Map<String, dynamic>> customers = [];
  String? error;

  @override
  void initState() { super.initState(); loadCustomers(); }

  Future<void> loadCustomers() async {
    setState(() { loading = true; error = null; });
    try {
      final rows = await TarazKalaBackend.customers();
      if (!mounted) return;
      setState(() { customers = rows; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> addProductDialog() async {
    final title = TextEditingController();
    final subtitle = TextEditingController();
    final description = TextEditingController();
    final image = TextEditingController();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('افزودن محصول'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'نام محصول')),
        TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'توضیح کوتاه')),
        TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'مشخصات و توضیحات')),
        TextField(controller: image, decoration: const InputDecoration(labelText: 'آدرس تصویر (اختیاری)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
        FilledButton(onPressed: () async {
          if (title.text.trim().isEmpty) return;
          try {
            await TarazKalaBackend.addProduct(title: title.text.trim(), subtitle: subtitle.text.trim(), description: description.text.trim(), imageUrl: image.text.trim());
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('محصول ثبت شد.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $e')));
          }
        }, child: const Text('ثبت محصول')),
      ],
    ));
    title.dispose(); subtitle.dispose(); description.dispose(); image.dispose();
  }

  Future<void> saleDialog(Map<String, dynamic> customer) async {
    final product = TextEditingController();
    final quantity = TextEditingController(text: '1');
    final price = TextEditingController();
    final note = TextEditingController();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: Text('ثبت خرید برای ${customer['full_name'] ?? customer['phone'] ?? 'مشتری'}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: product, decoration: const InputDecoration(labelText: 'نام محصول')),
        TextField(controller: quantity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'تعداد')),
        TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'قیمت واحد (تومان)')),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'توضیحات (اختیاری)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
        FilledButton(onPressed: () async {
          final q = int.tryParse(quantity.text.trim());
          final p = int.tryParse(price.text.trim());
          if (product.text.trim().isEmpty || q == null || q < 1 || p == null || p < 0) return;
          try {
            await TarazKalaBackend.recordSale(customerId: customer['user_id'].toString(), productTitle: product.text.trim(), quantity: q, unitPrice: p, note: note.text.trim());
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خرید با موفقیت ثبت شد.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا در ثبت خرید: $e')));
          }
        }, child: const Text('ثبت خرید')),
      ],
    ));
    product.dispose(); quantity.dispose(); price.dispose(); note.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('پنل مدیریت ترازکالا'), actions: [IconButton(onPressed: loadCustomers, icon: const Icon(Icons.refresh))]),
    body: loading ? const Center(child: CircularProgressIndicator()) : error != null
      ? Center(child: Text('خطا: $error'))
      : ListView(padding: const EdgeInsets.all(16), children: [
          FilledButton.icon(onPressed: addProductDialog, icon: const Icon(Icons.add_box_outlined), label: const Text('افزودن محصول')),
          const SizedBox(height: 18),
          Text('مشتریان ثبت‌نام‌شده: ${customers.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 8),
          if (customers.isEmpty) const Text('هنوز مشتری ثبت‌نام نکرده است.'),
          ...customers.map((c) => Card(elevation: 0, child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text((c['full_name'] ?? 'بدون نام').toString()),
            subtitle: Text((c['phone'] ?? '').toString()),
            trailing: IconButton(tooltip: 'ثبت خرید تلفنی', onPressed: () => saleDialog(c), icon: const Icon(Icons.add_shopping_cart, color: navy)),
          ))),
        ]),
  );
}

class EmptySection extends StatelessWidget {
  final String title, message;
  final IconData icon;
  const EmptySection({super.key, required this.title, required this.icon, required this.message});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 58, color: gold), const SizedBox(height: 14),
    Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: ink)),
    const SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: muted, height: 1.8)),
  ])));
}

class SectionHeading extends StatelessWidget {
  final String text;
  const SectionHeading(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink));
}
class _InfoCard extends StatelessWidget {
  final IconData icon; final String title, text;
  const _InfoCard({required this.icon, required this.title, required this.text});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: gold), const SizedBox(height: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: ink)), Text(text, style: const TextStyle(fontSize: 11, color: muted))]));
}
class _Notice extends StatelessWidget {
  final String text;
  const _Notice({required this.text});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFFF8E8), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEBD9A8))), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.info_outline, color: gold), const SizedBox(width: 9), Expanded(child: Text(text, style: const TextStyle(height: 1.8, fontSize: 12, color: ink)))]));
}
