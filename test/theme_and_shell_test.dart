// Görünüm seçimi (sistem · açık · koyu), koyu paletin okunurluğu, alt çubuğun
// yeri ve API adresi. Ağa çıkmaz.
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:get_storage/get_storage.dart';
import 'package:iconsax/iconsax.dart';
import 'package:sieger/app.dart';
import 'package:sieger/common/widgets/custom_shapes/containers/rounded_container.dart';
import 'package:sieger/common/widgets/images/app_logo.dart';
import 'package:sieger/common/widgets/list_tiles/settings_group.dart';
import 'package:sieger/data/repositories/authentication/authentication_repository.dart';
import 'package:sieger/data/repositories/settings/api_settings_repository.dart';
import 'package:sieger/data/repositories/user/api_user_repository.dart';
import 'package:sieger/data/services/epay/epay_service.dart';
import 'package:sieger/features/personalization/controllers/settings_controller.dart';
import 'package:sieger/features/personalization/controllers/theme_controller.dart';
import 'package:sieger/features/personalization/controllers/user_controller.dart';
import 'package:sieger/features/personalization/screens/setting/widgets/theme_picker.dart';
import 'package:sieger/home_menu.dart';
import 'package:sieger/utils/constants/colors.dart';
import 'package:sieger/utils/constants/image_strings.dart';
import 'package:sieger/utils/constants/text_strings.dart';
import 'package:sieger/utils/http/dio_client.dart';
import 'package:sieger/utils/theme/theme.dart';

/// Depo. Alan değil getter: `setUpAll` sahte klasörü kurmadan açılmasın.
GetStorage get box => GetStorage();

/// Açılış yönlendirmesi yapmayan oturum deposu (misafir).
class _OfflineAuthRepository extends AuthenticationRepository {
  @override
  void onReady() {}
}

/// WCAG kontrast oranı.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Future<void> _mount(WidgetTester tester) async {
  Get.reset();
  Get.put(ThemeController(), permanent: true);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: TAppTheme.lightTheme,
      darkTheme: TAppTheme.darkTheme,
      themeMode: ThemeController.savedMode(),
      home: const Scaffold(body: Text('gövde')),
    ),
  );
  await tester.pumpAndSettle();
}

Brightness _bodyBrightness(WidgetTester tester) =>
    Theme.of(tester.element(find.text('gövde'))).brightness;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.createTempSync('tema').path,
    );
    await GetStorage.init();
  });

  setUp(() async {
    Get.reset();
    await box.erase();
  });

  group('görünüm tercihi', () {
    test('hiç seçilmemişse sistem; tanınmayan değer de sisteme düşer', () async {
      expect(ThemeController.savedMode(), ThemeMode.system);
      await box.write('themeMode', 'mor');
      expect(ThemeController.savedMode(), ThemeMode.system);
    });

    test('kayıtlı seçim açılışta okunur', () async {
      await box.write('themeMode', 'dark');
      expect(ThemeController.savedMode(), ThemeMode.dark);
      expect(Get.put(ThemeController()).themeMode.value, ThemeMode.dark);
      await box.write('themeMode', 'light');
      expect(ThemeController.savedMode(), ThemeMode.light);
    });

    testWidgets('sistem modunda telefonun teması izlenir', (tester) async {
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _mount(tester);
      expect(_bodyBrightness(tester), Brightness.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(_bodyBrightness(tester), Brightness.light);
    });

    testWidgets('levhadan seçim anında uygulanır, kaydedilir ve sistemi ezer', (tester) async {
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _mount(tester);

      TThemePicker.show();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check), findsOneWidget); // yalnız "sistem" işaretli

      await tester.tap(find.text(TTexts.themeLight));
      await tester.pumpAndSettle();
      expect(_bodyBrightness(tester), Brightness.light);
      expect(box.read('themeMode'), 'light');

      // Levha açık kaldı ve kendisi de yeni temaya geçti.
      final sheet = tester.widget<Material>(
        find.ancestor(of: find.byType(TThemePicker), matching: find.byType(Material)).first,
      );
      expect(sheet.color, TColors.white);

      await tester.tap(find.text(TTexts.themeSystem));
      await tester.pumpAndSettle();
      expect(_bodyBrightness(tester), Brightness.dark);
      expect(box.read('themeMode'), 'system');
    });
  });

  group('koyu palet', () {
    test('zemin eskisinden açık, katmanlar birbirinden ayrılıyor', () {
      expect(TColors.dark.computeLuminance(), greaterThan(const Color(0xFF14161B).computeLuminance()));
      expect(TColors.darkSurface.computeLuminance(), greaterThan(TColors.dark.computeLuminance()));
      expect(TColors.darkBorder.computeLuminance(), greaterThan(TColors.darkSurface.computeLuminance()));
    });

    test('yazılar ve indigo ikonlar koyu kapta okunuyor', () {
      for (final background in [TColors.dark, TColors.darkSurface]) {
        expect(_contrast(TColors.light, background), greaterThan(7));
        expect(_contrast(TColors.darkGrey, background), greaterThan(4.5));
        expect(_contrast(TColors.primaryOnDark, background), greaterThan(4.5));
      }
      expect(_contrast(TColors.primaryOnDark, TColors.darkAccent), greaterThan(4.5));
    });

    test('boş onay kutusunun çerçevesi koyu zeminlerde seçiliyor', () {
      final side = TAppTheme.darkTheme.checkboxTheme.side!.color;
      // Kartların zemini: sayfa renginin üstünde yarı saydam `darkContainer`.
      final card = Color.alphaBlend(TColors.darkContainer, TColors.dark);
      for (final ground in [TColors.dark, TColors.darkSurface, card]) {
        expect(_contrast(side, ground), greaterThan(3));
      }
    });

    test('açık temanın renkleri değişmedi', () {
      expect(TColors.textPrimary, const Color(0xFF14161B));
      expect(TAppTheme.lightTheme.scaffoldBackgroundColor, const Color(0xFFF5F6F8));
    });

    testWidgets('yazı renkleri temaya göre seçiliyor; açık temada eskisiyle aynı', (tester) async {
      for (final (theme, primary, secondary) in [
        (TAppTheme.lightTheme, TColors.primary, TColors.textSecondary),
        (TAppTheme.darkTheme, TColors.primaryOnDark, TColors.darkGrey),
      ]) {
        late BuildContext context;
        await tester.pumpWidget(
          Theme(data: theme, child: Builder(builder: (c) => (context = c, const SizedBox()).$2)),
        );
        expect(TColors.primaryInk(context), primary);
        expect(TColors.secondaryInk(context), secondary);
      }
    });
  });

  group('temaya uyan parçalar', () {
    Future<void> show(WidgetTester tester, ThemeData theme, Widget child) =>
        tester.pumpWidget(MaterialApp(key: UniqueKey(), theme: theme, home: Scaffold(body: child)));

    testWidgets('çerçeve rengi verilmeyen kutu temanın çizgisini alır', (tester) async {
      for (final (theme, line) in [
        (TAppTheme.lightTheme, TColors.borderPrimary),
        (TAppTheme.darkTheme, TColors.darkBorder),
      ]) {
        await show(tester, theme, const TRoundedContainer(showBorder: true, child: Text('kutu')));
        final box = tester.widget<Container>(
          find.descendant(of: find.byType(TRoundedContainer), matching: find.byType(Container)),
        );
        expect(((box.decoration! as BoxDecoration).border! as Border).top.color, line);
      }
    });

    testWidgets('seçili çipin yazısı iki temada da beyaz', (tester) async {
      for (final (theme, idle) in [
        (TAppTheme.lightTheme, TColors.textPrimary),
        (TAppTheme.darkTheme, TColors.white),
      ]) {
        await show(
          tester,
          theme,
          const Row(
            children: [
              ChoiceChip(label: Text('KZT'), selected: true),
              ChoiceChip(label: Text('USD'), selected: false),
            ],
          ),
        );
        Color? ink(String label) =>
            DefaultTextStyle.of(tester.element(find.text(label))).style.color;
        expect(ink('KZT'), TColors.white);
        expect(ink('USD'), idle);
      }
    });

    testWidgets('değerli ayar satırının oku öbür satırlarınkiyle hizalı', (tester) async {
      Get.put<AuthenticationRepository>(_OfflineAuthRepository());
      await show(
        tester,
        TAppTheme.lightTheme,
        const Column(
          children: [
            TSettingsRow(icon: Iconsax.global, title: 'Diller'),
            TSettingsRow(icon: Iconsax.brush_2, title: 'Tema', value: 'Koyu'),
          ],
        ),
      );
      final arrows = find.byIcon(Iconsax.arrow_right_3);
      expect(arrows, findsNWidgets(2));
      expect(tester.getRect(arrows.at(1)).right, tester.getRect(arrows.at(0)).right);
      expect(tester.getRect(find.text('Koyu')).right, lessThan(tester.getRect(arrows.at(1)).left));
    });
  });

  group('logo', () {
    String asset(WidgetTester tester) =>
        ((tester.widget<Image>(find.byType(Image)).image) as AssetImage).assetName;

    testWidgets('temaya göre siyah ya da beyaz harfli; açılışta tam ortada', (tester) async {
      for (final (theme, logo, ground) in [
        (TAppTheme.lightTheme, TImages.appLogo, TColors.white),
        (TAppTheme.darkTheme, TImages.appLogoOnDark, TColors.dark),
      ]) {
        await tester.pumpWidget(
          MaterialApp(key: ValueKey(logo), theme: theme, home: const LaunchPlaceholder()),
        );
        await tester.runAsync(
          () => precacheImage(AssetImage(logo), tester.element(find.byType(TAppLogo))),
        );
        await tester.pump();

        expect(asset(tester), logo);
        expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, ground);
        // Telefonun kendi açılış görseli de ortada ve bu boyda.
        final box = tester.getRect(find.byType(TAppLogo));
        expect(box.center, tester.getCenter(find.byType(Scaffold)));
        expect(box.size, const Size(LaunchPlaceholder.logoWidth, 90));
      }
    });
  });

  group('alt çubuğun ekranın dibine uzaklığı', () {
    double gap(double inset, TargetPlatform platform) =>
        HomeMenu.barBottomGap(safeInset: inset, platform: platform);

    test('iPhone: güvenli alanın içine iner ama ana ekran çizgisine değmez', () {
      expect(gap(34, TargetPlatform.iOS), 22); // eskiden 54
      expect(gap(34, TargetPlatform.iOS), greaterThan(13));
      expect(gap(0, TargetPlatform.iOS), 12); // düğmeli iPhone
    });

    test('Android: sistem düğmelerinin alanına girilmez', () {
      expect(gap(0, TargetPlatform.android), 12);
      expect(gap(48, TargetPlatform.android), 60);
    });
  });

  // Sırası önemli: aşağıdaki gruptaki testler gerçek oturum deposunu kuruyor,
  // onun açılış yönlendirmesi sonraki ilk karede çalışıyor.
  group('misafir açılışı', () {
    late List<String> sent;

    /// Ağın yerine geçer: gidilen yolları yazar, yalnız `settings`i yanıtlar.
    void fakeNetwork() {
      sent = [];
      final fake = InterceptorsWrapper(
        onRequest: (options, handler) {
          sent.add(options.path);
          if (options.path != 'settings') {
            return handler.reject(DioException(requestOptions: options));
          }
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'Success': true,
              'Data': {'taxRate': 0.12},
            },
          ));
        },
      );
      THttpClient.dio.interceptors.insert(0, fake);
      addTearDown(() => THttpClient.dio.interceptors.remove(fake));
    }

    testWidgets('misafir profil ve ayar istemez, hata bildirimi görmez', (tester) async {
      fakeNetwork();
      await _mount(tester);
      Get.put<AuthenticationRepository>(_OfflineAuthRepository());
      Get.put(ApiSettingsRepository());
      Get.put(SettingsController());
      Get.put(ApiUserRepository());
      final user = Get.put(UserController());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(sent, isEmpty);
      expect(Get.isSnackbarOpen, isFalse);
      expect(user.profileLoading.value, isFalse);
    });

    testWidgets('giriş yapılınca ayarlar çekilir', (tester) async {
      fakeNetwork();
      await _mount(tester);
      final auth = Get.put<AuthenticationRepository>(_OfflineAuthRepository());
      Get.put(ApiSettingsRepository());
      final settings = Get.put(SettingsController());
      expect(settings.settings.value.taxRate, 0);

      auth.isCustomAuthUser.value = true;
      auth.customAuthToken.value = 'jeton';
      await tester.runAsync(settings.fetchSettingDetails);

      expect(sent, ['settings']);
      expect(settings.settings.value.taxRate, 0.12);
      expect(settings.loading.value, isFalse);
    });
  });

  group('API adresi', () {
    test("istemci ve banka bildirimi ecommerce2'nin API'sine gidiyor", () {
      expect(THttpClient.baseUrl, 'https://ecom.aycom.kz:5006/ecommerce2/api/');
      expect(
        TEpayService.postLink,
        'https://ecom.aycom.kz:5006/ecommerce2/api/payments/epay-postlink',
      );
    });

    test('başka sunucudan kalan oturum düşer; dil ve tema kalır', () async {
      await box.write('customAuthToken', 'eski-jeton');
      await box.write('customUserId', 'user_1');
      await box.write('isCustomAuthUser', true);
      await box.write('isGuestMode', false);
      await box.write('userData', {'userId': 'user_1'});
      await box.write('language', 'tr');
      await box.write('themeMode', 'dark');

      final auth = Get.put(AuthenticationRepository());
      expect(box.read('customAuthToken'), isNull);
      expect(box.read('customUserId'), isNull);
      expect(box.read('isCustomAuthUser'), isNull);
      expect(box.read('userData'), isNull);
      expect(auth.isGuestUser, isTrue);
      expect(box.read('language'), 'tr');
      expect(box.read('themeMode'), 'dark');
    });

    test('aynı sunucunun oturumuna dokunulmaz', () async {
      Get.put(AuthenticationRepository()); // adresi kaydeder
      await box.write('customAuthToken', 'jeton');
      await box.write('isGuestMode', false);
      Get.reset();

      final auth = Get.put(AuthenticationRepository());
      expect(box.read('customAuthToken'), 'jeton');
      expect(auth.isGuestUser, isFalse);
    });
  });
}
