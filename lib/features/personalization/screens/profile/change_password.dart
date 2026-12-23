/// Şifre değiştirme ekranı: mevcut şifre + yeni şifre + tekrar.
///
/// ⚠️ Yeni şifre kuralı `TValidator.validatePassword` — en az 6 karakter,
/// artı bir büyük harf, bir rakam ve bir özel karakter (referanstaki kural,
/// olduğu gibi korundu). Sunucu bundan **daha gevşek**: kısa şifreleri de
/// kabul ediyor. Kuralı gevşetmek istersen tek yer o doğrulayıcıdır.
library;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../common/widgets/appbar/appbar.dart';
import '../../../../utils/constants/colors.dart';
import '../../../../utils/constants/sizes.dart';
import '../../../../utils/constants/text_strings.dart';
import '../../../../utils/validators/validation.dart';
import '../../controllers/change_password_controller.dart';

class ChangePasswordScreen extends StatelessWidget {
  const ChangePasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ChangePasswordController());
    return Scaffold(
      appBar: TAppBar(
        showBackArrow: true,
        showActions: false,
        showSkipButton: false,
        title: Text(TTexts.changePassword.tr, style: Theme.of(context).textTheme.headlineSmall),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(TSizes.defaultSpace),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                TTexts.changePasswordHint.tr,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TColors.secondaryInk(context)),
              ),
              const SizedBox(height: TSizes.spaceBtwSections),

              Form(
                key: controller.changePasswordFormKey,
                child: Column(
                  children: [
                    /// -- Mevcut şifre
                    Obx(
                      () => TextFormField(
                        controller: controller.currentPassword,
                        obscureText: controller.hideCurrent.value,
                        validator: (value) => TValidator.validateEmptyText(TTexts.currentPassword.tr, value),
                        decoration: InputDecoration(
                          labelText: TTexts.currentPassword.tr,
                          prefixIcon: const Icon(Iconsax.password_check),
                          suffixIcon: IconButton(
                            onPressed: () => controller.hideCurrent.value = !controller.hideCurrent.value,
                            icon: Icon(controller.hideCurrent.value ? Iconsax.eye_slash : Iconsax.eye),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: TSizes.spaceBtwInputFields),

                    /// -- Yeni şifre
                    Obx(
                      () => TextFormField(
                        controller: controller.newPassword,
                        obscureText: controller.hideNew.value,
                        validator: TValidator.validatePassword,
                        decoration: InputDecoration(
                          labelText: TTexts.newPassword.tr,
                          prefixIcon: const Icon(Iconsax.password_check),
                          suffixIcon: IconButton(
                            onPressed: () => controller.hideNew.value = !controller.hideNew.value,
                            icon: Icon(controller.hideNew.value ? Iconsax.eye_slash : Iconsax.eye),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: TSizes.spaceBtwInputFields),

                    /// -- Yeni şifre tekrar
                    Obx(
                      () => TextFormField(
                        controller: controller.confirmPassword,
                        obscureText: controller.hideConfirm.value,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return TValidator.validateEmptyText(TTexts.confirmNewPassword.tr, value);
                          }
                          if (value.trim() != controller.newPassword.text.trim()) {
                            return TTexts.passwordsDoNotMatch.tr;
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: TTexts.confirmNewPassword.tr,
                          prefixIcon: const Icon(Iconsax.password_check),
                          suffixIcon: IconButton(
                            onPressed: () => controller.hideConfirm.value = !controller.hideConfirm.value,
                            icon: Icon(controller.hideConfirm.value ? Iconsax.eye_slash : Iconsax.eye),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TSizes.spaceBtwSections),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => controller.changePassword(),
                  child: Text(TTexts.save.tr),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
