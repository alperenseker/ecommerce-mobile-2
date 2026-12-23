/// FAZ 49 — mağazadaki toplu satış grupları. Web'deki karşılığı
/// `assets/js/pages/shop-bulk.js`; adet, stok ve toplam kuralları aynıdır.
library;

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../data/repositories/cart/api_cart_repository.dart';
import '../../../data/repositories/product/api_products_repository.dart';
import '../../../utils/constants/text_strings.dart';
import '../../../utils/popups/loaders.dart';
import '../models/bulk_sale_model.dart';
import '../models/product_model.dart';
import 'product/cart_controller.dart';

class BulkSaleController extends GetxController {
  static BulkSaleController get instance => Get.find();

  /// Çok grup ürünleri aşağı itmesin: gerisi "Tümünü göster" ile açılır.
  static const int firstGroups = 3;

  final RxList<BulkSaleGroupModel> groups = <BulkSaleGroupModel>[].obs;
  final RxBool showAll = false.obs;
  final RxSet<String> openGroups = <String>{}.obs;

  /// Son toplu eklemenin sonucu, grup başına.
  final RxMap<String, BulkSaleAddResult> results = <String, BulkSaleAddResult>{}.obs;

  /// Müşterinin değiştirdiği adetler; dokunulmayan üründe kayıt yoktur.
  final RxMap<String, int> _quantities = <String, int>{}.obs;

  /// Yanıtı beklenen istekler: grup kimliği ya da 'grup|ürün'.
  final RxSet<String> _pending = <String>{}.obs;

  AppLifecycleListener? _lifecycleListener;

  CartController get _cart => CartController.instance;

  @override
  void onInit() {
    super.onInit();
    load();
    // Gruplar panelden uygulama açıkken değişebilir; sepet ve yetkiler gibi
    // uygulama her ön plana döndüğünde yeniden okunur.
    _lifecycleListener = AppLifecycleListener(onResume: load);
  }

  @override
  void onClose() {
    _lifecycleListener?.dispose();
    super.onClose();
  }

  Future<void> load() async {
    try {
      groups.assignAll(await ApiProductRepository.instance.fetchBulkSales());
    } catch (_) {
      // Bilerek sessiz: mağaza grupsuz da çalışır, eldeki gruplar kalır.
    }
  }

  /// Mağazadaki listeye uyan gruplar: süzgeç ya da arama yoksa hepsi, varsa
  /// yalnız sonuçta ürünü olan ya da adı aranan gruplar.
  List<BulkSaleGroupModel> matching({
    required bool filtered,
    required String query,
    required List<ProductModel> products,
  }) {
    if (!filtered) return groups.toList();
    final ids = products.map((product) => product.id).toSet();
    final term = query.trim().toLowerCase();
    return groups
        .where((group) =>
            group.items.any((item) => ids.contains(item.product.id)) ||
            (term.isNotEmpty && group.name.toLowerCase().contains(term)))
        .toList();
  }

  void toggle(BulkSaleGroupModel group) {
    results.remove(group.id); // eski eklemenin sonucu sonraki açılışta durmasın
    if (!openGroups.remove(group.id)) openGroups.add(group.id);
  }

  List<BulkSaleRow> rowsOf(BulkSaleGroupModel group) {
    final cart = _cart;
    return [
      for (final item in group.items)
        BulkSaleRow.of(
          item,
          orderable: cart.isProductOrderable(item.product),
          canOrderWithoutStock: cart.canOrderWithoutStockFor(item.product.erpSource),
          chosenQuantity: _quantities[_key(group, item.product)],
        ),
    ];
  }

  void setQuantity(BulkSaleGroupModel group, ProductModel product, int quantity) =>
      _quantities[_key(group, product)] = quantity;

  bool isAdding(BulkSaleGroupModel group, [ProductModel? product]) =>
      _pending.contains(product == null ? group.id : _key(group, product));

  /// Gruptan tek ürünü ekler.
  Future<void> addOne(BulkSaleGroupModel group, BulkSaleRow row) async {
    if (!row.selected || _rejectWrongQuantity(row) || _askSignIn()) return;

    await _whilePending(_key(group, row.product), () async {
      try {
        await _cart.addFromBulkSale(row.product, row.quantity);
        TLoaders.customToast(message: TTexts.productAddedToCart.tr);
      } on CartRequestException catch (e) {
        _showError(e, reasonText(e.reason));
      }
    });
  }

  /// Seçili ürünlerin hepsini tek istekte ekler; sonuç grubun altında yazılır.
  Future<void> addAll(BulkSaleGroupModel group) async {
    final selected = rowsOf(group).where((row) => row.selected).toList();
    if (selected.isEmpty || selected.any(_rejectWrongQuantity) || _askSignIn()) return;

    await _whilePending(group.id, () async {
      try {
        results[group.id] = await _cart.addBulkSale(
          group.id,
          {for (final row in selected) row.product.id: row.quantity},
        );
      } on CartRequestException catch (e) {
        if (e.statusCode == 404) {
          TLoaders.warningSnackBar(title: TTexts.ohSnap.tr, message: TTexts.bulkGroupGone.tr);
          await load();
          return;
        }
        _showError(e, null);
      }
    });
  }

  /// Sunucunun ret sebebi, kullanıcının dilinde; tanınmayan kodda null.
  static String? reasonText(String? reason) => switch (reason) {
        'insufficient_stock' => TTexts.bulkReasonStock.tr,
        'no_price' => TTexts.noPriceContactUs.tr,
        'product_unavailable' => TTexts.bulkReasonUnavailable.tr,
        'min_order_qty' || 'order_step' => TTexts.bulkReasonQuantity.tr,
        _ => null,
      };

  /// "en az 2 · adım 2 · en fazla 4"; kural yoksa boş.
  static String rulesText(BulkSaleRow row, {required bool withMax}) {
    final maxQty = row.rules.maxValid;
    return [
      if (row.rules.min > 1) TTexts.bulkMinQty.trParams({'min': '${row.rules.min}'}),
      if (row.rules.step > 1) TTexts.bulkQtyStep.trParams({'step': '${row.rules.step}'}),
      if (withMax && maxQty != null) TTexts.bulkMaxQty.trParams({'max': '$maxQty'}),
    ].join(' · ');
  }

  static String wrongQuantityText(BulkSaleRow row) =>
      TTexts.bulkWrongQuantity.trParams({'rule': rulesText(row, withMax: true)});

  static String _key(BulkSaleGroupModel group, ProductModel product) => '${group.id}|${product.id}';

  /// Geçersiz adet sunucuya gitmez; sebebi yazılır.
  bool _rejectWrongQuantity(BulkSaleRow row) {
    if (row.valid) return false;
    TLoaders.warningSnackBar(title: row.product.title, message: wrongQuantityText(row));
    return true;
  }

  bool _askSignIn() {
    if (!_cart.authRepo.isGuestUser) return false;
    _cart.authRepo.showSignInRequiredPopup();
    return true;
  }

  void _showError(CartRequestException e, String? message) {
    if (e.statusCode == 401) return _cart.authRepo.showSignInRequiredPopup();
    TLoaders.warningSnackBar(title: TTexts.ohSnap.tr, message: message ?? TTexts.cartUpdateFailed.tr);
  }

  Future<void> _whilePending(String key, Future<void> Function() action) async {
    if (!_pending.add(key)) return;
    try {
      await action();
    } finally {
      _pending.remove(key);
    }
  }
}
