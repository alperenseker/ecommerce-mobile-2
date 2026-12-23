/// FAZ 49 — açık toplu satış grubundaki bir ürün: bilgisi, adedi, tutarı ve
/// yalnız bu ürünü sepete ekleyen düğme.
///
/// Şu an eklenemeyen ürün soluk durur; stok hiçbir yerde yazılmaz (FAZ 48).
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../../common/widgets/images/t_rounded_image.dart';
import '../../../../../common/widgets/products/cart/add_remove_cart_button.dart';
import '../../../../../common/widgets/texts/t_product_price_text.dart';
import '../../../../../utils/constants/colors.dart';
import '../../../../../utils/constants/sizes.dart';
import '../../../../../utils/constants/text_strings.dart';
import '../../../../../utils/formatters/formatter.dart';
import '../../../../../utils/helpers/helper_functions.dart';
import '../../../controllers/bulk_sale_controller.dart';
import '../../../models/bulk_sale_model.dart';
import '../../product_detail/product_detail.dart';

class TBulkSaleItem extends StatelessWidget {
  const TBulkSaleItem({super.key, required this.group, required this.row});

  final BulkSaleGroupModel group;
  final BulkSaleRow row;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(TSizes.sm + TSizes.xs),
      child: Column(
        spacing: TSizes.sm + TSizes.xs,
        children: [
          Opacity(opacity: row.addable ? 1 : 0.45, child: _ProductInfo(row: row)),
          _BuyLine(group: group, row: row),
        ],
      ),
    );
  }
}

class _ProductInfo extends StatelessWidget {
  const _ProductInfo({required this.row});

  final BulkSaleRow row;

  @override
  Widget build(BuildContext context) {
    final product = row.product;
    final theme = Theme.of(context).textTheme;
    final dark = THelperFunctions.isDarkMode(context);
    final about = _aboutText(row.item);
    final rule = row.valid
        ? BulkSaleController.rulesText(row, withMax: row.capped)
        : BulkSaleController.wrongQuantityText(row);
    void openDetails() => Get.to(() => ProductDetailScreen(product: product));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TRoundedImage(
          imageUrl: product.thumbnail,
          isNetworkImage: true,
          width: 64,
          height: 64,
          backgroundColor: dark ? TColors.darkBorder : TColors.lightContainer,
          memCacheWidth: (64 * MediaQuery.devicePixelRatioOf(context)).round(),
          onPressed: openDetails,
        ),
        const SizedBox(width: TSizes.sm + TSizes.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(onTap: openDetails, child: Text(product.title, style: theme.bodyLarge)),
              if ((product.sku ?? '').isNotEmpty)
                Text('${TTexts.sku.tr}: ${product.sku}', style: theme.labelMedium),
              if (about.isNotEmpty)
                Text(about, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.labelMedium),
              const SizedBox(height: 2),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: TSizes.xs + 2,
                children: [
                  TProductPriceText(
                    currencySign: '',
                    price: TFormatter.formatCurrency(product.price),
                    priceHidden: product.isPriceHidden,
                  ),
                  if (row.priced && row.item.salesUnitName.isNotEmpty)
                    Text('/ ${row.item.salesUnitName}', style: theme.labelMedium),
                  if (product.hasDiscount)
                    Text(
                      TFormatter.formatCurrency(product.oldPrice!),
                      style: theme.labelMedium!.apply(decoration: TextDecoration.lineThrough),
                    ),
                ],
              ),
              if (rule.isNotEmpty)
                Text(rule, style: row.valid ? theme.labelMedium : theme.labelLarge!.apply(color: TColors.error)),
            ],
          ),
        ),
      ],
    );
  }

  /// Düz yazı açıklama. Kısa açıklama çoğu üründe adın aynısı; o zaman uzun
  /// açıklama gösterilir.
  static String _aboutText(BulkSaleItemModel item) {
    String plain(String? text) => parseDescription(text)
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final name = plain(item.product.title).toLowerCase();
    return [item.shortDescription, item.product.description]
        .map(plain)
        .firstWhere((text) => text.isNotEmpty && text.toLowerCase() != name, orElse: () => '');
  }
}

class _BuyLine extends StatelessWidget {
  const _BuyLine({required this.group, required this.row});

  final BulkSaleGroupModel group;
  final BulkSaleRow row;

  @override
  Widget build(BuildContext context) {
    final controller = BulkSaleController.instance;
    final product = row.product;
    final dark = THelperFunctions.isDarkMode(context);
    final offBackground = dark ? TColors.darkBorder : TColors.buttonDisabled;
    final offForeground = dark ? TColors.darkGrey : TColors.white;
    void step(int direction) => controller.setQuantity(group, product, row.stepped(direction));

    return Row(
      children: [
        TProductQuantityWithAddRemoveButton(
          iconSize: 16,
          quantity: row.quantity,
          add: row.canIncrease ? () => step(1) : null,
          remove: row.canDecrease ? () => step(-1) : null,
          onQuantitySet: row.addable ? (quantity) => controller.setQuantity(group, product, quantity) : null,
          addBackgroundColor: row.canIncrease ? TColors.primary : offBackground,
          addForegroundColor: row.canIncrease ? TColors.white : offForeground,
          removeBackgroundColor: row.canDecrease ? TColors.primary : offBackground,
          removeForegroundColor: row.canDecrease ? TColors.white : offForeground,
        ),
        const SizedBox(width: TSizes.sm),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              row.priced && row.valid && row.selected ? TFormatter.formatCurrency(row.total) : '—',
              style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: TSizes.sm + TSizes.xs),

        /// Karttaki "sepete ekle" gibi sakin düğme, yalnız simge.
        Obx(() {
          final adding = controller.isAdding(group, product);
          final enabled = row.selected && !adding;
          return IconButton(
            tooltip: '${TTexts.addToBag.tr}: ${product.title}',
            onPressed: enabled ? () => controller.addOne(group, row) : null,
            style: IconButton.styleFrom(
              fixedSize: const Size(44, 40),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: dark ? TColors.darkSurface : TColors.white,
              foregroundColor: TColors.primaryInk(context),
              disabledForegroundColor: TColors.darkGrey,
              side: BorderSide(
                color: dark
                    ? TColors.darkBorder
                    : enabled
                        ? TColors.borderPrimary
                        : TColors.borderSecondary,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TSizes.buttonRadius)),
            ),
            icon: adding
                ? SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: TColors.primaryInk(context)),
                  )
                : const Icon(Iconsax.shopping_bag, size: 18),
          );
        }),
      ],
    );
  }
}
