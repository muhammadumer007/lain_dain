import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class ShopPrefs {
  ShopPrefs._();

  static const _keyBaseUrl = 'shop_api_base_url';
  static const _keyStaffName = 'shop_staff_name';
  static const _keyShopName = 'shop_display_name';
  static const _keyAutoSync = 'shop_auto_sync';
  static const _keyReminderHours = 'shop_reminder_hours';

  String apiBaseUrl = ApiService.defaultBaseUrl;
  String staffName = 'Owner';
  String shopName = 'Lain Dain Shop';
  bool autoSync = true;
  int reminderHours = 6;

  static Future<ShopPrefs> load() async {
    final prefs = ShopPrefs._();
    final sp = await SharedPreferences.getInstance();
    prefs.apiBaseUrl = ApiService.normalizeBaseUrl(
      sp.getString(_keyBaseUrl) ?? ApiService.defaultBaseUrl,
    );
    prefs.staffName = sp.getString(_keyStaffName) ?? 'Owner';
    prefs.shopName = sp.getString(_keyShopName) ?? 'Lain Dain Shop';
    prefs.autoSync = sp.getBool(_keyAutoSync) ?? true;
    prefs.reminderHours = sp.getInt(_keyReminderHours) ?? 6;
    return prefs;
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_keyBaseUrl, ApiService.normalizeBaseUrl(apiBaseUrl));
    await sp.setString(_keyStaffName, staffName.trim().isEmpty ? 'Owner' : staffName.trim());
    await sp.setString(_keyShopName, shopName.trim().isEmpty ? 'Lain Dain Shop' : shopName.trim());
    await sp.setBool(_keyAutoSync, autoSync);
    await sp.setInt(_keyReminderHours, reminderHours);
  }
}
