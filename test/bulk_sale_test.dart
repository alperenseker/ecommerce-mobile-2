// FAZ 48 / 49 — "herkes stoksuz sipariş verebilir" anahtarı, stok yazılmaması ve
// toplu satış grupları: model okuma, adet kuralı, toplam, sepete ekleme ve ekran.
// Ağa çıkmaz.
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:iconsax/iconsax.dart';
import 'package:sieger/common/widgets/products/cart/bottom_add_to_cart_widget.dart';
import 'package:sieger/common/widgets/products/product_cards/widgets/add_to_cart_button.dart';
import 'package:sieger/data/repositories/authentication/authentication_repository.dart';
import 'package:sieger/data/repositories/cart/api_cart_repository.dart';
import 'package:sieger/features/personalization/controllers/public_settings_controller.dart';
import 'package:sieger/features/personalization/controllers/user_settings_controller.dart';
import 'package:sieger/features/personalization/models/public_settings_model.dart';
import 'package:sieger/features/personalization/models/user_settings_model.dart';
import 'package:sieger/features/shop/controllers/bulk_sale_controller.dart';
import 'package:sieger/features/shop/controllers/product/cart_controller.dart';
import 'package:sieger/features/shop/controllers/product/variation_controller.dart';
import 'package:sieger/features/shop/models/bulk_sale_model.dart';
import 'package:sieger/features/shop/models/cart_item_model.dart';
import 'package:sieger/features/shop/models/product_model.dart';
import 'package:sieger/features/shop/screens/store/widgets/bulk_sale_section.dart';
import 'package:sieger/home_menu.dart';
import 'package:sieger/localization/Languages/brazilian.dart';
import 'package:sieger/localization/Languages/english.dart';
import 'package:sieger/localization/Languages/french.dart';
import 'package:sieger/localization/Languages/german.dart';
import 'package:sieger/localization/Languages/kazakh.dart';
import 'package:sieger/localization/Languages/portuguese.dart';
import 'package:sieger/localization/Languages/russian.dart';
import 'package:sieger/localization/Languages/spanish.dart';
import 'package:sieger/localization/Languages/turkish.dart';
import 'package:sieger/localization/Languages/vietnamese.dart';
import 'package:sieger/utils/local_storage/storage_utility.dart';
import 'package:sieger/utils/theme/theme.dart';

// ── Örnek yanıt (GET /products/bulk-sales biçiminde) ───────────────────────

Map<String, dynamic> sill() => {
      'ProductId': 'p-a', 'Sku': 'P-300', 'Name': 'Подоконник Sauberg 300 мм белый',
      'Description': 'Глянцевый ПВХ подоконник.', 'Price': 4000, 'StockAmount': 109, 'StockStatus': 'in_stock',
      'IsActive': true, 'ErpSource': 'siegerkf', 'HasPrice': true, 'PriceHidden': false,
    };

/// Хлыстом satılır: en az 2, adım 2.
Map<String, dynamic> frame() => {
      'ProductId': 'p-b', 'Sku': 'P-58', 'Name': 'Профиль рамы Sieger 58 мм', 'Price': 3600, 'StockAmount': 206,
      'IsActive': true, 'ErpSource': 'siegerkf', 'HasPrice': true, 'PriceHidden': false,
      'SalesUnitName': 'хлыст', 'SalesUnitSize': 6, 'MinOrderQty': 2, 'OrderStep': 2,
    };

/// Stoğu yok.
Map<String, dynamic> flashing() => {
      'ProductId': 'p-c', 'Name': 'Отлив наружный 130 мм', 'Price': 6200, 'StockAmount': 0,
      'StockStatus': 'out_of_stock', 'IsActive': true, 'ErpSource': 'siegerkf', 'HasPrice': true, 'PriceHidden': false,
    };

Map<String, dynamic> handle() => {
      'ProductId': 'p-d', 'Name': 'Ручка оконная Roto', 'Price': 9900, 'StockAmount': 3, 'IsActive': true,
      'ErpSource': 'siegersys', 'HasPrice': true, 'PriceHidden': false,
    };

Map<String, dynamic> line(Map<String, dynamic> product, int quantity) => {'Product': product, 'Quantity': quantity};

Map<String, dynamic> windowSet() => {
      'GroupId': 'g-okno', 'Name': 'Комплект для окна', 'Description': 'Подоконник, отлив и ручка.',
      'Items': [line(sill(), 11), line(frame(), 2), line(flashing(), 1), line(handle(), 2)],
    };

ProductModel productOf(Map<String, dynamic> json) => ProductModel.fromJson(json['ProductId'] as String, json);

BulkSaleGroupModel groupOf(Map<String, dynamic> json) => BulkSaleGroupModel.fromJson(json);

BulkSaleRow row(Map<String, dynamic> product, int quantity, {bool orderable = true, bool anyStock = false, int? chosen}) =>
    BulkSaleRow.of(BulkSaleItemModel.fromJson(line(product, quantity)),
        orderable: orderable, canOrderWithoutStock: anyStock, chosenQuantity: chosen);

// ── Denetleyici taklitleri ─────────────────────────────────────────────────

class _TestAuth extends AuthenticationRepository {
  @override
  void onReady() {}

  int signInAsked = 0;

  @override
  void showSignInRequiredPopup({String? message}) => signInAsked++;
}

/// Sunucu sepeti: eklenenleri toplar, istenen sonucu ya da hatayı döner.
class _TestCartRepository extends ApiCartRepository {
  final Map<String, int> cart = {};
  final List<String> calls = [];
  BulkSaleAddResult? bulkResult;
  CartRequestException? error;

  void _add(String id, int quantity) => cart[id] = (cart[id] ?? 0) + quantity;

  @override
  Future<List<CartItemModel>?> fetchUserCart(String userId) async => [
        for (final e in cart.entries)
          CartItemModel(cartItemId: 'ci-${e.key}', productId: e.key, title: e.key, price: 1, quantity: e.value),
      ];

  @override
  Future<void> addFromBulkSale({required String userId, required String productId, required int quantity}) async {
    calls.add('add $userId $productId×$quantity');
    if (error != null) throw error!;
    _add(productId, quantity);
  }

  @override
  Future<BulkSaleAddResult> addBulk({
    required String userId,
    required String groupId,
    required Map<String, int> quantities,
  }) async {
    calls.add('bulk $userId $groupId $quantities');
    if (error != null) throw error!;
    quantities.forEach(_add);
    return bulkResult ?? BulkSaleAddResult(addedCount: quantities.length);
  }
}

class _TestBulkSaleController extends BulkSaleController {
  int loads = 0;

  @override
  Future<void> load() async => loads++;
}

class _TestPublicSettings extends PublicSettingsController {
  @override
  Future<void> ensureLoaded() async {}

  @override
  Future<void> reload() async {}
}

class _Tr extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'en_US': English.language, 'ru': Russian.language, 'tr': Turkish.language, 'kk': Kazakh.language,
        'fr': French.language, 'de': German.language, 'es': Spanish.language, 'pt_PT': Portuguese.language,
        'pt_BR': PortugueseBR.language, 'vi': Vietnamese.language,
      };
}

const locales = {
  'en': Locale('en', 'US'), 'ru': Locale('ru'), 'tr': Locale('tr'), 'kk': Locale('kk'), 'fr': Locale('fr'),
  'de': Locale('de'), 'es': Locale('es'), 'pt': Locale('pt', 'PT'), 'br': Locale('pt', 'BR'), 'vi': Locale('vi'),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Modeller', () {
    test('grup: ürün katalogdaki gibi çözülür, adet paneldeki', () {
      final g = groupOf(windowSet());
      expect([g.id, g.name], ['g-okno', 'Комплект для окна']);
      expect(g.items.map((i) => i.quantity), [11, 2, 1, 2]);
      expect(g.items[0].product.price, 4000);
      expect([g.items[0].minOrderQty, g.items[0].orderStep, g.items[0].salesUnitName], [1, 1, '']);
      expect([g.items[1].minOrderQty, g.items[1].orderStep, g.items[1].salesUnitName], [2, 2, 'хлыст']);
      // Açıklaması olmayan grupta alan hiç gelmez.
      expect(groupOf(windowSet()..remove('Description')).description, '');
    });

    test('ekleme sonucu: eklenen sayısı ve eklenemeyenler', () {
      final r = BulkSaleAddResult.fromJson({
        'Cart': {'Items': <dynamic>[]}, 'AddedCount': 2,
        'Skipped': [
          {'ProductId': 'p-c', 'ProductName': 'C', 'Quantity': 1, 'Reason': 'insufficient_stock', 'Message': 'Insufficient stock'},
        ],
      });
      expect(r.addedCount, 2);
      expect(r.skipped.single.reason, 'insufficient_stock');
      expect(BulkSaleAddResult.fromJson({'AddedCount': 4, 'Skipped': <dynamic>[]}).skipped, isEmpty);
    });

    test('tek ürün eklemenin reddi: koddan, 404\'ten ya da cümleden sebep', () {
      CartRequestException of(int status, Map<String, dynamic> body) => CartRequestException.fromResponse(
          dio.Response(requestOptions: dio.RequestOptions(), statusCode: status, data: body));
      expect(of(400, {'ErrorCode': 'insufficient_stock', 'Message': 'Insufficient stock. Available: 3'}).reason, 'insufficient_stock');
      expect(of(400, {'errorCode': 'order_step', 'message': '…'}).reason, 'order_step');
      expect(of(404, {'Message': 'Product not found'}).reason, 'product_unavailable');
      expect(of(400, {'Message': 'Bu ürün için size tanımlı bir fiyat yok.'}).reason, 'no_price');
      expect(of(500, {'Message': 'Error adding product to cart'}).reason, isNull);
      final offline = CartRequestException.fromResponse(null);
      expect([offline.statusCode, offline.message, offline.reason], [null, '', null]);
    });

    test('genel anahtar: stok kapısını açar, müşterinin kendi yetkisi sayılmaz', () {
      final s = UserSettingsModel.fromJson({
        'CanOrderWithoutStock': true,
        'CompanySettings': [
          {'ErpSourceId': 'src-kf', 'ErpSourceCode': 'siegerkf', 'CanOrderWithoutStock': true},
          {'ErpSourceCode': 'SiegerSys', 'CanOrderWithoutStock': true, 'StockPermissionFromGlobal': true},
          {'ErpSourceCode': 'danke', 'CanOrderWithoutStock': false},
        ],
      });
      expect(['siegerkf', 'src-kf', 'siegersys', 'danke', ''].map(s.canOrderWithoutStockFor), [true, true, true, false, false]);
      expect(['siegerkf', 'src-kf', 'siegersys', 'danke', ''].map(s.hasOwnStockPermissionFor), [true, true, false, false, false]);
    });

    test('eski API: işaret ve şirket satırı yoksa bugünkü davranış', () {
      final rows = UserSettingsModel.fromJson({
        'CompanySettings': [{'ErpSourceCode': 'siegerkf', 'CanOrderWithoutStock': true}],
      });
      expect(rows.hasOwnStockPermissionFor('siegerkf'), isTrue);
      expect(UserSettingsModel.fromJson({'CanOrderWithoutStock': true}).hasOwnStockPermissionFor('siegerkf'), isTrue);
      expect(PublicSettingsModel.fromJson(const {}).orderWithoutStockForAll, isFalse);
      expect(PublicSettingsModel.fromJson({'orderWithoutStockForAll': true}).orderWithoutStockForAll, isTrue);
    });
  });

  group('Satır — adet ve tutar', () {
    test('kuralsız ürün: paneldeki adet, ±1, eksi 0 = istemiyorum', () {
      final r = row(sill(), 11);
      expect([r.quantity, r.total, r.rules.maxValid], [11, 44000, 109]);
      expect([r.stepped(1), r.stepped(-1)], [12, 10]);
      expect(row(sill(), 11, chosen: 1).stepped(-1), 0);
      expect(row(sill(), 11, chosen: 0).stepped(1), 1);
      expect(row(sill(), 11, chosen: 0).canDecrease, isFalse);
      expect(row(sill(), 11, chosen: 109).canIncrease, isFalse);
      expect(row(sill(), 11, chosen: 110).valid, isFalse);
      expect(row(sill(), 11, chosen: 110).total, 0);
      expect(row(sill(), 11, chosen: 500).stepped(-1), 109);
    });

    test('adet kuralı olan ürün: en az 2, adım 2', () {
      expect(row(frame(), 2).quantity, 2);
      expect(row(frame(), 3).quantity, 4); // kural sonradan değişti → en yakın geçerli adet
      expect(row(frame(), 2).stepped(1), 4);
      expect(row(frame(), 2).stepped(-1), 0);
      expect(row(frame(), 2, chosen: 0).stepped(1), 2);
      expect(row(frame(), 2, chosen: 5).stepped(1), 6);
      expect(row(frame(), 2, chosen: 5).stepped(-1), 4);
      expect(row(frame(), 2, chosen: 3).valid, isFalse);
      expect(row(frame(), 2, chosen: 0).valid, isTrue);
      expect(row(frame(), 2, chosen: 4).total, 14400);
      expect(row({...frame(), 'StockAmount': 7}, 2, chosen: 6).canIncrease, isFalse); // 7'ye sığan en büyük geçerli adet 6
    });

    test('stok yetmiyor: eklenebilen en çok adet; izin varsa sınır yok', () {
      final capped = row(handle(), 5);
      expect([capped.quantity, capped.capped, capped.canIncrease], [3, true, false]);
      final free = row(handle(), 5, anyStock: true);
      expect([free.quantity, free.capped, free.rules.maxValid, free.canIncrease], [5, false, null, true]);
      // Minimum bile sığmıyor → eklenemez.
      final none = row({...frame(), 'StockAmount': 1}, 2);
      expect([none.addable, none.quantity, none.selected, none.canDecrease], [false, 0, false, false]);
      // Stoksuz ürün: izinle eklenir.
      expect(row(flashing(), 1, orderable: false).addable, isFalse);
      expect(row(flashing(), 1, anyStock: true).total, 6200);
    });

    test('indirimli ürün ödenen fiyattan hesaplanır', () {
      expect(row({...sill(), 'OldPrice': 5000}, 2).total, 8000);
    });
  });

  group('Özet', () {
    test('toplam yalnız seçilenlerden; çıkarılan ürün düğmeyi "seçilenleri" yapar', () {
      final all = BulkSaleSummary([row(sill(), 11), row(frame(), 2), row(flashing(), 1, orderable: false), row(handle(), 2)]);
      expect(all.total, 44000 + 7200 + 19800);
      expect([all.selected.length, all.rows.length, all.hasUnavailable, all.isPartial], [3, 4, true, false]);
      final some = BulkSaleSummary([row(sill(), 11, chosen: 0), row(frame(), 2)]);
      expect([some.total, some.isPartial], [7200, true]);
      final empty = BulkSaleSummary([row(sill(), 11, chosen: 0)]);
      expect([empty.total, empty.isPartial], [null, false]);
    });

    test('fiyatı belirlenmemiş ürün toplama girmez; hiç fiyat yoksa toplam yazılmaz', () {
      final noPrice = {...flashing(), 'Price': 0, 'HasPrice': false};
      final mixed = BulkSaleSummary([row(sill(), 1), row(noPrice, 1, anyStock: true)]);
      expect([mixed.total, mixed.hasUnpriced, mixed.selected.length], [4000, true, 2]);
      final only = BulkSaleSummary([row(noPrice, 1, anyStock: true)]);
      expect([only.total, only.hasUnpriced], [null, false]);
    });

    test('fiyat misafirden gizliyse toplam da gizli', () {
      final hidden = {...sill(), 'Price': 0, 'HasPrice': false, 'PriceHidden': true};
      final s = BulkSaleSummary([row(hidden, 1), row(frame(), 2)]);
      expect([s.priceHidden, s.total, s.hasUnpriced], [true, null, false]);
    });
  });

  test('metinler on dilde aynı yer tutucularla', () {
    final keys = English.language.keys.where((k) => k.startsWith('bulk')).toSet();
    List<String> params(String text) => RegExp(r'@\w+').allMatches(text).map((m) => m[0]!).toList()..sort();
    expect(keys.length, 23);
    for (final language in _Tr().keys.entries) {
      for (final key in keys) {
        expect(params(language.value[key]!), params(English.language[key]!), reason: '${language.key} $key');
      }
    }
  });

  group('Ekran', () {
    late _TestAuth auth;
    late _TestCartRepository server;
    late _TestBulkSaleController bulk;
    late CartController cart;

    setUpAll(() async {
      final dir = await Directory.systemTemp.createTemp('faz49_ekran');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'), (call) async => dir.path);
      await GetStorage.init();
      await TLocalStorage.init('faz49');
      final poppins = FontLoader('Poppins');
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        poppins.addFont(rootBundle.load('assets/fonts/Poppins-$w.ttf'));
      }
      await poppins.load();
    });

    setUp(() async {
      await GetStorage().write('isGuestMode', true); // sepet açılışta sunucuya gitmesin
      auth = _TestAuth();
      Get.put<AuthenticationRepository>(auth, permanent: true);
      Get.put(VariationController(), permanent: true);
      Get.put<PublicSettingsController>(_TestPublicSettings(), permanent: true);
      Get.put(UserSettingsController(), permanent: true);
      server = Get.put<ApiCartRepository>(_TestCartRepository(), permanent: true) as _TestCartRepository;
      cart = Get.put(CartController(), permanent: true);
      bulk = Get.put<BulkSaleController>(_TestBulkSaleController(), permanent: true) as _TestBulkSaleController;
      bulk.groups.assignAll([groupOf(windowSet())]);
      await GetStorage().write('isGuestMode', false);
      auth.customUserId.value = 'u-1';
    });

    tearDown(() => Get.deleteAll(force: true));

    Future<void> pump(WidgetTester tester, {double width = 390, String language = 'tr', bool dark = false, Widget? home}) async {
      tester.view.physicalSize = Size(width * 3, 2600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GetMaterialApp(
        theme: dark ? TAppTheme.darkTheme : TAppTheme.lightTheme,
        translations: _Tr(),
        locale: locales[language],
        fallbackLocale: const Locale('en', 'US'),
        home: Scaffold(
          body: home ??
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Obx(() => TBulkSaleSection(groups: bulk.groups.toList())),
              ),
        ),
      ));
      await tester.pump();
    }

    Finder tile(String id) => find.byKey(ValueKey(id));
    Finder inTile(String id, Finder f) => find.descendant(of: tile(id), matching: f);

    Future<void> settleMessages(WidgetTester tester) async => tester.pumpAndSettle(const Duration(seconds: 5));

    testWidgets('kapalı grup içeriğini, toplamı ve ürün sayısını yazar', (tester) async {
      await pump(tester);
      expect(find.text('Toplu Satış'), findsOneWidget);
      expect(find.textContaining('11 × Подоконник', findRichText: true), findsOneWidget);
      expect(find.textContaining('2 × Ручка оконная', findRichText: true), findsOneWidget);
      expect(find.text('₸71,000.00'), findsOneWidget); // 44 000 + 7 200 + 19 800; stoksuz C dahil değil
      expect(find.text('3 / 4 ürün'), findsOneWidget);
      expect(tile('p-a'), findsNothing);
    });

    testWidgets('açık grup: adetler, toplam ve eklenemeyen ürünün notu', (tester) async {
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      expect(inTile('p-a', find.text('₸44,000.00')), findsOneWidget);
      expect(inTile('p-b', find.text('en az 2 · adım 2')), findsOneWidget);
      expect(inTile('p-b', find.text('/ хлыст')), findsOneWidget);
      expect(inTile('p-c', find.text('—')), findsOneWidget);
      expect(find.text('Soluk görünen ürünler şu anda sepete eklenemiyor ve toplama dahil değil.'), findsOneWidget);

      await tester.tap(inTile('p-b', find.byIcon(Iconsax.add)));
      await tester.pump();
      expect(inTile('p-b', find.text('₸14,400.00')), findsOneWidget);
      expect(find.text('Toplam: ₸78,200.00'), findsOneWidget);

      await tester.enterText(inTile('p-a', find.byType(TextField)), '500');
      await tester.pump();
      expect(find.text('Adet uygun değil: en fazla 109'), findsOneWidget);
      await tester.enterText(inTile('p-a', find.byType(TextField)), '0');
      await tester.pump();
      expect(find.text('Seçilenleri Sepete Ekle'), findsOneWidget);
      expect(find.text('2 / 4 ürün'), findsOneWidget);
    });

    testWidgets('genel anahtar açılınca stoksuz ürün de eklenir (misafirde de)', (tester) async {
      await pump(tester);
      PublicSettingsController.instance.settings.value = const PublicSettingsModel(orderWithoutStockForAll: true);
      await tester.pump();
      expect(find.text('₸77,200.00'), findsOneWidget);
      expect(find.text('4 / 4 ürün'), findsOneWidget);
      // Fiyatsız ürünü sipariş etmeye yetmez.
      final noPrice = productOf({...sill(), 'ProductId': 'p-e', 'Price': 0, 'HasPrice': false});
      expect(cart.isPriceBlocked(noPrice), isTrue);
      expect(cart.isProductOrderable(noPrice), isFalse);
      UserSettingsController.instance.settings.value = UserSettingsModel.fromJson({
        'CompanySettings': [{'ErpSourceCode': 'siegerkf', 'CanOrderWithoutStock': true}],
      });
      expect(cart.isPriceBlocked(noPrice), isFalse);
    });

    testWidgets('hepsini ekle: seçilenler tek istekte gider, sonuç yazılır, sepet sunucudan okunur', (tester) async {
      server.bulkResult = const BulkSaleAddResult(addedCount: 2, skipped: [
        BulkSaleSkippedLine(productId: 'p-d', reason: 'insufficient_stock', message: 'Insufficient stock'),
      ]);
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      await tester.tap(find.text('Hepsini Sepete Ekle'));
      await tester.pumpAndSettle();
      expect(server.calls, ['bulk u-1 g-okno {p-a: 11, p-b: 2, p-d: 2}']);
      expect(find.text('2 ürün sepete eklendi.'), findsOneWidget);
      expect(find.text('• Ручка оконная Roto — İstenen adet için stok yetersiz.'), findsOneWidget);
      expect(cart.getProductQuantityInCart('p-a'), 11);
      expect(cart.noOfCartItems.value, 15);
      final tabs = Get.put(AppScreenController());
      await tester.tap(find.text('Sepeti Görüntüle'));
      expect(tabs.selectedMenu.value, 2);
      // Grup kapanıp açılınca eski sonuç durmaz.
      await tester.tap(find.text('İçeriği Gizle'));
      await tester.pump();
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      expect(find.text('2 ürün sepete eklendi.'), findsNothing);
    });

    testWidgets('sonuç, yüzen alt çubuğun arkasında kalmaz', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 600 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      const barHeight = 90.0;
      await tester.pumpWidget(GetMaterialApp(
        theme: TAppTheme.lightTheme,
        translations: _Tr(),
        locale: locales['tr'],
        home: Scaffold(
          extendBody: true,
          bottomNavigationBar: const SizedBox(height: barHeight),
          body: SingleChildScrollView(
            child: Column(children: [
              Obx(() => TBulkSaleSection(groups: bulk.groups.toList())),
              const SizedBox(height: 2000),
            ]),
          ),
        ),
      ));
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      // Düğme çubuğun hemen üstünde: sonuç, kaydırılmazsa çubuğun arkasında belirir.
      final button = find.widgetWithText(ElevatedButton, 'Hepsini Sepete Ekle');
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      scroll.jumpTo(tester.getBottomLeft(button).dy - (600 - barHeight - 4));
      await tester.pump();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(server.calls, hasLength(1));
      expect(tester.getBottomLeft(find.text('3 ürün sepete eklendi.')).dy, lessThan(600 - barHeight));
    });

    testWidgets('geçersiz adet sunucuya gitmez', (tester) async {
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      await tester.enterText(inTile('p-b', find.byType(TextField)), '3');
      await tester.pump();
      await tester.tap(find.text('Hepsini Sepete Ekle'));
      await tester.tap(inTile('p-b', find.byIcon(Iconsax.shopping_bag)));
      await tester.pump();
      expect(server.calls, isEmpty);
      await settleMessages(tester);
    });

    testWidgets('tek ürün ekle: sepettekinin üstüne, yalnız o ürün', (tester) async {
      server.cart['p-a'] = 5;
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      await tester.tap(inTile('p-a', find.byIcon(Iconsax.shopping_bag)));
      await tester.pump();
      expect(server.calls, ['add u-1 p-a×11']);
      expect(cart.getProductQuantityInCart('p-a'), 16);
      await settleMessages(tester);
    });

    testWidgets('tek ürün reddedilirse sebebi yazılır', (tester) async {
      server.error = const CartRequestException(statusCode: 400, message: 'Bu ürün için size tanımlı bir fiyat yok.');
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      await tester.tap(inTile('p-a', find.byIcon(Iconsax.shopping_bag)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Bu ürün için size tanımlı bir fiyat yok. Lütfen bizimle iletişime geçin.'), findsOneWidget);
      expect(cart.getProductQuantityInCart('p-a'), 0);
      await settleMessages(tester);
    });

    testWidgets('misafir: giriş istenir, istek gitmez', (tester) async {
      await GetStorage().write('isGuestMode', true);
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      await tester.tap(find.text('Hepsini Sepete Ekle'));
      await tester.tap(inTile('p-a', find.byIcon(Iconsax.shopping_bag)));
      await tester.pump();
      expect(auth.signInAsked, 2);
      expect(server.calls, isEmpty);
    });

    testWidgets('grup yayından kalktıysa söylenir ve gruplar yeniden okunur', (tester) async {
      server.error = const CartRequestException(message: 'Toplu satış grubu bulunamadı.', statusCode: 404);
      await pump(tester);
      await tester.tap(find.text('İçeriği Gör'));
      await tester.pump();
      final loads = bulk.loads;
      await tester.tap(find.text('Hepsini Sepete Ekle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Bu grup artık yayında değil.'), findsOneWidget);
      expect(bulk.loads, loads + 1);
      await settleMessages(tester);
    });

    testWidgets('üçten çok grup: ilk üçü, gerisi "Tümünü Göster" ile', (tester) async {
      bulk.groups.assignAll([for (var i = 1; i <= 5; i++) groupOf({...windowSet(), 'GroupId': 'g$i', 'Name': 'Set $i'})]);
      await pump(tester);
      expect(find.textContaining('Set '), findsNWidgets(3));
      await tester.tap(find.text('Tümünü Göster (5)'));
      await tester.pump();
      expect(find.textContaining('Set '), findsNWidgets(5));
      expect(find.textContaining('Tümünü Göster'), findsNothing);
    });

    test('arama / süzgeç: sonuçta ürünü olan ya da adı aranan grup', () {
      bulk.groups.assignAll([
        groupOf(windowSet()),
        groupOf({'GroupId': 'g-dver', 'Name': 'Дверной набор', 'Items': [line(handle(), 1)]}),
      ]);
      List<String> ids(bool filtered, String query, List<Map<String, dynamic>> found) =>
          bulk.matching(filtered: filtered, query: query, products: found.map(productOf).toList()).map((g) => g.id).toList();
      expect(ids(false, '', []), ['g-okno', 'g-dver']);
      expect(ids(true, 'sauberg', [sill()]), ['g-okno']);
      expect(ids(true, 'roto', [handle()]), ['g-okno', 'g-dver']);
      expect(ids(true, 'ДВЕРНОЙ', []), ['g-dver']);
      expect(ids(true, '', []), isEmpty); // fiyat / kategori süzgeci boş sonuç verdi
    });

    // Dar ekran, uzun tutar, on dil, açık ve koyu tema.
    for (final width in [320.0, 430.0]) {
      testWidgets('taşma yok — ${width.toInt()} px', (tester) async {
        bulk.groups.assignAll([
          groupOf({
            ...windowSet(),
            'Items': [
              line({...sill(), 'Price': 12345678.5, 'OldPrice': 23456789.5}, 109),
              line(frame(), 200),
              line(flashing(), 1),
              line({...handle(), 'Price': 0, 'HasPrice': false}, 2),
            ],
          }),
        ]);
        bulk.results['g-okno'] = const BulkSaleAddResult(addedCount: 2, skipped: [
          BulkSaleSkippedLine(productId: 'p-d', reason: 'min_order_qty'),
        ]);
        for (final language in locales.keys) {
          for (final dark in [false, true]) {
            bulk.openGroups.clear();
            await pump(tester, width: width, language: language, dark: dark);
            expect(tester.takeException(), isNull, reason: 'kapalı $language koyu=$dark');
            bulk.openGroups.add('g-okno');
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'açık $language koyu=$dark');
          }
        }
      });
    }

    group('Kart ve detay düğmesi (FAZ 48)', () {
      Future<void> pumpButtons(WidgetTester tester, Map<String, dynamic> product) => pump(
            tester,
            home: Column(children: [
              ProductCardAddToCartButton(product: productOf(product)),
              TBottomAddToCart(product: productOf(product)),
            ]),
          );
      bool cardEnabled(WidgetTester tester) => tester.widget<OutlinedButton>(find.byType(OutlinedButton)).enabled;
      bool detailEnabled(WidgetTester tester) => tester.widget<ElevatedButton>(find.byType(ElevatedButton)).enabled;

      testWidgets('stoksuz üründe düğme aynı yazıyla kapalı; anahtar açılınca kendiliğinden açılır', (tester) async {
        await pumpButtons(tester, flashing());
        expect(find.text('Sepete Ekle'), findsNWidgets(2));
        expect([cardEnabled(tester), detailEnabled(tester)], [false, false]);
        expect(find.textContaining('Stok'), findsNothing);

        PublicSettingsController.instance.settings.value = const PublicSettingsModel(orderWithoutStockForAll: true);
        await tester.pump();
        expect(cardEnabled(tester), isTrue);
      });

      testWidgets('fiyatsız üründe "Fiyat sorunuz", kapalı; anahtar yetmez', (tester) async {
        PublicSettingsController.instance.settings.value = const PublicSettingsModel(orderWithoutStockForAll: true);
        await pumpButtons(tester, {...sill(), 'Price': 0, 'HasPrice': false});
        expect(find.text('Fiyat sorunuz'), findsNWidgets(2));
        expect([cardEnabled(tester), detailEnabled(tester)], [false, false]);
      });

      testWidgets('fiyatı misafirden gizli ürün: düğme açık, dokununca giriş istenir', (tester) async {
        await GetStorage().write('isGuestMode', true);
        await pumpButtons(tester, {...sill(), 'Price': 0, 'HasPrice': false, 'PriceHidden': true});
        expect(cardEnabled(tester), isTrue);
        await tester.tap(find.byType(OutlinedButton));
        expect(auth.signInAsked, 1);
      });
    });
  });
}
