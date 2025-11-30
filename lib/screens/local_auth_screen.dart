// screens/local_auth_screen.dart

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart'; // ✅ نحتاج هذا لحفظ حالة الدخول

import '../services/ble_controller.dart';
import 'main_chat_screen.dart';
import 'sign_up_screen.dart'; // ✅ الاستيراد لشاشة التسجيل
import 'language_selection_screen.dart';
import 'voice_selection_screen.dart';
import 'registration_screen.dart'; // لتأكيد إكمال الملف الطبي

// Custom Colors
const Color accentColor = Color(0xFFFFB267);
const Color _screenBackground = Colors.black;

// ✅ المحدد الجديد لتحديد المسار التالي بعد المصادقة
enum AuthNextRoute {
  languageSelection,
  mainScreen,
  logoutConfirm,
  profileConfirmation,
  voiceSelection,
  // 🆕 الحالة المضافة: للانتقال إلى شاشة تسجيل حساب جديد
  signUp,
}

class LocalAuthScreen extends StatefulWidget {
  final AuthNextRoute nextRoute;
  final String? customRoute;

  const LocalAuthScreen({
    super.key,
    required this.nextRoute,
    this.customRoute,
  });

  @override
  State<LocalAuthScreen> createState() => _LocalAuthScreenState();
}

class _LocalAuthScreenState extends State<LocalAuthScreen> {
  final LocalAuthentication auth = LocalAuthentication();
  bool _canCheckBiometrics = false;
  // ❌ لم نعد بحاجة لـ _isProcessing لعرض مؤشر التحميل، لكن سنبقيها لمنطق المصادقة
  bool _isProcessing = true;
  late BleController _bleController;

  @override
  void initState() {
    super.initState();
    _bleController = Get.find<BleController>();
    _checkBiometrics();
    // 📢 تفعيل TTS لطلب المصادقة
    Future.delayed(const Duration(milliseconds: 500), () {
      // ❌ إزالة التعريب
      _bleController.speak(' please authenticate using your fingerprint.');
    });
  }

  // ----------------------------------------------------------------------
  // 🔐 منطق المصادقة
  // ----------------------------------------------------------------------

  Future<void> _checkBiometrics() async {
    bool canCheckBiometrics;
    try {
      canCheckBiometrics = await auth.canCheckBiometrics;
    } on PlatformException catch (e) {
      if (kDebugMode) print("Error: $e");
      canCheckBiometrics = false;
    }

    if (!mounted) return;

    setState(() {
      _canCheckBiometrics = canCheckBiometrics;
    });

    if (_canCheckBiometrics) {
      _authenticate();
    } else {
      // ⚠️ في حالة عدم توفر البصمة، ننتقل مباشرة حسب المسار المحدد
      if (kDebugMode) print("fingerprint not available. Skipping authentication.");
      _navigateAfterAuth(widget.nextRoute);
    }
  }

  Future<void> _authenticate() async {
    bool authenticated = false;
    try {
      // ⚠️ أبقينا على _isProcessing = true لتجنب استدعاء المصادقة مرتين
      setState(() => _isProcessing = true);
      authenticated = await auth.authenticate(
        // ❌ إزالة التعريب
        localizedReason: 'Authenticate to continue.',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
      // ⚠️ أبقينا على _isProcessing = false بعد انتهاء المصادقة
      setState(() => _isProcessing = false);

      if (authenticated) {
        _navigateAfterAuth(widget.nextRoute);
      }
    } on PlatformException catch (e) {
      if (kDebugMode) print("Authentication error: $e");
      setState(() => _isProcessing = false);
    }
  }

  // ----------------------------------------------------------------------
  // 🗺️ منطق التنقل بعد المصادقة
  // ----------------------------------------------------------------------

  void _navigateAfterAuth(AuthNextRoute route) async {
    switch (route) {
      case AuthNextRoute.languageSelection:
      // المسار الأولي للمستخدم الجديد: الانتقال إلى اختيار اللغة
        Get.offAll(() => const LanguageSelectionScreen());
        break;

      case AuthNextRoute.voiceSelection:
      // الانتقال لاختيار الصوت بعد اختيار اللغة
        Get.offAll(() => const ChooseVoiceScreen());
        break;

      case AuthNextRoute.signUp:
      // ✅ التعديل الجديد: الانتقال إلى شاشة التسجيل
        Get.offAll(() => const SignUpScreen());
        break;

      case AuthNextRoute.profileConfirmation:
      // حفظ حالة إكمال الإعداد الأولي وتسجيل الدخول
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('has_run_setup', true);
        await prefs.setBool('is_logged_in', true);
        Get.offAll(() => const MainChatScreen());
        break;

      case AuthNextRoute.mainScreen:
      // تسجيل دخول لحساب موجود
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', true);
        Get.offAll(() => const MainChatScreen());
        break;

      case AuthNextRoute.logoutConfirm:
      // أمر تسجيل خروج مؤكد
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', false);
        // 📢 أمر TTS لتأكيد الخروج
        // ❌ إزالة التعريب
        _bleController.speak('Logout successful.');
        Get.offAll(() => const SignUpScreen());
        break;
    }
  }

  // ----------------------------------------------------------------------
  // 🎨 واجهة المستخدم (UI) Build - تم تعديلها لتصبح شاشة سوداء فقط
  // ----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: _screenBackground,
      // ⚠️ إزالة الـ body بالكامل لإزالة جميع النصوص والأيقونات
      body: SizedBox.shrink(),
    );
  }
}