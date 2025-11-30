// sign_up_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'dart:ui'; // لتأثير التغبيش (BackdropFilter)

import '../services/ble_controller.dart';
import '../models/user_profile.dart';
import 'registration_screen.dart'; // Contains MedicalProfileScreen
import 'local_auth_screen.dart'; // Biometric authentication screen
import '../enums/action_type.dart' show AuthNextRoute; // استيراد AuthNextRoute

// مسارات ملفات الصور (تم إضافة مسارات أيقونات التواصل الاجتماعي)
const String kHeaderImagePath = 'assets/images/create_account.png';
const String kBackgroundImagePath = 'assets/images/signup.png';
const String kGoogleIconPath = 'assets/images/google.png';
const String kAppleIconPath = 'assets/images/apple.png';

// 🎨 ثوابت التصميم المطابقة لـ Figma
const Color primaryAccentColor = Color(0xFFCA8428);
const Color primaryDarkBackground = Color(0xFF1B1B1B);
const Color whiteOverlayColor = Color(0x33FFFFFF); // لون البوكس: أبيض شفاف (20% opacity)
const Color socialIconColor = Color(0xFFD5D5D5); // اللون الأساسي للرموز/الروابط
const Color signInLinkColor = Color(0xFFCA8428);
const Color alreadyHaveAccountColor = Color(0xFFD5D5D5);
const Color inputFieldFillColor = Colors.white;
const Color orDividerColor = Color(0xFFD5D5D5);

// لون نص "Or with" الجديد
const Color orTextColor = Color(0xD9D9D9CC); // #D9D9D9CC

// =======================================================================
// شاشة التسجيل
// =======================================================================

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _repeatPasswordController = TextEditingController(); // حقل جديد لتكرار كلمة المرور

  // تم استخدام late لتخزين المتحكم
  late BleController _bleController;

  bool _isLoading = false;
  bool _isPasswordVisible = false;
  // حالة جديدة لرؤية حقل "Repeat password"
  bool _isRepeatPasswordVisible = false;
  bool _isAwaitingInput = false;
  bool _isProcessingCommand = false;
  int _tapCount = 0;
  Timer? _tapResetTimer;
  final Duration _tapTimeout = const Duration(milliseconds: 600);

  String _currentField = 'fullName';

  @override
  void initState() {
    super.initState();
    // FIX: استخدام Get.find() بدلاً من Provider.of()
    _bleController = Get.find<BleController>();
    Future.delayed(Duration.zero, () {
      // 💡 استخدام TTS لتوجيه المستخدم عند بدء التشغيل
      _speakInstruction('Welcome. Say your full name, or double-tap to enter manually.');
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _repeatPasswordController.dispose(); // التخلص من المتحكم الجديد
    _tapResetTimer?.cancel();
    // 💡 إيقاف الاستماع عند إغلاق الشاشة
    _bleController.stopListening(shouldSpeakStop: false);
    super.dispose();
  }

  // 💡 استخدام await هنا لضمان اكتمال الكلام قبل استمرار الكود
  Future<void> _speakInstruction(String instruction) async {
    if (!mounted) return;
    await _bleController.speak(instruction);
  }

  void _focusNextField(String currentField) {
    setState(() {
      if (currentField == 'fullName') {
        _currentField = 'email';
        _speakInstruction('Enter your email.');
      } else if (currentField == 'email') {
        _currentField = 'password';
        _speakInstruction('Enter your password.');
      } else if (currentField == 'password') {
        _currentField = 'repeatPassword'; // تم التعديل على اسم الحقل الجديد
        _speakInstruction('Enter your Repeat password.');
      } else if (currentField == 'repeatPassword') { // تم التعديل على اسم الحقل الجديد
        _currentField = 'signUp';
        _speakInstruction('Double-tap to sign up.');
      } else {
        _currentField = 'fullName';
      }
    });
  }

  // =======================================================================
  // 🎙️ TTS/STT Logic
  // =======================================================================

  void _onLongPressStart(BleController bleController) async { // تم جعلها async
    // 💡 منع بدء استماع جديد إذا كان التطبيق يقوم بالتحميل أو يستمع بالفعل
    if (_isLoading || bleController.isListening) return;

    // 🔑 FIX: استخدام الخاصية الجديدة isSpeechAvailable
    if (!bleController.isSpeechAvailable) {
      _speakInstruction('Speech input is not available. Please check microphone permissions.');
      return;
    }


    setState(() => _isAwaitingInput = true);

    // 💡 التوجيه الصوتي يبدأ فوراً
    await _speakInstruction('Start speaking now.'); // استخدام await

    // 🆕 إضافة تأخير بسيط (300ms) بعد التوجيه الصوتي لضمان عدم الخلط في الإدخال
    await Future.delayed(const Duration(milliseconds: 300));

    bleController.startListening(
      // 💡 onResult تتلقى النص المعترف به بعد التوقف
      onResult: (spokenText) {
        if (mounted) {
          // 💡 الانتقال إلى حالة المعالجة
          setState(() {
            _isAwaitingInput = false;
            _isProcessingCommand = true;
          });
          // 💡 معالجة المدخل الصوتي
          _handleVoiceInput(spokenText.trim());
        }
      },
    );
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    // 💡 إيقاف الاستماع يدوياً عند رفع الإصبع
    if (_bleController.isListening) {
      _bleController.stopListening(shouldSpeakStop: false);
    }
  }

  void _handleVoiceInput(String text) async {
    // 💡 يتم إعادة تعيين حالة المعالجة بعد معالجة الأمر
    setState(() => _isProcessingCommand = false);

    final normalizedText = text.toLowerCase();

    // Commands to navigate between fields
    if (normalizedText.contains('next') || normalizedText.contains('go to next') || normalizedText.contains('التالي')) {
      _focusNextField(_currentField);
      return;
    } else if (normalizedText.contains('back') || normalizedText.contains('go back') || normalizedText.contains('رجوع')) {
      await _speakInstruction('Command not supported yet.');
      return;
    }

    // Command to sign up
    if (_currentField == 'signUp' && (normalizedText.contains('sign up') || normalizedText.contains('register') || normalizedText.contains('تسجيل'))) {
      _signUp(context);
      return;
    }

    // Command to sign in
    if (normalizedText.contains('sign in') || normalizedText.contains('login') || normalizedText.contains('دخول')) {
      _navigateToSignIn();
      return;
    }


    // Input data for the current field
    if (normalizedText.isNotEmpty) {
      String successMessage = '';
      String recordedValue = text;

      if (_currentField == 'fullName') {
        _fullNameController.text = text;
        successMessage = 'The name you entered is $recordedValue. Tap once to confirm and move to email, or double-tap to re-record.';
      } else if (_currentField == 'email') {
        _emailController.text = text;
        successMessage = 'The email you entered is $recordedValue. Tap once to confirm and move to password, or double-tap to re-record.';
      } else if (_currentField == 'password') {
        _passwordController.text = text;
        // لا نكرر كلمة المرور لأسباب أمنية
        successMessage = 'Password saved. Tap once to confirm and move to repeat password, or double-tap to re-record.';
      } else if (_currentField == 'repeatPassword') {
        _repeatPasswordController.text = text;
        // لا نكرر كلمة المرور لأسباب أمنية
        successMessage = 'Repeat password saved. Tap once to confirm and sign up, or double-tap to re-record.';
      }

      // 💡 استخدام await هنا لضمان انتهاء TTS قبل تحرير الـ UI
      await _speakInstruction(successMessage);

      // 💡 بعد حفظ المدخل الصوتي، ننتظر ضغطة واحدة من المستخدم للتأكيد.
      // ❌ تم إزالة: _focusNextField(_currentField);

    } else {
      await _speakInstruction('Could not recognize input. Try again. Long-press to speak.');
    }
  }

  // =======================================================================
  // 👆 Tap/Navigation Logic
  // =======================================================================

  void _handleScreenTap() {
    if (_isLoading || _isAwaitingInput || _isProcessingCommand || _bleController.isListening) return;
    _tapCount++;
    _tapResetTimer?.cancel();
    _tapResetTimer = Timer(_tapTimeout, () => _processTapCount());
  }

  void _processTapCount() {
    final int count = _tapCount;
    _tapCount = 0;

    if (_isLoading || _isAwaitingInput || _isProcessingCommand || _bleController.isListening) return;

    final bool isFilled = _isFieldFilled(_currentField);

    if (count == 1) {
      if (isFilled && _currentField != 'signUp') {
        // 🆕 ضغطة واحدة على حقل مُعبأ: تأكيد وانتقال (كما طلب المستخدم)
        _focusNextField(_currentField);
      } else {
        // ضغطة واحدة على حقل فارغ أو زر "Sign Up": إعطاء إرشادات التركيز
        _speakInstruction(_getInstructionForCurrentField());
      }
    } else if (count == 2) {
      if (_currentField == 'signUp') {
        // ضغطتين على زر "Sign Up": تنفيذ عملية التسجيل
        _signUp(context);
      } else if (isFilled) {
        // 🆕 ضغطتين على حقل مُعبأ: مسح الحقل وإعادة التسجيل (كما طلب المستخدم)
        _clearField(_currentField);
      } else {
        // ضغطتين على حقل فارغ: إرشاد لإدخال يدوي
        _speakInstruction('Please fill the current field manually or use long-press for voice input.');
      }
    } else if (count == 3) {
      _handleTripleTap();
    }
  }

  // 🆕 دالة مساعدة لمسح الحقل وإعطاء تعليمات
  void _clearField(String field) {
    if (field == 'fullName') {
      _fullNameController.clear();
    } else if (field == 'email') {
      _emailController.clear();
    } else if (field == 'password') {
      _passwordController.clear();
      _isPasswordVisible = false;
    } else if (field == 'repeatPassword') {
      _repeatPasswordController.clear();
      _isRepeatPasswordVisible = false;
    }
    setState(() {}); // تحديث الـ UI
    _speakInstruction('Input cleared for $field. Please use long-press to re-record or double-tap to enter manually.');
  }

  // ❌ تم حذف دالة _handleDoubleTap القديمة ودمج منطقها في _processTapCount

  String _getInstructionForCurrentField() {
    if (_currentField == 'fullName') return 'Say your full name, or double-tap to enter manually.';
    if (_currentField == 'email') return 'Say your email, or double-tap to enter manually.';
    if (_currentField == 'password') return 'Say your password, or double-tap to enter manually.';
    if (_currentField == 'repeatPassword') return 'Say your repeat password, or double-tap to sign up.';
    if (_currentField == 'signUp') return 'Double-tap to sign up, or say "Sign Up".';
    return 'Long-press to speak a command.';
  }

  void _handleTripleTap() {
    // Toggle password visibility (useful for triple tap)
    if (_currentField == 'password') {
      setState(() {
        _isPasswordVisible = !_isPasswordVisible;
      });
      _speakInstruction(_isPasswordVisible ? 'Password visible.' : 'Password hidden.');
    }
    // إضافة تبديل رؤية حقل "Repeat password"
    else if (_currentField == 'repeatPassword') { // تم التعديل على اسم الحقل الجديد
      setState(() {
        _isRepeatPasswordVisible = !_isRepeatPasswordVisible;
      });
      _speakInstruction(_isRepeatPasswordVisible ? 'Repeat password visible.' : 'Repeat password hidden.');
    }
    else {
      _speakInstruction('Triple-tap action is only for password visibility.');
    }
  }

  bool _isFieldFilled(String field) {
    if (field == 'fullName') return _fullNameController.text.isNotEmpty;
    if (field == 'email') return _emailController.text.isNotEmpty;
    if (field == 'password') return _passwordController.text.isNotEmpty;
    if (field == 'repeatPassword') return _repeatPasswordController.text.isNotEmpty; // تم التعديل على المتحكم الجديد
    return false;
  }

  // =======================================================================
  // 🚀 Core Functionality
  // =======================================================================

  void _signUp(BuildContext context) async {
    // التحقق من تطابق كلمتي المرور قبل إرسال النموذج
    if (_passwordController.text != _repeatPasswordController.text) {
      await _speakInstruction('Passwords do not match. Please re-enter them.');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      await _speakInstruction('Please correct the validation errors first.');
      return;
    }

    setState(() => _isLoading = true);

    final newProfile = UserProfile(
      fullName: _fullNameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      emergencyPhoneNumber: _repeatPasswordController.text, // تم استخدام حقل Repeat password كرقم طوارئ مؤقتًا
      // Default medical fields
      sex: 'Not Set',
      bloodType: 'Not Set',
      allergies: 'None',
      medications: 'None',
      diseases: 'None',
    );

    // 1. Save the new profile (saves to shared_preferences)
    await _bleController.saveUserProfile(newProfile);

    // 2. Navigate to medical profile setup
    _navigateToMedicalProfile();

    // We navigate away, so no need to set isLoading to false here
  }

  void _navigateToMedicalProfile() async {
    // 💡 استخدام await
    await _speakInstruction('Registration successful. Setting up medical profile next.');

    Get.off(() => const MedicalProfileScreen(
      nextRoute: '/main', // The final destination after the medical profile is completed
    ));
  }

  void _navigateToSignIn() async {
    // 💡 استخدام await
    await _speakInstruction('Navigating to sign in screen.');
    // 💡 تم استخدام LocalAuthScreen بدلاً من شاشة تسجيل الدخول المباشرة كما هو في الملف المرفق
    Get.offAll(() => const LocalAuthScreen(nextRoute: AuthNextRoute.mainScreen));
  }

  // =======================================================================
  // 🎨 UI Builders
  // =======================================================================

  Widget _buildSocialButton(String iconPath) {
    return InkWell(
      onTap: () {
        _speakInstruction('Social login not implemented yet.');
      },
      child: Container(
        width: 50,
        height: 50,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: inputFieldFillColor,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: orDividerColor.withOpacity(0.5)),
        ),
        child: Image.asset(iconPath),
      ),
    );
  }

  Widget _buildSocialButtonsRow() {
    // تم تقليل التباعد الرأسي إلى 5.0
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildSocialButton(kGoogleIconPath),
          const SizedBox(width: 16),
          _buildSocialButton(kAppleIconPath),
        ],
      ),
    );
  }

  Widget _buildOrDivider() {
    // تم تقليل الـ padding الرأسي إلى 2.0
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 98,
            height: 1,
            color: Colors.black,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.0),
            child: Text(
              'Or with',
              style: const TextStyle(
                color: orTextColor,
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          Container(
            width: 98,
            height: 1,
            color: Colors.black,
          ),
        ],
      ),
    );
  }

  Widget _buildSignInLink() {
    return InkWell(
      onTap: _navigateToSignIn,
      child: Padding(
        // تم تقليل الـ padding العلوي إلى 2.0
        padding: const EdgeInsets.only(top: 2.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Already have an account? ',
              style: const TextStyle(
                color: alreadyHaveAccountColor,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              ' sign in here',
              style: const TextStyle(
                color: signInLinkColor,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintTextKey,
    required TextInputType keyboardType,
    required String fieldName,
    bool isPassword = false,
    bool isVisible = true,
    // لتمرير دالة التبديل لحقل تكرار كلمة المرور
    VoidCallback? onVisibilityToggle,
  }) {
    // Highlight based on current focus
    final bool isFocused = _currentField == fieldName;

    return Padding(
      // تم تقليل التباعد بين الحقول إلى 2.0
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        // التعديل على الإخفاء: يستخدم isPassword لتحديد ما إذا كان حقل كلمة مرور، ثم يستخدم isVisible لتحديد الرؤية الحالية
        obscureText: isPassword && !isVisible,
        style: const TextStyle(color: primaryDarkBackground),
        decoration: InputDecoration(
          hintText: hintTextKey,
          hintStyle: TextStyle(color: primaryDarkBackground.withOpacity(0.5)),
          fillColor: inputFieldFillColor,
          filled: true,
          // التعديل الرئيسي لحل مشكلة الـ Overflow: تقليل الـ contentPadding الرأسي
          contentPadding: const EdgeInsets.symmetric(vertical: 7.0, horizontal: 20),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: BorderSide(
              color: isFocused ? primaryAccentColor : Colors.transparent,
              width: isFocused ? 2.0 : 0.0,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: const BorderSide(
              color: primaryAccentColor,
              width: 2.0,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: BorderSide(
              color: isFocused ? primaryAccentColor : Colors.transparent,
              width: isFocused ? 2.0 : 0.0,
            ),
          ),
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(
              isVisible ? Icons.visibility : Icons.visibility_off,
              color: isFocused ? primaryAccentColor : primaryDarkBackground.withOpacity(0.5),
            ),
            onPressed: () {
              // إذا كانت هناك دالة تبديل محددة (لحقل تكرار كلمة المرور)، استخدمها
              if (onVisibilityToggle != null) {
                onVisibilityToggle();
              } else {
                // وإلا، استخدم السلوك الافتراضي لتبديل رؤية كلمة المرور
                setState(() {
                  _isPasswordVisible = !_isPasswordVisible;
                });
              }
            },
          )
              : null,
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Field is required';
          }
          if (fieldName == 'email' && !GetUtils.isEmail(value)) {
            return 'Invalid email address';
          }
          // تنبيه: يتم استخدام حقل 'Repeat password' كرقم هاتف طوارئ
          if (fieldName == 'repeatPassword') { // التعديل على اسم الحقل الجديد
            if (value != _passwordController.text) {
              return 'Passwords do not match';
            }
          }
          return null;
        },
        onTap: () {
          // Manually handle focus change to trigger UI update
          setState(() {
            _currentField = fieldName;
          });
          _speakInstruction(_getInstructionForCurrentField());
        },
      ),
    );
  }

  Widget _buildSignUpButton() {
    final bool isActive = _currentField == 'signUp';

    return Padding(
      // تم تقليل الـ Padding الرأسي إلى 3.0
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: InkWell(
        onTap: () => _signUp(context),
        onDoubleTap: () => _signUp(context),
        child: Container(
          height: 43,
          width: 152,
          decoration: BoxDecoration(
            color: isActive ? primaryAccentColor : primaryAccentColor.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12.0),
          ),
          alignment: Alignment.center,
          child: _isLoading
              ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(color: primaryDarkBackground, strokeWidth: 2),
          )
              : const Text(
            'Sign Up',
            style: TextStyle(
              color: primaryDarkBackground,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    // FIX: استبدال Consumer بـ GetBuilder للاستماع لتحديثات المتحكم (مثل حالة isListening)
    return GetBuilder<BleController>(
      builder: (bleController) {
        return GestureDetector(
          // 💡 نمنع الـ Tap أثناء الاستماع/المعالجة
          onTap: _handleScreenTap,
          // تمرير المتحكم لـ _onLongPressStart
          onLongPressStart: (_) => _onLongPressStart(bleController),
          onLongPressEnd: _onLongPressEnd,
          child: Scaffold(
            backgroundColor: primaryDarkBackground,
            body: Stack(
              children: [
                // خلفية الشاشة (بدون تغيير)
                Container(
                  constraints: const BoxConstraints.expand(),
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage(kBackgroundImagePath),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                // تأثير التغبيش (بدون تغيير)
                Positioned.fill(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Container(
                      color: primaryDarkBackground.withOpacity(0.5),
                    ),
                  ),
                ),

                // المحتوى الرئيسي
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                            // تم إزالة maxHeight للسماح بالتمرير وحل مشكلة الـ overflow
                          ),
                          child: Column(
                            // هذا يضمن أن البوكس يتوسط عمودياً
                            mainAxisAlignment: MainAxisAlignment.center,
                            // يتم التوسيط الأفقية مبدئياً
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // 🔑 التعديل هنا: استخدام Padding مخصص للهوامش 39 يسار و 34 يمين
                              Padding(
                                padding: const EdgeInsets.only(left: 39.0, right: 34.0),
                                child: Container(
                                  width: 317, // عرض البوكس
                                  height: 523, // ارتفاع البوكس
                                  // تم الحفاظ على الـ padding الرأسي عند 8.0
                                  padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 8.0),
                                  decoration: BoxDecoration(
                                    color: whiteOverlayColor, // لون البوكس: أبيض شفاف (20% opacity)
                                    borderRadius: BorderRadius.circular(24.0), // نصف القطر
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.start, // الترتيب من الأعلى
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        // 1. Header Image (الصورة الآن داخل البوكس)
                                        Center(
                                          child: Image.asset(
                                            kHeaderImagePath,
                                            height: 80,
                                          ),
                                        ),
                                        // تم تقليل الفاصل من 5 إلى 0
                                        const SizedBox(height: 0),

                                        // عنوان "Create account"
                                        const Center(
                                          child: Text(
                                            'Create account',
                                            style: TextStyle(
                                              color: primaryAccentColor,
                                              fontSize: 30,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        // تم تقليل الفاصل من 5 إلى 0
                                        const SizedBox(height: 0),

                                        // Input fields
                                        _buildInputField(
                                          controller: _fullNameController,
                                          hintTextKey: 'Full name',
                                          keyboardType: TextInputType.name,
                                          fieldName: 'fullName',
                                        ),
                                        _buildInputField(
                                          controller: _emailController,
                                          hintTextKey: 'Email address',
                                          keyboardType: TextInputType.emailAddress,
                                          fieldName: 'email',
                                        ),
                                        _buildInputField(
                                          controller: _passwordController,
                                          hintTextKey: 'Password',
                                          keyboardType: TextInputType.visiblePassword,
                                          fieldName: 'password',
                                          isPassword: true,
                                          isVisible: _isPasswordVisible,
                                        ),
                                        // حقل تكرار كلمة المرور مع أيقونة العين المضافة
                                        _buildInputField(
                                          controller: _repeatPasswordController, // تم التعديل على المتحكم الجديد
                                          hintTextKey: 'Repeat password',
                                          keyboardType: TextInputType.visiblePassword,
                                          fieldName: 'repeatPassword', // تم التعديل على اسم الحقل الجديد
                                          isPassword: true,
                                          isVisible: _isRepeatPasswordVisible,
                                          onVisibilityToggle: () {
                                            setState(() {
                                              _isRepeatPasswordVisible = !_isRepeatPasswordVisible;
                                            });
                                          },
                                        ),

                                        // Sign Up Button
                                        Center(child: _buildSignUpButton()),

                                        // Or with Divider
                                        _buildOrDivider(),

                                        // Social Buttons Row
                                        Center(child: _buildSocialButtonsRow()),

                                        // "Already have account? Sign in here" link
                                        Center(child: _buildSignInLink()),

                                        // إضافة مساحة سفلية إضافية صغيرة للموازنة
                                        const SizedBox(height: 10),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Overlay (Loading/Listening/Processing)
                // 💡 يستخدم isListening من المتحكم مباشرة لزيادة الكفاءة
                if (_isAwaitingInput ||
                    bleController.isListening ||
                    _isLoading ||
                    _isProcessingCommand)
                  Positioned.fill(
                    child: _buildOverlay(bleController),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Overlay for Loading/Listening screen (مع إضافة عرض النص المسموع)
  Widget _buildOverlay(BleController bleController) {
    String message;
    if (_isLoading) {
      message = 'Saving message...';
    } else if (bleController.isListening) {
      message = 'Listening...';
    } else if (_isProcessingCommand) {
      message = 'Processing command...';
    } else {
      // Should not be reached, but as a fallback
      message = 'Waiting for input...';
    }

    return Container(
      color: Colors.black.withOpacity(0.8),
      constraints: const BoxConstraints.expand(),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: primaryAccentColor),
            const SizedBox(height: 20),
            Text(
              message,
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
            // 🆕 عرض النص الذي يتم التعرف عليه (لتحسين الـ UX)
            if (bleController.isListening && bleController.lastWords.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                bleController.lastWords,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ],
          ],
        ),
      ),
    );
  }
}