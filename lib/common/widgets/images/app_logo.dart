import 'package:flutter/material.dart';

import '../../../utils/constants/image_strings.dart';
import '../../../utils/helpers/helper_functions.dart';

/// SIEGER KUNSTSTOFF logosu. Harfler açık temada siyah, koyu temada beyaz;
/// zemini saydamdır, kutu içinde durmaz.
class TAppLogo extends StatelessWidget {
  const TAppLogo({super.key, this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      THelperFunctions.isDarkMode(context) ? TImages.appLogoOnDark : TImages.appLogo,
      width: width,
      height: height,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      semanticLabel: 'Sieger Kunststoff',
    );
  }
}
