/// Görünüm tercihi: **sistem · açık · koyu**.
///
/// Varsayılan sistemdir: uygulama telefonun temasıyla açılır ve telefon tema
/// değiştirince o da değişir. Kullanıcı açığı ya da koyuyu seçerse tercih
/// `GetStorage`'a **`'themeMode'`** anahtarıyla yazılır, sonraki açılışta ilk
/// kareden itibaren uygulanır.
///
/// 🔴 Değer `ThemeMode`'un sıra numarasıyla değil **adıyla** saklanıyor: enum'un
/// sırası ileride değişirse kimsenin kayıtlı tercihi sessizce kaymasın.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../utils/constants/text_strings.dart';

class ThemeController extends GetxController {
  static ThemeController get instance => Get.find();

  static const _storageKey = 'themeMode';
  final _box = GetStorage();

  final themeMode = ThemeMode.system.obs;

  @override
  void onInit() {
    super.onInit();
    themeMode.value = savedMode();
  }

  /// Kayıtlı tercih. Statik, çünkü `GetMaterialApp` ilk karede bunu okuyor —
  /// tercih denetleyiciden gelseydi uygulama bir an yanlış temayla açılırdı.
  static ThemeMode savedMode() => _decode(GetStorage().read<String>(_storageKey));

  /// Temayı değiştirir, kaydeder ve uygulamayı yeniden başlatmadan uygular.
  void setThemeMode(ThemeMode mode) {
    if (themeMode.value == mode) return;
    themeMode.value = mode;
    _box.write(_storageKey, mode.name);
    Get.changeThemeMode(mode);
  }

  /// [mode]'un ekranda görünen adı (çeviri anahtarı).
  static String labelKey(ThemeMode mode) => switch (mode) {
    ThemeMode.system => TTexts.themeSystem,
    ThemeMode.light => TTexts.themeLight,
    ThemeMode.dark => TTexts.themeDark,
  };

  /// Tanınmayan ya da hiç yazılmamış değer sistem temasına düşer.
  static ThemeMode _decode(String? value) =>
      ThemeMode.values.firstWhere((mode) => mode.name == value, orElse: () => ThemeMode.system);
}
