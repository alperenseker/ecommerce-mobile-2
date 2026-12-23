/// FAZ 49 — toplu satış grupları (`GET /products/bulk-sales`) ve gruptaki
/// ürünlerin ekrandaki durumu.
///
/// Grup yalnız "hangi ürün, kaç adet" bilgisidir; kendi fiyatı yoktur. Ürünler
/// katalogdakiyle aynı satırdır: fiyat, giriş yapan hesabın gördüğü fiyat.
library;

import 'product_model.dart';

class BulkSaleGroupModel {
  const BulkSaleGroupModel({required this.id, required this.name, this.description = '', required this.items});

  factory BulkSaleGroupModel.fromJson(Map<String, dynamic> json) {
    final items = _read(json, 'Items');
    return BulkSaleGroupModel(
      id: _text(json, 'GroupId'),
      name: _text(json, 'Name'),
      description: _text(json, 'Description'),
      items: [
        if (items is List)
          for (final item in items.whereType<Map<String, dynamic>>()) BulkSaleItemModel.fromJson(item),
      ],
    );
  }

  final String id;
  final String name;
  final String description;
  final List<BulkSaleItemModel> items;
}

class BulkSaleItemModel {
  const BulkSaleItemModel({
    required this.product,
    required this.quantity,
    this.minOrderQty = 1,
    this.orderStep = 1,
    this.salesUnitName = '',
    this.shortDescription = '',
  });

  factory BulkSaleItemModel.fromJson(Map<String, dynamic> json) {
    final product = _read(json, 'Product') as Map<String, dynamic>;
    // Kuralı olmayan üründe alan hiç gelmez.
    int rule(String name) {
      final value = (_read(product, name) as num?)?.toInt() ?? 0;
      return value > 0 ? value : 1;
    }

    return BulkSaleItemModel(
      product: ProductModel.fromJson(_text(product, 'ProductId'), product),
      quantity: (_read(json, 'Quantity') as num).toInt(),
      minOrderQty: rule('MinOrderQty'),
      orderStep: rule('OrderStep'),
      salesUnitName: _text(product, 'SalesUnitName'),
      shortDescription: _text(product, 'ShortDescription'),
    );
  }

  final ProductModel product;

  /// Panelde girilen adet.
  final int quantity;

  /// Sunucunun adet kuralı: en az kaç, kaçar kaçar.
  final int minOrderQty;
  final int orderStep;

  /// Ürün ambalajla satılıyorsa ambalajın adı ("коробка"); fiyat onun fiyatıdır.
  final String salesUnitName;
  final String shortDescription;
}

/// Adet kuralı: geçerli adet [min] ve üstüne [step]'in katları — sunucununkiyle
/// aynı. [max] stoktur; stoksuz sipariş verebilen hesapta null.
class BulkSaleQtyRules {
  const BulkSaleQtyRules({this.min = 1, this.step = 1, this.max});

  final int min;
  final int step;
  final int? max;

  /// [max] içindeki en büyük geçerli adet. Sınır yoksa null, minimum bile
  /// sığmıyorsa 0.
  int? get maxValid {
    final limit = max;
    if (limit == null) return null;
    return limit < min ? 0 : min + (limit - min) ~/ step * step;
  }

  bool isValid(int qty) => qty >= min && (qty - min) % step == 0 && qty <= (maxValid ?? qty);

  /// En yakın geçerli adet, yukarı doğru; stok sınırına bakmaz.
  int suggest(int qty) => qty <= min ? min : min + (qty - min + step - 1) ~/ step * step;

  /// ± için bir sonraki geçerli adet; minimumdayken eksi 0'a ("istemiyorum")
  /// iner.
  int stepFrom(int qty, int direction) {
    if (direction < 0 && qty <= min) return 0;
    if (qty < min) return min;
    final aligned = min + (qty - min) ~/ step * step;
    final next = direction > 0 ? aligned + step : (aligned < qty ? aligned : aligned - step);
    final cap = maxValid;
    return cap != null && next > cap ? cap : next;
  }
}

/// Gruptaki bir ürünün ekrandaki durumu: eklenebilir mi, adet geçerli mi,
/// tutarı ne. Son sözü sunucu söyler; burada aynı kural önden uygulanır.
class BulkSaleRow {
  /// [chosenQuantity] müşterinin yazdığı adet (0 = "bu ürünü istemiyorum");
  /// dokunmadıysa null. [canOrderWithoutStock] false ise stok üst sınırdır.
  factory BulkSaleRow.of(
    BulkSaleItemModel item, {
    required bool orderable,
    required bool canOrderWithoutStock,
    int? chosenQuantity,
  }) {
    final rules = BulkSaleQtyRules(
      min: item.minOrderQty,
      step: item.orderStep,
      max: canOrderWithoutStock ? null : item.product.stock,
    );
    final maxQty = rules.maxValid;
    final addable = orderable && maxQty != 0;

    // Başlangıç paneldeki adettir. Kural sonradan değiştiyse en yakın geçerli
    // adet; stok yetmiyorsa eklenebilen en çok adet ("en fazla" yazılır).
    final wanted = rules.suggest(item.quantity);
    final capped = addable && maxQty != null && wanted > maxQty;
    return BulkSaleRow._(
      item: item,
      rules: rules,
      wanted: wanted,
      capped: capped,
      addable: addable,
      quantity: addable ? chosenQuantity ?? (capped ? maxQty : wanted) : 0,
    );
  }

  const BulkSaleRow._({
    required this.item,
    required this.rules,
    required this.wanted,
    required this.capped,
    required this.addable,
    required this.quantity,
  });

  final BulkSaleItemModel item;
  final BulkSaleQtyRules rules;

  /// Paneldeki adedin kurala uyan hâli.
  final int wanted;

  /// Paneldeki adet stoğa sığmadığı için düşürüldü.
  final bool capped;

  final bool addable;
  final int quantity;

  ProductModel get product => item.product;

  bool get selected => addable && quantity != 0;

  bool get valid => quantity == 0 || rules.isValid(quantity);

  bool get priced => !product.isPriceHidden;

  double get total => priced && valid ? quantity * product.price : 0;

  bool get canIncrease => addable && quantity < (rules.maxValid ?? quantity + 1);

  bool get canDecrease => quantity > 0;

  int stepped(int direction) => rules.stepFrom(quantity, direction);
}

/// Grubun özeti: seçilenler, toplam ve toplamın yanında yazılacak notlar.
class BulkSaleSummary {
  const BulkSaleSummary(this.rows);

  final List<BulkSaleRow> rows;

  List<BulkSaleRow> get selected => rows.where((row) => row.selected).toList();

  /// Müşterinin göreceği toplam; seçilenlerde fiyatı görünen ürün yoksa null.
  double? get total {
    final priced = selected.where((row) => row.priced);
    if (priceHidden || priced.isEmpty) return null;
    return priced.fold<double>(0, (sum, row) => sum + row.total);
  }

  /// Fiyatlar misafirden gizli: toplam da gizlenir.
  bool get priceHidden => rows.any((row) => row.product.priceHidden);

  bool get hasUnavailable => rows.any((row) => !row.addable);

  /// Fiyatı belirlenmemiş ürün toplamda yok ama sepete girecek.
  bool get hasUnpriced => total != null && selected.any((row) => !row.priced);

  /// Müşteri alabileceği bir ürünü çıkardı: düğme artık "hepsini" eklemiyor.
  bool get isPartial => selected.isNotEmpty && rows.any((row) => row.addable && row.quantity == 0);
}

/// `POST /cart/add-bulk` sonucu. Eklenemeyen ürün diğerlerini engellemez.
class BulkSaleAddResult {
  const BulkSaleAddResult({required this.addedCount, this.skipped = const []});

  factory BulkSaleAddResult.fromJson(Map<String, dynamic> json) => BulkSaleAddResult(
        addedCount: (_read(json, 'AddedCount') as num?)?.toInt() ?? 0,
        skipped: BulkSaleSkippedLine.listFrom(_read(json, 'Skipped')),
      );

  final int addedCount;
  final List<BulkSaleSkippedLine> skipped;
}

class BulkSaleSkippedLine {
  const BulkSaleSkippedLine({required this.productId, this.productName = '', this.reason = '', this.message = ''});

  static List<BulkSaleSkippedLine> listFrom(dynamic rows) => [
        if (rows is List)
          for (final row in rows.whereType<Map<String, dynamic>>())
            BulkSaleSkippedLine(
              productId: _text(row, 'ProductId'),
              productName: _text(row, 'ProductName'),
              reason: _text(row, 'Reason'),
              message: _text(row, 'Message'),
            ),
      ];

  final String productId;
  final String productName;

  /// `product_unavailable`, `no_price`, `insufficient_stock`, `min_order_qty`
  /// ya da `order_step`.
  final String reason;

  /// Sunucunun cümlesi; tanınmayan sebepte gösterilir.
  final String message;
}

/// Alanı PascalCase ya da camelCase adıyla okur.
dynamic _read(Map<String, dynamic> json, String name) =>
    json[name] ?? json[name[0].toLowerCase() + name.substring(1)];

String _text(Map<String, dynamic> json, String name) => (_read(json, name) ?? '').toString().trim();
