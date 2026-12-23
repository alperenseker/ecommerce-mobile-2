import 'package:flutter/material.dart';
import '../../../../../utils/constants/colors.dart';
import '../../../../utils/constants/sizes.dart';
import '../../../../utils/helpers/helper_functions.dart';

/// Köşeleri yuvarlatılmış genel kap.
///
/// Kart, rozet ve geri düğmesi gibi çok yerde tekrar eden `Container`
/// süslemesini tek yerde topluyor; TASARIM.md §6'nın "gölgesiz, 1px çizgili"
/// kuralı buradan geçen her kutuya uygulanabiliyor.
class TRoundedContainer extends StatelessWidget {
  /// Create a rounded container with customizable properties.
  ///
  /// Parameters:
  ///   - width: The width of the container.
  ///   - height: The height of the container.
  ///   - radius: The border radius for the rounded corners.
  ///   - padding: The padding inside the container.
  ///   - margin: The margin around the container.
  ///   - child: The widget to be placed inside the container.
  ///   - backgroundColor: The background color of the container.
  ///   - borderColor: The color of the container's border. Verilmezse temaya uyar.
  ///   - showBorder: A flag to determine if the container should have a border.
  const TRoundedContainer({
    super.key,
    this.child,
    this.width,
    this.height,
    this.margin,
    this.showBorder = false,
    this.padding = const EdgeInsets.all(TSizes.md),
    this.borderColor,
    this.radius = TSizes.cardRadiusLg,
    this.backgroundColor = TColors.white,
  });

  final double? width;
  final double? height;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsets? margin;
  final Widget? child;
  final Color backgroundColor;
  final Color? borderColor;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final line =
        borderColor ?? (THelperFunctions.isDarkMode(context) ? TColors.darkBorder : TColors.borderPrimary);
    return Container(
      width: width,
      height: height,
      padding: padding,
      margin: margin,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        border: showBorder ? Border.all(color: line) : null,
      ),
      child: child,
    );
  }
}
