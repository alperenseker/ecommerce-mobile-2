// Sepet yalnız denetleyici kurulduğunda okunur. `CartController.instance` her
// erişimde bir nesne daha kurup atar; atılan nesneler de sepeti okuduğunda, `Obx`
// içindeki tek bir erişim (alt çubuktaki sayaç) uygulama açık kaldıkça süren bir
// istek döngüsüydü.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:sieger/data/repositories/authentication/authentication_repository.dart';
import 'package:sieger/data/repositories/cart/api_cart_repository.dart';
import 'package:sieger/features/shop/controllers/product/cart_controller.dart';
import 'package:sieger/features/shop/controllers/product/variation_controller.dart';
import 'package:sieger/features/shop/models/cart_item_model.dart';
import 'package:sieger/utils/local_storage/storage_utility.dart';

class _TestAuth extends AuthenticationRepository {
  @override
  void onReady() {}
}

class _TestCartRepository extends ApiCartRepository {
  int reads = 0;
  int quantity = 3;

  @override
  Future<List<CartItemModel>?> fetchUserCart(String userId) async {
    reads++;
    return [CartItemModel(cartItemId: 'ci-1', productId: 'p-a', title: 'A', price: 5000, quantity: quantity)];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _TestCartRepository server;

  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('sepet_dongusu');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (call) async => dir.path);
    await GetStorage.init();
    await TLocalStorage.init('sepet_dongusu');
  });

  Future<void> start({required bool guest}) async {
    await GetStorage().write('isGuestMode', guest);
    final auth = Get.put<AuthenticationRepository>(_TestAuth(), permanent: true);
    if (!guest) auth.customUserId.value = 'u-1';
    Get.put(VariationController(), permanent: true);
    server = Get.put<ApiCartRepository>(_TestCartRepository(), permanent: true) as _TestCartRepository;
    Get.lazyPut(() => CartController(), fenix: true); // general_bindings.dart ile aynı
  }

  tearDown(() => Get.deleteAll(force: true));

  testWidgets('Obx içinden okunan sepet bir kez istenir ve ekrana yansır', (tester) async {
    await start(guest: false);
    await tester.pumpWidget(MaterialApp(
      home: Obx(() => Text('sepet ${CartController.instance.noOfCartItems.value}')),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('sepet 3'), findsOneWidget);
    expect(server.reads, 1);
  });

  testWidgets('sonraki erişimler sepeti yeniden okumaz', (tester) async {
    await start(guest: false);
    final cart = CartController.instance;
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      expect(CartController.instance, same(cart));
    }
    await tester.pump();
    expect(server.reads, 1);
    await cart.refreshFromBackend();
    expect(server.reads, 2);
  });

  // Giriş, çıkış ve siparişten ana sayfaya dönüş `Get.offAll` ile olur; GetX o
  // sırada eski denetleyicinin yerine yenisini kapatır.
  testWidgets('sayfalar değiştikten sonra da ön plana dönüş ekrandaki sepeti tazeler', (tester) async {
    await start(guest: false);
    Widget page() => Obx(() => Text('sepet ${CartController.instance.noOfCartItems.value}'));
    await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
    for (var i = 0; i < 2; i++) {
      Get.offAll(page, routeName: '/ana-$i');
      await tester.pumpAndSettle();
    }
    expect(find.text('sepet 3'), findsOneWidget);

    server.quantity = 7; // web sitesinden eklendi
    final before = server.reads;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('sepet 7'), findsOneWidget);
    expect(server.reads, before + 1);
  });

  testWidgets('misafirin sepeti istenmez', (tester) async {
    await start(guest: true);
    CartController.instance;
    await tester.pump();
    expect(server.reads, 0);
  });
}
