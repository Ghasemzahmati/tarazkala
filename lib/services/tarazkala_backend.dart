import 'dart:io';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Typed access to the TarazKala backend.
/// All private rows are protected by PostgreSQL RLS policies.
class TarazKalaBackend {
  TarazKalaBackend._();

  static SupabaseClient get client => Supabase.instance.client;
  static User? get currentUser => client.auth.currentUser;
  static bool get isSignedIn => currentUser != null;

  static String normalizeIranPhone(String input) {
    var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0098')) digits = digits.substring(2);
    if (digits.startsWith('98')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = digits.substring(1);
    if (!RegExp(r'^9\\d{9}

  static Future<void> signOut() => client.auth.signOut();

  static Future<Map<String, dynamic>?> myProfile() async {
    final user = currentUser;
    if (user == null) return null;
    await _ensureMyProfile();
    final row = await client
        .from('profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    return row;
  }

  static Future<void> setCustomerApproval({required String userId, required String status}) async {
    if (!const ['approved', 'rejected', 'pending'].contains(status)) {
      throw ArgumentError('وضعیت تأیید معتبر نیست.');
    }
    await client.from('profiles').update({'approval_status': status}).eq('user_id', userId);
  }

  static Future<bool> isCurrentUserAdmin() async {
    final user = currentUser;
    if (user == null) return false;
    final row = await client
        .from('admin_users')
        .select('user_id')
        .eq('user_id', user.id)
        .maybeSingle();
    return row != null;
  }

  static Future<List<Map<String, dynamic>>> products() async {
    final rows = await client
        .from('products')
        .select('id,title,subtitle,description,image_urls')
        .eq('is_active', true)
        .order('sort_order')
        .order('id');
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> mySales() async {
    final rows = await client
        .from('sales')
        .select('id,product_title,quantity,unit_price,note,sold_at')
        .order('sold_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> myPointsLedger() async {
    final rows = await client
        .from('points_ledger')
        .select('id,points,description,created_at')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> customers() async {
    final rows = await client
        .from('profiles')
        .select('user_id,full_name,phone,created_at,approval_status,referral_code,referred_by')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> addProduct({
    required String title,
    String subtitle = '',
    String description = '',
    String imageUrl = '',
    int pointsPerUnit = 0,
  }) async {
    await client.from('products').insert({
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'image_urls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl.trim()],
      'points_per_unit': pointsPerUnit,
      'is_active': true,
    });
  }


  static Future<String> uploadProductImage(File file) async {
    if (!await file.exists()) {
      throw const FileSystemException('فایل تصویر انتخاب‌شده در دسترس نیست.');
    }
    final extension = file.path.contains('.')
        ? file.path.split('.').last.toLowerCase()
        : 'jpg';
    final safeExtension = const ['jpg', 'jpeg', 'png', 'webp'].contains(extension)
        ? extension
        : 'jpg';
    final contentType = switch (safeExtension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const FileSystemException('فایل تصویر خالی است یا خوانده نمی‌شود.');
    }
    final path = 'products/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    await client.storage.from('product-images').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(
        contentType: contentType,
        cacheControl: '3600',
        upsert: false,
      ),
    );
    return client.storage.from('product-images').getPublicUrl(path);
  }

  /// Loads images from the Storage API instead of relying only on the public
  /// HTTP URL. This also supports images uploaded by earlier app versions.
  static Future<Uint8List> downloadProductImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl.trim());
    if (uri == null) {
      throw const FormatException('آدرس تصویر معتبر نیست.');
    }
    final segments = uri.pathSegments;
    final bucketIndex = segments.indexOf('product-images');
    if (bucketIndex < 0 || bucketIndex == segments.length - 1) {
      throw const FormatException('مسیر فایل در فضای ذخیره‌سازی پیدا نشد.');
    }
    final objectPath = segments.skip(bucketIndex + 1).join('/');
    final bytes = await client.storage.from('product-images').download(objectPath);
    if (bytes.isEmpty) {
      throw const FileSystemException('فایل تصویر در فضای ابری خالی است.');
    }
    return bytes;
  }

  static Future<List<Map<String, dynamic>>> adminProducts() async {
    final rows = await client.from('products').select().order('sort_order').order('id');
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> updateProduct({
    required int id,
    required String title,
    required String subtitle,
    required String description,
    required String imageUrl,
    required bool isActive,
    int pointsPerUnit = 0,
  }) async {
    await client.from('products').update({
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'image_urls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl.trim()],
      'points_per_unit': pointsPerUnit,
      'is_active': isActive,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  static Future<void> deleteProduct(int id) async {
    await client.from('products').delete().eq('id', id);
  }

  static Future<List<Map<String, dynamic>>> allSales() async {
    final rows = await client.from('sales')
      .select('id,customer_id,product_title,quantity,unit_price,note,sold_at,created_at')
      .order('sold_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> customerPoints(String customerId) async {
    final rows = await client.from('points_ledger').select('id,points,description,created_at')
      .eq('customer_id', customerId).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> addPoints({
    required String customerId,
    required int points,
    required String description,
  }) async {
    final user = currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب مدیر شوید.');
    await client.from('points_ledger').insert({
      'customer_id': customerId,
      'points': points,
      'description': description,
      'created_by': user.id,
    });
  }

  /// Admin-only operation. RLS rejects this unless the signed-in user is
  /// registered in public.admin_users.
  static Future<void> recordSale({
    required String customerId,
    required String productTitle,
    int? productId,
    required int quantity,
    required int unitPrice,
    String note = '',
  }) async {
    final user = currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب مدیر شوید.');
    await client.from('sales').insert({
      'customer_id': customerId,
      'product_id': productId,
      'product_title': productTitle,
      'quantity': quantity,
      'unit_price': unitPrice,
      'note': note,
      'created_by': user.id,
    });
  }

  static Future<List<Map<String, dynamic>>> myPurchaseRequests() async {
    final rows = await client.from('purchase_requests').select().order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> createPurchaseRequest({required int? productId, required String title, required int quantity, String note = ''}) async {
    final user = currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب شوید.');
    await client.from('purchase_requests').insert({'customer_id':user.id,'product_id':productId,'product_title':title,'quantity':quantity,'note':note});
  }

  static Future<List<Map<String, dynamic>>> reviewsForProduct(int productId) async {
    final rows = await client.from('product_reviews').select('id,rating,body,created_at,customer_id').eq('product_id',productId).eq('status','approved').order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> submitReview({required int productId, required int rating, required String body}) async {
    final user=currentUser;
    if(user==null) throw const AuthException('ابتدا وارد حساب شوید.');
    await client.from('product_reviews').insert({'product_id':productId,'customer_id':user.id,'rating':rating,'body':body,'status':'pending'});
  }

  static Future<List<Map<String,dynamic>>> rewardProducts() async {
    final rows=await client.from('reward_products').select().eq('is_active',true).order('required_points');
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<List<Map<String,dynamic>>> adminRewardProducts() async {
    final rows=await client.from('reward_products').select().order('required_points');
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> saveRewardProduct({
    int? id,
    required String title,
    required String description,
    required int requiredPoints,
    required bool isActive,
  }) async {
    final data = {
      'title': title,
      'description': description,
      'required_points': requiredPoints,
      'required_credit': 0,
      'is_active': isActive,
    };
    if (id == null) {
      await client.from('reward_products').insert(data);
    } else {
      await client.from('reward_products').update(data).eq('id', id);
    }
  }

  static Future<void> deleteRewardProduct(int id) async {
    await client.from('reward_products').delete().eq('id', id);
  }

  static Future<List<Map<String,dynamic>>> myCreditLedger() async {
    final rows=await client.from('credit_ledger').select('id,amount,description,created_at').order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<String?> myReferralCode() async {
    final row=await myProfile();
    return row?['referral_code']?.toString();
  }

  static Future<List<Map<String,dynamic>>> adminPurchaseRequests() async {
    final rows=await client.from('purchase_requests').select().order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> updatePurchaseRequest({required int id,required String status,String adminNote=''}) async {
    await client.from('purchase_requests').update({'status':status,'admin_note':adminNote,'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id);
  }

  static Future<List<Map<String,dynamic>>> adminReviews() async {
    final rows=await client.from('product_reviews').select().order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> reviewModerate({required int id,required String status}) async {
    await client.from('product_reviews').update({'status':status,'reviewed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id);
  }

}
).hasMatch(digits)) {
      throw const FormatException('شماره موبایل معتبر ایران وارد کنید؛ مانند 09123456789.');
    }
    return '+98$digits';
  }

  static Future<String?> _referralOwner(String? code) async {
    final value = (code ?? '').trim();
    if (value.isEmpty) return null;
    final result = await client.rpc('tarazkala_referral_owner', params: {'p_code': value});
    if (result == null) throw const FormatException('کد معرف معتبر نیست.');
    return result.toString();
  }

  static Future<void> _ensureMyProfile({String? fullName, String? referralCode}) async {
    final user = currentUser;
    if (user == null) return;
    final existing = await client.from('profiles').select('user_id')
        .eq('user_id', user.id).maybeSingle();
    final name = (fullName ?? user.userMetadata?['full_name'] ?? '').toString();
    if (existing == null) {
      await client.from('profiles').insert({
        'user_id': user.id,
        'full_name': name,
        'phone': user.phone,
      });
      if ((referralCode ?? '').trim().isNotEmpty) {
        await client.rpc('tarazkala_attach_referral', params: {'p_code': referralCode!.trim()});
      }
    } else {
      await client.from('profiles').update({
        'full_name': name,
        'phone': user.phone,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('user_id', user.id);
    }
  }

  static Future<AuthResponse> signUp({
    required String phone,
    required String password,
    required String fullName,
    String referralCode = '',
  }) async {
    final normalized = normalizeIranPhone(phone);
    await _referralOwner(referralCode);
    final response = await client.auth.signUp(
      phone: normalized,
      password: password,
      data: {'full_name': fullName.trim(), if (referralCode.trim().isNotEmpty) 'referral_code': referralCode.trim()},
    );
    if (response.session != null) {
      await _ensureMyProfile(fullName: fullName.trim(), referralCode: referralCode);
    }
    return response;
  }

  static Future<AuthResponse> verifyPhoneOtp({
    required String phone,
    required String token,
    required String fullName,
    String referralCode = '',
  }) async {
    final normalized = normalizeIranPhone(phone);
    final response = await client.auth.verifyOTP(
      phone: normalized,
      token: token.trim(),
      type: OtpType.sms,
    );
    await _ensureMyProfile(fullName: fullName, referralCode: referralCode);
    return response;
  }

  static Future<void> resendPhoneOtp(String phone) async {
    await client.auth.resend(type: OtpType.sms, phone: normalizeIranPhone(phone));
  }

  static Future<AuthResponse> signIn({
    required String identifier,
    required String password,
  }) async {
    final value = identifier.trim();
    if (value.contains('@')) {
      final response = await client.auth.signInWithPassword(email: value, password: password);
      await _ensureMyProfile();
      await _requireApprovedCustomer();
      return response;
    }
    final normalized = normalizeIranPhone(value);
    final legacy = <String>{normalized, normalized.substring(1), '0${normalized.substring(3)}'};
    AuthResponse? response;
    Object? lastError;
    for (final candidate in legacy) {
      try {
        response = await client.auth.signInWithPassword(phone: candidate, password: password);
        break;
      } catch (e) {
        lastError = e;
      }
    }
    if (response == null) throw lastError ?? const AuthException('ورود ناموفق بود.');
    await _ensureMyProfile();
    await _requireApprovedCustomer();
    return response;
  }

  static Future<void> _requireApprovedCustomer() async {
    final user = currentUser;
    if (user == null) return;
    if (await isCurrentUserAdmin()) return;
    final profile = await myProfile();
    final status = (profile?['approval_status'] ?? 'pending').toString();
    if (status != 'approved') {
      await client.auth.signOut();
      throw AuthException(status == 'rejected'
          ? 'درخواست عضویت شما توسط مدیریت تأیید نشد. برای پیگیری با پشتیبانی تماس بگیرید.'
          : 'ثبت‌نام شما انجام شده اما هنوز توسط مدیریت تأیید نشده است.');
    }
  }

  static Future<void> signOut() => client.auth.signOut();

  static Future<void> signOut() => client.auth.signOut();

  static Future<Map<String, dynamic>?> myProfile() async {
    final user = currentUser;
    if (user == null) return null;
    await _ensureMyProfile();
    final row = await client
        .from('profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    return row;
  }

  static Future<bool> isCurrentUserAdmin() async {
    final user = currentUser;
    if (user == null) return false;
    final row = await client
        .from('admin_users')
        .select('user_id')
        .eq('user_id', user.id)
        .maybeSingle();
    return row != null;
  }

  static Future<List<Map<String, dynamic>>> products() async {
    final rows = await client
        .from('products')
        .select('id,title,subtitle,description,image_urls')
        .eq('is_active', true)
        .order('sort_order')
        .order('id');
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> mySales() async {
    final rows = await client
        .from('sales')
        .select('id,product_title,quantity,unit_price,note,sold_at')
        .order('sold_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> myPointsLedger() async {
    final rows = await client
        .from('points_ledger')
        .select('id,points,description,created_at')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> customers() async {
    final rows = await client
        .from('profiles')
        .select('user_id,full_name,phone,created_at')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> addProduct({
    required String title,
    String subtitle = '',
    String description = '',
    String imageUrl = '',
    int pointsPerUnit = 0,
  }) async {
    await client.from('products').insert({
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'image_urls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl.trim()],
      'points_per_unit': pointsPerUnit,
      'is_active': true,
    });
  }


  static Future<String> uploadProductImage(File file) async {
    if (!await file.exists()) {
      throw const FileSystemException('فایل تصویر انتخاب‌شده در دسترس نیست.');
    }
    final extension = file.path.contains('.')
        ? file.path.split('.').last.toLowerCase()
        : 'jpg';
    final safeExtension = const ['jpg', 'jpeg', 'png', 'webp'].contains(extension)
        ? extension
        : 'jpg';
    final contentType = switch (safeExtension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const FileSystemException('فایل تصویر خالی است یا خوانده نمی‌شود.');
    }
    final path = 'products/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    await client.storage.from('product-images').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(
        contentType: contentType,
        cacheControl: '3600',
        upsert: false,
      ),
    );
    return client.storage.from('product-images').getPublicUrl(path);
  }

  /// Loads images from the Storage API instead of relying only on the public
  /// HTTP URL. This also supports images uploaded by earlier app versions.
  static Future<Uint8List> downloadProductImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl.trim());
    if (uri == null) {
      throw const FormatException('آدرس تصویر معتبر نیست.');
    }
    final segments = uri.pathSegments;
    final bucketIndex = segments.indexOf('product-images');
    if (bucketIndex < 0 || bucketIndex == segments.length - 1) {
      throw const FormatException('مسیر فایل در فضای ذخیره‌سازی پیدا نشد.');
    }
    final objectPath = segments.skip(bucketIndex + 1).join('/');
    final bytes = await client.storage.from('product-images').download(objectPath);
    if (bytes.isEmpty) {
      throw const FileSystemException('فایل تصویر در فضای ابری خالی است.');
    }
    return bytes;
  }

  static Future<List<Map<String, dynamic>>> adminProducts() async {
    final rows = await client.from('products').select().order('sort_order').order('id');
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> updateProduct({
    required int id,
    required String title,
    required String subtitle,
    required String description,
    required String imageUrl,
    required bool isActive,
    int pointsPerUnit = 0,
  }) async {
    await client.from('products').update({
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'image_urls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl.trim()],
      'points_per_unit': pointsPerUnit,
      'is_active': isActive,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  static Future<void> deleteProduct(int id) async {
    await client.from('products').delete().eq('id', id);
  }

  static Future<List<Map<String, dynamic>>> allSales() async {
    final rows = await client.from('sales')
      .select('id,customer_id,product_title,quantity,unit_price,note,sold_at,created_at')
      .order('sold_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> customerPoints(String customerId) async {
    final rows = await client.from('points_ledger').select('id,points,description,created_at')
      .eq('customer_id', customerId).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> addPoints({
    required String customerId,
    required int points,
    required String description,
  }) async {
    final user = currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب مدیر شوید.');
    await client.from('points_ledger').insert({
      'customer_id': customerId,
      'points': points,
      'description': description,
      'created_by': user.id,
    });
  }

  /// Admin-only operation. RLS rejects this unless the signed-in user is
  /// registered in public.admin_users.
  static Future<void> recordSale({
    required String customerId,
    required String productTitle,
    int? productId,
    required int quantity,
    required int unitPrice,
    String note = '',
  }) async {
    final user = currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب مدیر شوید.');
    await client.from('sales').insert({
      'customer_id': customerId,
      'product_id': productId,
      'product_title': productTitle,
      'quantity': quantity,
      'unit_price': unitPrice,
      'note': note,
      'created_by': user.id,
    });
  }

  static Future<List<Map<String, dynamic>>> myPurchaseRequests() async {
    final rows = await client.from('purchase_requests').select().order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<void> createPurchaseRequest({required int? productId, required String title, required int quantity, String note = ''}) async {
    final user = currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب شوید.');
    await client.from('purchase_requests').insert({'customer_id':user.id,'product_id':productId,'product_title':title,'quantity':quantity,'note':note});
  }

  static Future<List<Map<String, dynamic>>> reviewsForProduct(int productId) async {
    final rows = await client.from('product_reviews').select('id,rating,body,created_at,customer_id').eq('product_id',productId).eq('status','approved').order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> submitReview({required int productId, required int rating, required String body}) async {
    final user=currentUser;
    if(user==null) throw const AuthException('ابتدا وارد حساب شوید.');
    await client.from('product_reviews').insert({'product_id':productId,'customer_id':user.id,'rating':rating,'body':body,'status':'pending'});
  }

  static Future<List<Map<String,dynamic>>> rewardProducts() async {
    final rows=await client.from('reward_products').select().eq('is_active',true).order('required_points');
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<List<Map<String,dynamic>>> adminRewardProducts() async {
    final rows=await client.from('reward_products').select().order('required_points');
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> saveRewardProduct({
    int? id,
    required String title,
    required String description,
    required int requiredPoints,
    required bool isActive,
  }) async {
    final data = {
      'title': title,
      'description': description,
      'required_points': requiredPoints,
      'required_credit': 0,
      'is_active': isActive,
    };
    if (id == null) {
      await client.from('reward_products').insert(data);
    } else {
      await client.from('reward_products').update(data).eq('id', id);
    }
  }

  static Future<void> deleteRewardProduct(int id) async {
    await client.from('reward_products').delete().eq('id', id);
  }

  static Future<List<Map<String,dynamic>>> myCreditLedger() async {
    final rows=await client.from('credit_ledger').select('id,amount,description,created_at').order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<String?> myReferralCode() async {
    final row=await myProfile();
    return row?['referral_code']?.toString();
  }

  static Future<List<Map<String,dynamic>>> adminPurchaseRequests() async {
    final rows=await client.from('purchase_requests').select().order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> updatePurchaseRequest({required int id,required String status,String adminNote=''}) async {
    await client.from('purchase_requests').update({'status':status,'admin_note':adminNote,'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id);
  }

  static Future<List<Map<String,dynamic>>> adminReviews() async {
    final rows=await client.from('product_reviews').select().order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }

  static Future<void> reviewModerate({required int id,required String status}) async {
    await client.from('product_reviews').update({'status':status,'reviewed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id);
  }

}
