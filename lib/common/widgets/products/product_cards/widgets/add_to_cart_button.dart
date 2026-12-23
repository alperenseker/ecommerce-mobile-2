/// Ürün kartının "sepete ekle" düğmesi.
///
/// TASARIM.md §6: **sakin** düğme — beyaz zemin + `borderPrimary` çerçeve,
/// basılınca indigo. Bir ızgarada 10 dolu indigo düğme ekranı bağırtıyor
/// (web'de de aynı gerekçeyle `btn--ghost` kullanılıyor).
///
/// Kural [CartController.isProductOrderable]'da: eklenemeyen üründe düğme aynı
/// yazıyla soluk ve **kapalı** durur; stok hiçbir yerde yazılmaz (FAZ 48).
///
/// Ürün sepetteyse düğme yerine **miktar adımlayıcısı** çizilir (referanstaki
/// davranış): kullanıcı ızgaradan çıkmadan adet artırıp azaltabilsin.
/// Miktar değişimi iyimserdir; sunucu hatasında `CartController` geri alır.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../../data/repositories/authentication/authentication_repository.dart';
import '../../../../../features/shop/controllers/product/cart_controller.dart';
import '../../../../../features/shop/models/product_model.dart';
import '../../../../../utils/constants/colors.dart';
import '../../../../../utils/constants/sizes.dart';
import '../../../../../utils/helpers/helper_functions.dart';
import '../../cart/add_remove_cart_button.dart';

class ProductCardAddToCartButton extends StatelessWidget {
  const ProductCardAddToCartButton({super.key, required this.product, this.compact = false});

  final ProductModel product;

  /// Yatay kartta daha kısa düğme.
  final bool compact;

  /// Düğme ve adımlayıcı AYNI yükseklikte: ürün sepete girdiğinde kartın
  /// dibi zıplamasın, ızgaradaki kartlar aynı hizada kalsın.
  double get _height => compact ? 30 : 36;

  @override
  Widget build(BuildContext context) {
    final dark = THelperFunctions.isDarkMode(context);
    final cartController = CartController.instance;

    return Obx(() {
      // Sepetteki adet 0'dan büyükse düğme yerine adımlayıcı çizilir.
      final quantity = cartController.getProductQuantityInCart(product.id);
      if (quantity > 0) {
        return SizedBox(
          width: double.infinity,
          height: _height,
          child: Center(
            // 🔴 Ölçüler büyütüldü: düğmeler 28x28 ve ikonlar **8px**
            // (`TSizes.sm`) idi — artı/eksi işaretleri okunmuyor, dokunma
            // hedefi parmağın altında kayboluyordu. Adımlayıcı artık "sepete
            // ekle" düğmesiyle aynı yükseklikte, ikonlar iki katı.
            child: TProductQuantityWithAddRemoveButton(
              width: compact ? 28 : 32,
              height: compact ? 28 : 32,
              iconSize: compact ? 14 : 16,
              dense: true,
              quantity: quantity,
              add: () => cartController.addOneToCart(cartController.convertToCartItem(product, 1)),
              remove: () => cartController.removeOneFromCart(cartController.convertToCartItem(product, 1)),
            ),
          ),
        );
      }
      return _button(context, dark, cartController);
    });
  }

  Widget _button(BuildContext context, bool dark, CartController cartController) {
    final orderable = cartController.isProductOrderable(product);

    return SizedBox(
      width: double.infinity,
      height: _height,
      child: OutlinedButton(
        onPressed: orderable ? () => _addToCart() : null,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: dark ? TColors.darkSurface : TColors.white,
          foregroundColor: TColors.primaryInk(context),
          disabledForegroundColor: TColors.darkGrey,
          side: BorderSide(
            color: orderable
                ? (dark ? TColors.darkBorder : TColors.borderPrimary)
                : (dark ? TColors.darkBorder : TColors.borderSecondary),
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TSizes.buttonRadius)),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Iconsax.shopping_bag, size: 14),
            const SizedBox(width: TSizes.xs),
            Flexible(
              child: Text(
                cartController.cartButtonText(product),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge!.apply(
                      color: orderable ? TColors.primaryInk(context) : TColors.darkGrey,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Sepete ekleme.
  void _addToCart() {
    final authRepo = AuthenticationRepository.instance;
    if (authRepo.isGuestUser) {
      // Girişsiz kullanıcıya sepet gösterilmez (TASARIM.md / KURALLAR).
      authRepo.showSignInRequiredPopup();
      return;
    }

    final cartController = CartController.instance;
    final cartItem = cartController.convertToCartItem(product, 1);
    cartController.addOneToCart(cartItem);
  }
}
