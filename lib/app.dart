import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import 'bindings/general_bindings.dart';
import 'common/widgets/images/app_logo.dart';
import 'routes/app_routes.dart';
import 'utils/constants/colors.dart';
import 'utils/constants/sizes.dart';
import 'utils/constants/text_strings.dart';
import 'utils/helpers/helper_functions.dart';
import 'utils/theme/theme.dart';
import 'features/personalization/controllers/language_controller.dart';
import 'features/personalization/controllers/theme_controller.dart';
import 'localization/languages.dart';

/// Uygulamanın kökü: tema, rotalar, diller ve genel bağlamalar burada kurulur.
///
/// `GetMaterialApp` kullanılıyor çünkü mimarinin tamamı GetX üzerine oturuyor
/// (rota, bağlama, çeviri, snackbar hepsi Get üzerinden çalışıyor).
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    // Başlangıç dili: kullanıcının kayıtlı seçimi (bkz. `LanguageController`).
    final langController = Get.find<LanguageController>();
    return GetMaterialApp(
      title: TTexts.appName,
      locale: langController.localeFor(langController.selectedLocale.value.languageCode),
      // 🔴 `Languages` şu an İSKELET (sözlükler FAZ 11'de geliyor); sözlük
      // yokken `.tr` anahtarın kendisini döndürür. FAZ 11'in burayı
      // değiştirmesine gerek yok, yalnız `_builders` haritasını dolduracak.
      translations: Languages(),
      fallbackLocale: const Locale('en', 'US'),
      theme: TAppTheme.lightTheme,
      // Varsayılan sistem teması; kullanıcının seçimi varsa o (`ThemeController`).
      themeMode: ThemeController.savedMode(),
      darkTheme: TAppTheme.darkTheme,
      debugShowCheckedModeBanner: false,
      initialBinding: GeneralBindings(),
      localizationsDelegates: const [
        quill.FlutterQuillLocalizations.delegate,
      ],
      getPages: AppRoutes.pages,

      home: const LaunchPlaceholder(),
    );
  }
}

/// `AuthenticationRepository` hangi ekrana gidileceğine karar verene kadar
/// duran yer tutucu. Logo telefonun kendi açılış görseliyle aynı yerde, aynı
/// boyda ve aynı zeminde: geçişte ne zıplar ne parlar.
class LaunchPlaceholder extends StatelessWidget {
  const LaunchPlaceholder({super.key});

  /// `splash.yaml` görselinin ekrandaki genişliği (848 px, 4x).
  static const double logoWidth = 212;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: THelperFunctions.isDarkMode(context) ? TColors.dark : TColors.white,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Alttaki göstergenin payı; logo ekranın tam ortasında kalsın.
            SizedBox(height: TSizes.xl + TSizes.iconMd),
            TAppLogo(width: logoWidth),
            SizedBox(height: TSizes.xl),
            SizedBox(
              width: TSizes.iconMd,
              height: TSizes.iconMd,
              child: CircularProgressIndicator(color: TColors.primary, strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
