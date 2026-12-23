/// Görünüm seçici: sistem · açık · koyu.
///
/// Ayrı bir ekran değil **açılır levha**: yalnız üç seçenek var ve seçim anında
/// uygulanıyor. Levha seçimden sonra açık kalıyor ki sonuç arkada görülsün;
/// kendisi de yeni temayla yeniden boyanıyor.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../../utils/constants/colors.dart';
import '../../../../../utils/constants/sizes.dart';
import '../../../../../utils/constants/text_strings.dart';
import '../../../../../utils/helpers/helper_functions.dart';
import '../../../controllers/theme_controller.dart';

class TThemePicker extends StatelessWidget {
  const TThemePicker({super.key});

  /// Levhayı açar.
  ///
  /// 🔴 Çağıranın bağlamı değil kökün bağlamı kullanılıyor: yan menü levhadan
  /// önce kapanıyor ve kapanan menünün bağlamıyla levha açılamıyor.
  static void show() {
    showModalBottomSheet<void>(
      context: Get.context!,
      useSafeArea: true,
      barrierColor: TColors.black.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(TSizes.cardRadiusLg)),
      ),
      builder: (_) => const TThemePicker(),
    );
  }

  static const _options = [
    (ThemeMode.system, Iconsax.mobile),
    (ThemeMode.light, Iconsax.sun_1),
    (ThemeMode.dark, Iconsax.moon),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TSizes.defaultSpace),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(TSizes.defaultSpace, 0, TSizes.defaultSpace, TSizes.sm),
              child: Text(TTexts.theme.tr, style: Theme.of(context).textTheme.headlineSmall),
            ),
            for (final (mode, icon) in _options) _ThemeRow(mode: mode, icon: icon),
          ],
        ),
      ),
    );
  }
}

/// Tek seçenek: ikon + ad + seçim işareti (dil ekranındaki satırla aynı dil).
class _ThemeRow extends StatelessWidget {
  const _ThemeRow({required this.mode, required this.icon});

  final ThemeMode mode;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final controller = ThemeController.instance;
    final dark = THelperFunctions.isDarkMode(context);

    return Obx(() {
      final selected = controller.themeMode.value == mode;

      return Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => controller.setThemeMode(mode),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: TSizes.defaultSpace, vertical: TSizes.sm + 4),
            child: Row(
              children: [
                Icon(icon, size: 22, color: TColors.primaryInk(context)),
                const SizedBox(width: TSizes.md),
                Expanded(
                  child: Text(
                    ThemeController.labelKey(mode).tr,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyLarge!.apply(fontWeightDelta: selected ? 1 : 0),
                  ),
                ),
                Container(
                  height: 22,
                  width: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? TColors.primary : Colors.transparent,
                    border: Border.all(
                      color: selected
                          ? TColors.primary
                          : (dark ? TColors.darkGrey : TColors.borderPrimary),
                      width: 2,
                    ),
                  ),
                  child: selected ? const Icon(Icons.check, color: TColors.white, size: 14) : null,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
