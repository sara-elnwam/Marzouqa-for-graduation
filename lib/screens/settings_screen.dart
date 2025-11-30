// lib/screens/settings_screen.dart

import 'package:flutter/material.dart';
import '../services/ble_controller.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'package:get/get.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'language_selection_screen.dart';
import 'sign_up_screen.dart';
import 'user_profile_screen.dart';
// import 'main_chat_screen.dart'; // غير مستخدم في هذا الملف
// import 'ble_scan_screen.dart'; // غير مستخدم في هذا الملف
// import 'package:material_design_icons_flutter/material_design_icons_flutter.dart'; // غير مستخدم
// import 'package:fluentui_system_icons/fluentui_system_icons.dart'; // غير مستخدم
import '../widgets/common_bottom_nav_bar.dart'; // ✅ إضافة استيراد الـ CommonBottomNavBar

// ------------------------------------------------------------------------
// 🎨 Custom Colors - مطابقة للألوان المطلوبة وتصميم Figma
// ------------------------------------------------------------------------
const Color accentColor = Color(0xFFFFB267); // اللون البرتقالي المميز
const Color darkBackgroundPrimary = Color(0xFF292625); // لون خلفية المجموعة
const Color darkBackgroundSecondary = Color(0xFF1B1818); // لون الخلفية الرئيسية (#1B1818)
const Color primaryTextColor = Color(0xFFF8F8F8);
const Color secondaryTextColor = Color(0xFF757575); // لون الخط الفاصل (#757575)
const Color logoutColor = Color(0xFFF44336);
const Color neonColor = Color(0xFFFFB267);
// const Color navBarColor = Color(0xFF191616); // غير مستخدم

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoggingOut = false;
  late BleController _bleController;

  // ❌ تم حذف Map _arTexts
  // ❌ تم حذف Map _arTexts

  // ✅ النصوص الثابتة الجديدة (للاستخدام في الشاشة العائمة)
  static const String _statusListening = 'Listening...';
  static const String _statusProcessing = 'Processing command...';
  static const String _logoutTitle = 'Log Out';
  static const String _logoutContent = 'Are you sure you want to log out?';


  @override
  void initState() {
    super.initState();
    _bleController = Get.find<BleController>();
  }

  // منطق المصادقة البيومترية
  Future<void> _toggleBiometricAuth() async {
    // منطق مصادقة مؤقت
    Get.snackbar(
      'Security', // ❌ نص ثابت بدلاً من التعريب
      'Biometric authentication status will be updated later.', // ❌ نص ثابت بدلاً من التعريب
      backgroundColor: neonColor.withOpacity(0.8),
      colorText: darkBackgroundSecondary,
    );
  }

  // ------------------------------------------------------------------------
  // منطق تسجيل الخروج (مع حذف التعريب)
  // ------------------------------------------------------------------------
  Future<void> _logout() async {
    setState(() { _isLoggingOut = true; });

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: darkBackgroundPrimary,
          // ❌ استخدام نصوص ثابتة
          title: const Text(_logoutTitle, style: TextStyle(color: neonColor)),
          content: const Text(_logoutContent, style: TextStyle(color: primaryTextColor)),
          actions: <Widget>[
            TextButton(child: const Text('No', style: TextStyle(color: primaryTextColor)), onPressed: () => Navigator.of(context).pop(false)), // ❌ نص ثابت
            TextButton(child: const Text('Yes', style: const TextStyle(color: logoutColor)), onPressed: () => Navigator.of(context).pop(true)), // ❌ نص ثابت
          ],
        );
      },
    );

    setState(() { _isLoggingOut = false; });

    if (confirmed == true) {
      // ❌ تم حذف استدعاء التعريب والنطق: await _bleController.speak('logging_out_message'.tr);
      await _bleController.clearUserProfileAndLogout();
      // 💡 استخدام Get.offAll لإعادة التوجيه إلى شاشة التسجيل
      Get.offAll(() => const SignUpScreen());
    }
  }

  // ------------------------------------------------------------------------
  // 🎨 UI Helpers: Settings Item (الصف الداخلي) - تم تعديل titleKey إلى title
  // ------------------------------------------------------------------------
  Widget _buildGroupItemRow({
    required String title, // ✅ تم تغيير titleKey إلى title
    required VoidCallback onTap,
    bool isLast = false,
    Color textColor = primaryTextColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18.0, horizontal: 20.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // العنوان
                Text(
                  title, // ✅ استخدام النص الثابت مباشرة
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                // السهم (إذا لم يكن تسجيل خروج)
                if (title != _logoutTitle) // ✅ مقارنة بالنص الثابت
                  Icon(Icons.arrow_forward_ios, color: primaryTextColor.withOpacity(0.5), size: 16),
              ],
            ),
          ),
          // خط فاصل بلون #757575
          if (!isLast)
            Divider(
              color: secondaryTextColor.withOpacity(0.5),
              height: 1,
              thickness: 0.5,
              indent: 20,
              endIndent: 20,
            ),
        ],
      ),
    );
  }

  // 🎨 UI Helpers: Settings Group (الحاوية الكبيرة المستديرة)
  Widget _buildSettingsGroup({
    required List<Widget> items,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 40, left: 30, right: 30),
      width: 330,
      decoration: BoxDecoration(
        color: darkBackgroundPrimary.withOpacity(0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accentColor.withOpacity(0.2), width: 0.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      ),
    );
  }


  // ------------------------------------------------------------------------
  // شاشة البناء الرئيسية
  // ------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    // ❌ تم حذف Directionality(textDirection: TextDirection.rtl) للتحول إلى LTR الافتراضي
    return Scaffold(
      // ✅ تعيين الخلفية الرئيسية للشاشة بأكملها
      backgroundColor: darkBackgroundSecondary,

      // ✅ استبدال شريط التنقل السفلي بالـ CommonBottomNavBar
      bottomNavigationBar: const CommonBottomNavBar(currentIndex: 3),

      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.zero, // لا توجد حاجة لـ padding إضافي هنا
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 70),

                // ✅ العنوان "Settings"
                const Text(
                  'Settings', // ❌ نص ثابت
                  style: TextStyle(
                    color: primaryTextColor,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 22),

                // المجموعة الرئيسية التي تضم كل العناصر
                _buildSettingsGroup(
                  items: [
                    _buildGroupItemRow(
                      title: 'Account', // ❌ نص ثابت
                      onTap: () => Get.to(() => const UserProfileScreen()),
                      isLast: false,
                    ),
                    _buildGroupItemRow(
                      title: 'Medical Profile', // ❌ نص ثابت
                      onTap: () => Get.to(() => const UserProfileScreen()),
                      isLast: false,
                    ),
                    _buildGroupItemRow(
                      title: 'Language', // ❌ نص ثابت
                      onTap: () => Get.to(() => const LanguageSelectionScreen()),
                      isLast: false,
                    ),
                    _buildGroupItemRow(
                      title: 'Updates', // ❌ نص ثابت
                      onTap: () => launchUrl(Uri.parse('https://example.com/updates')),
                      isLast: false,
                    ),
                    _buildGroupItemRow(
                      title: 'Help & Feedback', // ❌ نص ثابت
                      onTap: () => launchUrl(Uri.parse('https://example.com/support')),
                      isLast: false,
                    ),
                    _buildGroupItemRow(
                      title: 'About Lumos', // ❌ نص ثابت
                      onTap: () => launchUrl(Uri.parse('https://example.com/about')),
                      isLast: false,
                    ),
                    // Log Out
                    _buildGroupItemRow(
                      title: _logoutTitle, // ❌ نص ثابت
                      onTap: _logout,
                      textColor: logoutColor,
                      isLast: true,
                    ),
                  ],
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),

          // شاشة التحميل/الاستماع العائمة
          if (Get.find<BleController>().isListening || _isLoggingOut)
            Container(
              color: Colors.black.withOpacity(0.8),
              constraints: const BoxConstraints.expand(),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: neonColor),
                    const SizedBox(height: 20),
                    Text(
                      // ❌ استخدام نصوص ثابتة
                      Get.find<BleController>().isListening
                          ? _statusListening
                          : _statusProcessing,
                      style: const TextStyle(color: primaryTextColor, fontSize: 18),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// نموذج LocalAuth بسيط
class LocalAuth {
  final _auth = LocalAuthentication();
  Future<bool> isBiometricsAvailable() async {
    final canCheck = await _auth.canCheckBiometrics;
    if (!canCheck) return false;
    final available = await _auth.getAvailableBiometrics();
    return available.isNotEmpty;
  }
  Future<bool> authenticate(String reason) async {
    return _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ));
  }
}