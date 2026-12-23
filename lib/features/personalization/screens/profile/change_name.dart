/// Ad / soyad değiştirme ekranı.
///
/// Yalnız bireysel hesaplarda açılır: şirket hesabında ad ve direktör 1C'den
/// geliyor ve profil ekranında kilitli çiziliyor.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../common/widgets/appbar/appbar.dart';
import '../../../../utils/constants/colors.dart';
import '../../../../utils/constants/sizes.dart';
import '../../../../utils/constants/text_strings.dart';
import '../../../../utils/validators/validation.dart';
import '../../controllers/update_name_controller.dart';

class ChangeName extends StatelessWidget {
  const ChangeName({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(UpdateNameController());
    return Scaffold(
      appBar: TAppBar(
        showBackArrow: true,
        showActions: false,
        showSkipButton: false,
        title: Text(TTexts.changeName.tr, style: Theme.of(context).textTheme.headlineSmall),
      ),
      body: Padding(
        padding: const EdgeInsets.all(TSizes.defaultSpace),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              TTexts.changeNameHint.tr,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TColors.secondaryInk(context)),
            ),
            const SizedBox(height: TSizes.spaceBtwSections),

            Form(
              key: controller.updateUserNameFormKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: controller.firstName,
                    validator: (value) => TValidator.validateEmptyText(TTexts.firstName.tr, value),
                    expands: false,
                    decoration: InputDecoration(
                      labelText: TTexts.firstName.tr,
                      prefixIcon: const Icon(Iconsax.user),
                    ),
                  ),
                  const SizedBox(height: TSizes.spaceBtwInputFields),
                  TextFormField(
                    controller: controller.lastName,
                    validator: (value) => TValidator.validateEmptyText(TTexts.lastName.tr, value),
                    expands: false,
                    decoration: InputDecoration(
                      labelText: TTexts.lastName.tr,
                      prefixIcon: const Icon(Iconsax.user),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: TSizes.spaceBtwSections),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => controller.updateUserName(),
                child: Text(TTexts.save.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
