import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Typed access to the TarazKala backend.
/// All private rows are protected by PostgreSQL RLS policies.
class TarazKalaBackend {
  TarazKalaBackend._();

  static SupabaseClient get client => Supabase.instance.client;
  static User? get currentUser => client.auth.currentUser;
  static bool get isSignedIn => currentUser != null;

  static Future<void> _ensureMyProfile({String? fullName}) async {
    final user = currentUser;
    if (user == null) return;
    await client.from('profiles').upsert({
      'user_id': user.id,
      'full_name': (fullName ?? user.userMetadata?['full_name'] ?? '').toString(),
      'phone': user.phone,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  static Future<AuthResponse> signUp({
    required String phone,
    required String password,
    required String fullName,
  }) async {
    final response = await client.auth.signUp(
      phone: phone.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );
    if (response.session != null) {
      await _ensureMyProfile(fullName: fullName.trim());
    }
    return response;
  }

  static Future<AuthResponse> signIn({
    required String identifier,
    required String password,
  }) async {
    final value = identifier.trim();
    final response = await client.auth.signInWithPassword(
      email: value.contains('@') ? value : null,
      phone: value.contains('@') ? null : value,
      password: password,
    );
    await _ensureMyProfile();
    return response;
  }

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
  }) async {
    await client.from('products').insert({
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'image_urls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl.trim()],
      'is_active': true,
    });
  }


  static Future<String> uploadProductImage(File file) async {
    final extension = file.path.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final path = 'products/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await client.storage.from('product-images').upload(
      path,
      file,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return client.storage.from('product-images').getPublicUrl(path);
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
  }) async {
    await client.from('products').update({
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'image_urls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl.trim()],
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
}
