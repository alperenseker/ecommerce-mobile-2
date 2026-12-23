import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import '../../repositories/authentication/authentication_repository.dart';
import '../../../features/shop/models/bulk_sale_model.dart';
import '../../../features/shop/models/cart_item_model.dart';
import '../../../utils/http/dio_client.dart';

/// FAZ 49 — sunucu sepete yazmayı reddetti ya da istek ulaşmadı.
///
/// Yalnız toplu satış kullanır: neden eklenemediğini müşterinin dilinde yazmak
/// için sunucunun koduna ihtiyacı var. Öteki sepet yolları boş liste alır.
class CartRequestException implements Exception {
  const CartRequestException({this.message = '', this.statusCode, this.errorCode, this.errorDetails});

  factory CartRequestException.fromResponse(Response<dynamic>? response) {
    final body = response?.data;
    dynamic read(String pascal, String camel) => body is Map ? body[pascal] ?? body[camel] : null;
    return CartRequestException(
      message: (read('Message', 'message') ?? '').toString(),
      statusCode: response?.statusCode,
      errorCode: read('ErrorCode', 'errorCode')?.toString(),
      errorDetails: read('ErrorDetails', 'errorDetails'),
    );
  }

  /// Sunucunun cümlesi; ağ hatasında boş.
  final String message;

  /// HTTP durum kodu; ağ hatasında null.
  final int? statusCode;
  final String? errorCode;
  final dynamic errorDetails;

  /// `cart/add` reddinin sebebi, `cart/add-bulk`un kodlarıyla. Sunucu ikisini
  /// kodsuz gönderiyor: görünmeyen ürün 404'tür, fiyatsızlık cümleden anlaşılır.
  String? get reason {
    if (statusCode == 404) return 'product_unavailable';
    return errorCode ?? (message.toLowerCase().contains('fiyat') ? 'no_price' : null);
  }

  @override
  String toString() => 'CartRequestException($statusCode, $errorCode): $message';
}

/// Sepet uçları (`Cart/...`).
///
/// 🔴 Sepet kullanıcıya özeldir; [TCacheInterceptor] izin listesinde yoktur ve
/// asla önbelleklenmez — bayat bir sepet yanlış tutar demektir.
class ApiCartRepository extends GetxController {
  static ApiCartRepository get instance => Get.find();

  /// Uygulama genelinde paylaşılan Dio (bkz. [THttpClient]).
  final Dio _dio = THttpClient.dio;

  Options get _authOptions {
    final token = AuthenticationRepository.instance.customAuthToken.value;
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  bool _isSuccess(Map<String, dynamic> data) =>
      data['success'] == true || data['Success'] == true;

  dynamic _getData(Map<String, dynamic> data) => data['data'] ?? data['Data'];

  /// Backend sepetini çekip CartItemModel listesi olarak döner.
  ///
  /// Dönen `null` ile boş liste FARKLI anlamlara gelir ve karıştırılmamalıdır:
  ///   * `null`  → istek başarısız (ağ/sunucu hatası). Sunucudaki sepetin ne
  ///               olduğu BİLİNMİYOR, local sepet korunmalı.
  ///   * `[]`    → sunucudaki sepet gerçekten boş (ör. sipariş webden
  ///               tamamlandı ve backend sepeti tüketti). Local sepet
  ///               temizlenmeli.
  Future<List<CartItemModel>?> fetchUserCart(String userId) async {
    try {
      final response = await _dio.get(
        'cart/user/$userId',
        options: _authOptions,
      );
      final data = response.data as Map<String, dynamic>;
      if (_isSuccess(data)) {
        return _parseCartItems(_getData(data));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Sepete ürün ekler. Güncel CartItemModel listesini döner.
  Future<List<CartItemModel>> addToCart({
    required String userId,
    required String productId,
    required int quantity,
  }) async {
    try {
      final response = await _dio.post(
        'cart/add',
        data: {
          'userId': userId,
          'productId': productId,
          'quantity': quantity,
        },
        options: _authOptions,
      );
      final data = response.data as Map<String, dynamic>;
      if (_isSuccess(data)) {
        return _parseCartItems(_getData(data));
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// FAZ 49 — toplu satış grubundan tek ürün. [addToCart]'tan farkı: reddi
  /// yutmaz, [CartRequestException] fırlatır.
  Future<void> addFromBulkSale({required String userId, required String productId, required int quantity}) =>
      _postOrThrow('cart/add', {'userId': userId, 'productId': productId, 'quantity': quantity});

  /// FAZ 49 — grubun seçilen ürünleri tek istekte ([quantities]: ürün kimliği →
  /// adet). Eklenemeyenler sebebiyle sonuçta döner; hiçbiri eklenemediyse de
  /// (400 `bulk_nothing_added`) sonuç döner. Grup yayından kalktıysa fırlatılan
  /// [CartRequestException]'ın durum kodu 404'tür.
  Future<BulkSaleAddResult> addBulk({
    required String userId,
    required String groupId,
    required Map<String, int> quantities,
  }) async {
    try {
      final data = await _postOrThrow('cart/add-bulk', {
        'userId': userId,
        'groupId': groupId,
        'items': [
          for (final entry in quantities.entries) {'productId': entry.key, 'quantity': entry.value},
        ],
      });
      return BulkSaleAddResult.fromJson(data as Map<String, dynamic>);
    } on CartRequestException catch (e) {
      if (e.errorCode != 'bulk_nothing_added') rethrow;
      return BulkSaleAddResult(addedCount: 0, skipped: BulkSaleSkippedLine.listFrom(e.errorDetails));
    }
  }

  /// Sepete yazar ve yanıtın `Data`sını döner; ret ve ağ hatası
  /// [CartRequestException] olur.
  Future<dynamic> _postOrThrow(String path, Map<String, dynamic> body) async {
    final Response<dynamic> response;
    try {
      response = await _dio.post(path, data: body, options: _authOptions);
    } on DioException catch (e) {
      throw CartRequestException.fromResponse(e.response);
    }
    final data = response.data;
    if (data is Map<String, dynamic> && _isSuccess(data)) return _getData(data);
    throw CartRequestException.fromResponse(response);
  }

  /// Sepet öğesinin miktarını günceller. Güncel CartItemModel listesini döner.
  Future<List<CartItemModel>> updateQuantity({
    required String cartItemId,
    required int quantity,
  }) async {
    try {
      final response = await _dio.put(
        'cart/update-quantity',
        data: {
          'cartItemId': cartItemId,
          'quantity': quantity,
        },
        options: _authOptions,
      );
      final data = response.data as Map<String, dynamic>;
      if (_isSuccess(data)) {
        return _parseCartItems(_getData(data));
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Sepetten ürün siler. Güncel CartItemModel listesini döner.
  Future<List<CartItemModel>> removeItem(String cartItemId) async {
    try {
      final response = await _dio.delete(
        'cart/remove/$cartItemId',
        options: _authOptions,
      );
      final data = response.data as Map<String, dynamic>;
      if (_isSuccess(data)) {
        return _parseCartItems(_getData(data));
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Sepeti tamamen temizler.
  Future<bool> clearCart(String userId) async {
    try {
      final response = await _dio.delete(
        'cart/clear/$userId',
        options: _authOptions,
      );
      final data = response.data as Map<String, dynamic>;
      return _isSuccess(data);
    } catch (_) {
      return false;
    }
  }

  /// Backend'den gelen cart data'sını CartItemModel listesine dönüştürür.
  List<CartItemModel> _parseCartItems(dynamic cartData) {
    if (cartData == null) return [];
    final rawItems = (cartData['items'] ?? cartData['Items']) as List<dynamic>? ?? [];
    return rawItems.map((item) {
      final pid = (item['productId'] ?? item['ProductId'])?.toString() ?? '';
      final cid = (item['cartItemId'] ?? item['CartItemId'])?.toString();
      final name = (item['productName'] ?? item['ProductName'])?.toString() ?? '';
      final image = (item['productImage'] ?? item['ProductImage'])?.toString();
      final unitPrice = _toDouble(item['unitPrice'] ?? item['UnitPrice']);
      final qty = (item['quantity'] ?? item['Quantity'] ?? 1) as int;

      return CartItemModel(
        productId: pid,
        cartItemId: cid,
        title: name,
        price: unitPrice,
        salePrice: 0.0,
        image: image,
        quantity: qty,
        erpSource: _erpSourceOf(item),
      );
    }).toList();
  }

  /// Sepet kaleminin şirket kodunu çözer.
  ///
  /// `CartItem` DTO'sunda ayrı bir `ErpSource` alanı **yok**; şirket
  /// `ProductSnapshot` JSON metninin içinde (`erpSource`) taşınıyor (backend
  /// M1'den beri yazıyor). Snapshot yok/bozuksa boş döner — kalem sepette
  /// "Diğer" başlığı altında görünür, siparişin bölünmesi bundan etkilenmez.
  /// Uca bir gün `ErpSource` eklenirse burada tek satır yeter.
  String _erpSourceOf(dynamic item) {
    final direct = item['erpSource'] ?? item['ErpSource'] ?? item['erpsource'];
    if (direct != null && direct.toString().isNotEmpty) return direct.toString();

    final raw = item['productSnapshot'] ?? item['ProductSnapshot'] ?? item['productsnapshot'];
    if (raw is! String || raw.isEmpty) return '';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final value = decoded['erpSource'] ?? decoded['ErpSource'];
        if (value != null) return value.toString();
      }
    } catch (_) {
      // Snapshot bozuk — şirket bilinmiyor, kalem yine de sepette kalır.
    }
    return '';
  }

  double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }
}
