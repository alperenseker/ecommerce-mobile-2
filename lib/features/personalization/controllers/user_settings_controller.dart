import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../data/repositories/authentication/authentication_repository.dart';
import '../../../data/repositories/user/api_user_settings_repository.dart';
import '../models/user_settings_model.dart';
import 'public_settings_controller.dart';

/// Giriş yapan kullanıcının **yönetici tarafından verilen ticari yetkileri**:
/// stok aşımı, kredi limiti, fiyat kategorisi, özel iskonto.
///
/// 🔴 Varsayılanlar bilerek **en kısıtlayıcı**: stoksuz sipariş yok, kredi yok.
/// Yetki çağrısı başarısız olsa bile uygulama çalışmaya devam eder ama
/// müşteriye hak etmediği bir yetki verilmez — bu yüzden [fetchUserSettings]
/// hatayı yukarı fırlatmaz, sessizce varsayılana döner.
class UserSettingsController extends GetxController {
  static UserSettingsController get instance => Get.find();

  final RxBool loading = false.obs;
  final Rx<UserSettingsModel> settings = UserSettingsModel.empty().obs;

  ApiUserSettingsRepository get _repository => Get.isRegistered<ApiUserSettingsRepository>()
      ? ApiUserSettingsRepository.instance
      : Get.put(ApiUserSettingsRepository());

  AppLifecycleListener? _lifecycleListener;

  /// Convenience getters used across cart / checkout / profile.
  bool get canOrderWithoutStock => settings.value.canOrderWithoutStock;
  bool get canBypassPayment => settings.value.canBypassPayment;

  /// Stoksuz sipariş yetkisi, ürünün şirketinde. FAZ 48 — paneldeki "herkes
  /// stoksuz sipariş verebilir" anahtarı müşterinin şirket satırlarına işlenmiş
  /// gelir; satır yoksa (misafir) genel ayar ucundan okunur.
  bool canOrderWithoutStockFor(String erpSource) =>
      settings.value.canOrderWithoutStockFor(erpSource) ||
      (!settings.value.hasCompanySettings &&
          Get.isRegistered<PublicSettingsController>() &&
          PublicSettingsController.instance.settings.value.orderWithoutStockForAll);

  /// Müşterinin KENDİ yetkisi (genel anahtar hariç): fiyatsız ürünü 0 tutarla
  /// sipariş etmek için gereken budur.
  bool hasOwnStockPermissionFor(String erpSource) => settings.value.hasOwnStockPermissionFor(erpSource);

  /// Müşterinin gerçekten kendi kredi satırı var mı.
  ///
  /// [canBypassPayment] `transfer_only` modunda **herkes için** true dönüyor;
  /// "kredili müşteri" ile "ödeme genel olarak kapalı" ayrımı yalnız bununla
  /// yapılabilir.
  bool get hasCreditLine => settings.value.hasCreditLine;
  String get priceCategory => settings.value.priceCategory;
  bool get hasCreditLimit => settings.value.hasCreditLimit;
  double get creditLimit => settings.value.creditLimit;
  double get usedCredit => settings.value.usedCredit;
  double get availableCredit => settings.value.availableCredit;
  double get customDiscountRate => settings.value.customDiscountRate;
  double get minimumOrderAmount => settings.value.minimumOrderAmount;

  @override
  void onInit() {
    fetchUserSettings();
    // FAZ 48 — yetkiler ve genel anahtar panelden uygulama açıkken değişebilir;
    // sepet gibi, uygulama her ön plana döndüğünde yeniden okunur.
    _lifecycleListener = AppLifecycleListener(onResume: () => fetchUserSettings(keepOnError: true));
    super.onInit();
  }

  @override
  void onClose() {
    _lifecycleListener?.dispose();
    super.onClose();
  }

  /// Fetch the current user's settings. Guests have none; for them only the
  /// public "order without stock" switch is refreshed (FAZ 48).
  ///
  /// [keepOnError]: yenileme başarısız olursa eldeki ayarlar korunur — uygulama
  /// ön plana dönerken ağ kısa süre kopuk olabilir, müşteri kredisini ve
  /// yetkisini bu yüzden kaybetmesin.
  Future<void> fetchUserSettings({bool keepOnError = false}) async {
    final userId = AuthenticationRepository.instance.getUserID;
    if (userId.isEmpty) {
      settings.value = UserSettingsModel.empty();
      if (Get.isRegistered<PublicSettingsController>()) await PublicSettingsController.instance.reload();
      return;
    }

    try {
      loading.value = true;
      settings.value = await _repository.getUserSettings(userId);
    } catch (_) {
      // Hata hâlinde güvenli varsayılan korunur — ayar yüzünden uygulama
      // durdurulmaz.
      if (!keepOnError) settings.value = UserSettingsModel.empty();
    } finally {
      loading.value = false;
    }
  }

  /// Reset to defaults on logout.
  void clear() => settings.value = UserSettingsModel.empty();
}
