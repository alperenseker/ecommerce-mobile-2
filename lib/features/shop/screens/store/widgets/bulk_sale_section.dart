/// FAZ 49 — mağazada ürünlerin üstünde duran toplu satış grupları.
///
/// Kapalı grup içindekileri ve tutarını özetler; açılınca ürünler, adetler ve
/// sepete ekleme görünür.
///
/// Görünüm ürün kartıyla aynı dili konuşur (TASARIM.md §6): beyaz, 12px köşe,
/// 1px çerçeve, gölgesiz. Dolu indigo düğme grupta BİR tanedir: "hepsini sepete
/// ekle".
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../../common/widgets/images/t_rounded_image.dart';
import '../../../../../common/widgets/texts/section_heading.dart';
import '../../../../../home_menu.dart';
import '../../../../../utils/constants/colors.dart';
import '../../../../../utils/constants/sizes.dart';
import '../../../../../utils/constants/text_strings.dart';
import '../../../../../utils/formatters/formatter.dart';
import '../../../../../utils/helpers/helper_functions.dart';
import '../../../controllers/bulk_sale_controller.dart';
import '../../../models/bulk_sale_model.dart';
import 'bulk_sale_item.dart';

class TBulkSaleSection extends StatelessWidget {
  const TBulkSaleSection({super.key, required this.groups});

  /// Mağazanın arama / süzgecine uyan gruplar.
  final List<BulkSaleGroupModel> groups;

  @override
  Widget build(BuildContext context) {
    final controller = BulkSaleController.instance;

    return Obx(() {
      final shown = controller.showAll.value ? groups : groups.take(BulkSaleController.firstGroups).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TSectionHeading(title: TTexts.bulkSale.tr, showActionButton: false),
          for (final group in shown)
            Padding(
              key: ValueKey(group.id),
              padding: const EdgeInsets.only(top: TSizes.sm + TSizes.xs),
              child: _GroupCard(group: group),
            ),
          if (shown.length < groups.length)
            Padding(
              padding: const EdgeInsets.only(top: TSizes.sm + TSizes.xs),
              child: OutlinedButton(
                onPressed: () => controller.showAll.value = true,
                child: Text(TTexts.bulkShowAll.trParams({'count': '${groups.length}'})),
              ),
            ),
        ],
      );
    });
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final BulkSaleGroupModel group;

  @override
  Widget build(BuildContext context) {
    final controller = BulkSaleController.instance;
    final dark = THelperFunctions.isDarkMode(context);
    final borderColor = dark ? TColors.darkBorder : TColors.borderSecondary;

    return Obx(() {
      final open = controller.openGroups.contains(group.id);
      final summary = BulkSaleSummary(controller.rowsOf(group));
      final adding = controller.isAdding(group);
      final result = controller.results[group.id];

      return Material(
        color: dark ? TColors.darkSurface : TColors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: borderColor),
          borderRadius: BorderRadius.circular(TSizes.borderRadiusMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GroupHeader(group: group, summary: summary, open: open),
            if (open) ...[
              for (final row in summary.rows) ...[
                Divider(height: 1, color: borderColor),
                TBulkSaleItem(key: ValueKey(row.product.id), group: group, row: row),
              ],
              _GroupFooter(summary: summary, adding: adding, onAddAll: () => _addAll(context)),
              if (result != null) _AddResult(group: group, result: result),
            ],
          ],
        ),
      );
    });
  }

  /// Sonuç düğmenin altında belirir; ekranın dışında ya da yüzen alt çubuğun
  /// arkasında kalmasın diye kartın sonu görünür alana kaydırılır.
  Future<void> _addAll(BuildContext context) async {
    await BulkSaleController.instance.addAll(group);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final card = context.findRenderObject()!;
      final position = Scrollable.of(context).position;
      final end = RenderAbstractViewport.of(card).getOffsetToReveal(card, 1).offset +
          MediaQuery.paddingOf(context).bottom +
          TSizes.sm;
      if (end <= position.pixels) return;
      position.animateTo(
        min(end, position.maxScrollExtent),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }
}

/// Grubun adı ve özeti; tamamına dokununca açılır / kapanır.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group, required this.summary, required this.open});

  final BulkSaleGroupModel group;
  final BulkSaleSummary summary;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    void toggle() => BulkSaleController.instance.toggle(group);

    return InkWell(
      onTap: toggle,
      child: Padding(
        padding: const EdgeInsets.all(TSizes.sm + TSizes.xs),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Thumbnails(group: group),
                const SizedBox(width: TSizes.sm + TSizes.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.name, style: theme.titleMedium),
                      if (group.description.isNotEmpty)
                        Text(
                          group.description,
                          maxLines: open ? null : 2,
                          overflow: open ? null : TextOverflow.ellipsis,
                          style: theme.bodyMedium,
                        ),
                      // Açıkken içerik zaten aşağıda.
                      if (!open) ...[
                        const SizedBox(height: 2),
                        _Contents(rows: summary.rows),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: TSizes.sm + TSizes.xs),
            Row(
              children: [
                Expanded(
                  child: open
                      ? const SizedBox.shrink()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _totalText(summary),
                                style: theme.titleLarge!.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            Text(_countText(summary), style: theme.labelMedium),
                          ],
                        ),
                ),
                const SizedBox(width: TSizes.sm),
                OutlinedButton(
                  onPressed: toggle,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: TSizes.sm + TSizes.xs),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(open ? TTexts.bulkHide.tr : TTexts.bulkShow.tr, style: theme.labelLarge),
                      const SizedBox(width: TSizes.xs),
                      Icon(open ? Iconsax.arrow_up_2 : Iconsax.arrow_down_1, size: 14),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Gruptaki ilk dört ürünün görseli, tek karede.
class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.group});

  static const double _size = 64;

  final BulkSaleGroupModel group;

  @override
  Widget build(BuildContext context) {
    final dark = THelperFunctions.isDarkMode(context);
    final images = group.items.take(4).map((item) => item.product.thumbnail).toList();
    final cacheWidth = (_size * MediaQuery.devicePixelRatioOf(context)).round();

    return ClipRRect(
      borderRadius: BorderRadius.circular(TSizes.borderRadiusSm),
      child: SizedBox.square(
        dimension: _size,
        child: Column(
          spacing: 2,
          children: [
            for (final line in [images.take(2), images.skip(2)])
              if (line.isNotEmpty)
                Expanded(
                  child: Row(
                    spacing: 2,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final url in line)
                        Expanded(
                          child: TRoundedImage(
                            imageUrl: url,
                            isNetworkImage: true,
                            applyImageRadius: false,
                            borderRadius: 0,
                            fit: BoxFit.cover,
                            backgroundColor: dark ? TColors.darkBorder : TColors.lightContainer,
                            memCacheWidth: cacheWidth,
                          ),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// "10 × A · 2 × B" — şu an eklenemeyen ürün soluk yazılır.
class _Contents extends StatelessWidget {
  const _Contents({required this.rows});

  final List<BulkSaleRow> rows;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!;
    final listed = rows.where((row) => !row.addable || row.selected).toList();

    return Text.rich(
      TextSpan(
        style: style,
        children: [
          for (final (index, row) in listed.indexed) ...[
            if (index > 0) const TextSpan(text: ' · '),
            TextSpan(
              text: '${row.addable && row.valid ? row.quantity : row.wanted} × ${row.product.title}',
              style: row.addable ? null : TextStyle(color: style.color!.withValues(alpha: 0.55)),
            ),
          ],
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _GroupFooter extends StatelessWidget {
  const _GroupFooter({required this.summary, required this.adding, required this.onAddAll});

  final BulkSaleSummary summary;
  final bool adding;
  final VoidCallback onAddAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final dark = THelperFunctions.isDarkMode(context);
    final canAdd = summary.selected.isNotEmpty && !adding;
    final notes = [
      if (summary.priceHidden) TTexts.bulkSignInForPrices.tr,
      if (summary.hasUnpriced) TTexts.bulkUnpricedNote.tr,
      if (summary.hasUnavailable) TTexts.bulkUnavailableNote.tr,
    ];

    return Container(
      color: dark ? TColors.dark : TColors.lightContainer,
      padding: const EdgeInsets.all(TSizes.sm + TSizes.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TSizes.sm,
            children: [
              Text(
                '${TTexts.bulkTotal.tr}: ${_totalText(summary)}',
                style: theme.titleLarge!.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(_countText(summary), style: theme.labelMedium),
            ],
          ),
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.only(top: TSizes.xs),
              child: Text(note, style: theme.labelMedium),
            ),
          const SizedBox(height: TSizes.sm + TSizes.xs),
          ElevatedButton(
            onPressed: canAdd ? onAddAll : null,
            // Kapalı düğmede temanın indigo çerçevesi durmasın.
            style: canAdd ? null : ElevatedButton.styleFrom(side: BorderSide.none),
            child: Text(
              adding
                  ? TTexts.bulkAdding.tr
                  : summary.isPartial
                      ? TTexts.bulkAddSelected.tr
                      : TTexts.bulkAddAll.tr,
            ),
          ),
        ],
      ),
    );
  }
}

/// Toplu eklemenin sonucu: kaç ürün eklendi, hangileri neden eklenemedi.
class _AddResult extends StatelessWidget {
  const _AddResult({required this.group, required this.result});

  final BulkSaleGroupModel group;
  final BulkSaleAddResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final color = result.skipped.isEmpty ? TColors.success : TColors.warning;

    return Container(
      color: color.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(TSizes.sm + TSizes.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (result.addedCount > 0)
            Row(
              children: [
                Icon(Iconsax.tick_circle, size: 18, color: color),
                const SizedBox(width: TSizes.sm),
                Expanded(
                  child: Text(TTexts.bulkAdded.trParams({'count': '${result.addedCount}'}), style: theme.bodyLarge),
                ),
                TextButton(
                  onPressed: () => AppScreenController.instance.openCart(),
                  child: Text(TTexts.bulkViewCart.tr),
                ),
              ],
            ),
          if (result.skipped.isNotEmpty) ...[
            Text(TTexts.bulkSkipped.tr, style: theme.bodyLarge),
            for (final line in result.skipped)
              Padding(
                padding: const EdgeInsets.only(top: TSizes.xs),
                child: Text(
                  '• ${_nameOf(line)} — ${BulkSaleController.reasonText(line.reason) ?? line.message}',
                  style: theme.bodyMedium,
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _nameOf(BulkSaleSkippedLine line) =>
      group.items.firstWhereOrNull((item) => item.product.id == line.productId)?.product.title ?? line.productName;
}

/// Fiyatlar gizliyse ya da seçilenlerin fiyatı yoksa rakam yazılmaz.
String _totalText(BulkSaleSummary summary) {
  final total = summary.total;
  if (total != null) return TFormatter.formatCurrency(total);
  return summary.priceHidden || summary.selected.isNotEmpty ? TTexts.priceOnRequest.tr : '—';
}

String _countText(BulkSaleSummary summary) =>
    TTexts.bulkCount.trParams({'selected': '${summary.selected.length}', 'all': '${summary.rows.length}'});
