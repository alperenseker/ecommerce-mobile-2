/// Ana sayfanın başlığı.
///
/// TASARIM.md §7: referanstaki koyu kavisli turuncu başlık kalktı; artık
/// **beyaz sade** başlık var. Solda kategori menüsünü (drawer) açan düğme ve
/// marka logosu, sağda destek · bildirim · profil üçlüsü (`TAppBarActions`).
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../../common/widgets/appbar/appbar.dart';
import '../../../../../home_menu.dart';
import '../../../../../common/widgets/appbar/appbar_actions.dart';
import '../../../../../common/widgets/images/app_logo.dart';
import '../../../../../utils/constants/colors.dart';
import '../../../../../utils/constants/sizes.dart';
import '../../../../../utils/constants/text_strings.dart';
import '../../../../../utils/helpers/helper_functions.dart';
import '../../../../personalization/controllers/settings_controller.dart';
import '../../../../personalization/controllers/user_controller.dart';

class THomeAppBar extends StatelessWidget {
  const THomeAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    // Bu iki controller'a başka ekranlar da bağlı; ana sayfa açılırken
    // kurulmaları yeterli (referanstaki davranış).
    Get.put(SettingsController());
    Get.put(UserController());
    final dark = THelperFunctions.isDarkMode(context);

    return TAppBar(
      // Başlık, altındaki slider + arama kabıyla aynı yüzey: koyu temada ayrı
      // tonda kalınca ekranın tepesinde siyah bir şerit gibi duruyordu.
      backgroundColor: dark ? TColors.darkSurface : TColors.white,
      titleSpacing: 0,
      title: Row(
        children: [
          // TAppBar'ın yatay dolgusunu geri alır; menü düğmesi ekran kenarına
          // yaslansın.
          Transform.translate(
            offset: const Offset(-TSizes.defaultSpace, 0),
            child: IconButton(
              icon: Icon(Icons.menu, color: dark ? TColors.light : TColors.iconPrimaryLight),
              tooltip: TTexts.categories.tr,
              onPressed: AppScreenController.instance.openMenu,
            ),
          ),
          const Flexible(child: TAppLogo(height: 34)),
        ],
      ),
      // Destek · bildirim · profil üçlüsü bütün sekmelerde ortak.
      actions: const [TAppBarActions()],
      showActions: true,
      showSkipButton: false,
    );
  }
}
