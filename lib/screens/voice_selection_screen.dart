// lib/screens/voice_selection_screen.dart

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:blind/services/ble_controller.dart';
import '../services/ble_controller.dart';
import 'sign_up_screen.dart';
import 'package:blind/enums/assistant_voice.dart'; // الاعتماد على هذا الاستيراد فقط

// 🎨 Custom Colors
const Color darkBackground = Color(0x80000000); // 50% opacity Black
const Color primaryTextColor = Color(0xFFF8F8F8); // White
// 🔑 Orange color for title and Continue button (#CA842B)
const Color accentColor = Color(0xFFCA842B);
// 🔑 Color for continue button text (#DADADA)
const Color continueButtonTextColor = Color(0xFFDADADA);
// 🔑 Color for active selection background - #EE8118
const Color activeSelectionColor = Color(0xFFEE8118);
// ✅ Color for selected border: 80% Opacity of #FF6229
const Color selectedBorderColor = Color(0xCCFF6229);

// ✅ Play/Stop icon color: #FFB267
const Color playIconColor = Color(0xFFFFB267);

// 🔑 Gradient background
const LinearGradient backgroundGradient = LinearGradient(
  colors: [
    Color(0xFF2D2929),
    Color(0xFF110F0F),
  ],
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
);

// ❌ تم حذف التعريف المحلي لـ AssistantVoice لحل خطأ التجميع
// enum AssistantVoice {
//   female,
//   male,
//   none,
// }

enum TapSide { left, right }

class ChooseVoiceScreen extends StatefulWidget {
  const ChooseVoiceScreen({super.key});

  @override
  State<ChooseVoiceScreen> createState() => _ChooseVoiceScreenState();
}

class _ChooseVoiceScreenState extends State<ChooseVoiceScreen> with SingleTickerProviderStateMixin {
  late final BleController bleController;

  // ⬅️ Initial state: no selection, focus starts on male
  AssistantVoice _selectedVoice = AssistantVoice.none;
  AssistantVoice _currentFocus = AssistantVoice.male;

  int _tapCount = 0;
  Timer? _tapResetTimer;
  final Duration _tapTimeout = const Duration(milliseconds: 600);

  late AnimationController _animationController;
  late Animation<double> _animation;

  // ----------------------------------------------------------------------
  // 🚀 Initialization
  // ----------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    bleController = Get.find<BleController>();

    _initializeVoiceSelection();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 1.0, end: 1.05).animate(_animationController);

    Future.delayed(const Duration(milliseconds: 500), () {
      _speakInitialInstructions();
    });
  }

  // ⬅️ Modified: No selection upon screen start
  void _initializeVoiceSelection() {
    _selectedVoice = AssistantVoice.none;
    _currentFocus = AssistantVoice.male;
  }

  @override
  void dispose() {
    _tapResetTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------------------
  // 🗣️ TTS Logic
  // ----------------------------------------------------------------------

  Future<void> _speakInstruction(String instruction) async {
    if (!mounted) return;
    await bleController.stop();
    await bleController.speak(instruction);
  }

  void _speakInitialInstructions() async {
    // ❌ Hardcoded English strings
    const String contextAnnouncement = "Welcome to the voice selection screen. ";
    const String instructions = "Tap left or right to move between male and female voices. Double tap to select. ";

    await _speakInstruction(contextAnnouncement + instructions);
    await _speakFocusDescription(_currentFocus);
  }

  Future<void> _speakFocusDescription(AssistantVoice voice) async {
    // ❌ Hardcoded English strings
    String message = '';
    HapticFeedback.lightImpact();

    switch (voice) {
      case AssistantVoice.male:
        message = 'Focus is on the Male Voice. Single tap right to hear a sample, or single tap left to move to the Female Voice.';
        break;
      case AssistantVoice.female:
        message = 'Focus is on the Female Voice. Single tap left to hear a sample, or single tap right to move to the Continue button.';
        break;
      case AssistantVoice.none:
        message = 'Focus is on the Continue button. Double tap to proceed, or single tap left to return to the Male Voice.';
        break;
    }
    await _speakInstruction(message);
  }

  // ----------------------------------------------------------------------
  // 👆 Tap Handling Logic
  // ----------------------------------------------------------------------

  void _handleScreenTap(TapSide side) {
    _tapCount++;
    _tapResetTimer?.cancel();
    _tapResetTimer = Timer(_tapTimeout, () => _processTapCount(side));
  }

  void _processTapCount(TapSide side) async {
    final int count = _tapCount;
    _tapCount = 0;

    if (count == 1) {
      // Single Tap Logic (Navigation or Test)
      if (_currentFocus == AssistantVoice.male) {
        if (side == TapSide.right) {
          // Tap Right: Test Male Voice
          // 🔑 FIX: استخدام setLocaleAndTTS لضمان الصوت الصحيح عند العرض التجريبي
          await bleController.setLocaleAndTTS('en-US', AssistantVoice.male);
          // ❌ Hardcoded English string
          String confirmationMsg = 'This is a sample of the male assistant voice.';
          await bleController.speak(confirmationMsg);
        } else {
          // Tap Left: Navigate to Female
          await _handleSingleTapForNavigation();
        }
      } else if (_currentFocus == AssistantVoice.female) {
        if (side == TapSide.left) {
          // Tap Left: Test Female Voice
          // 🔑 FIX: استخدام setLocaleAndTTS لضمان الصوت الصحيح عند العرض التجريبي
          await bleController.setLocaleAndTTS('en-US', AssistantVoice.female);
          // ❌ Hardcoded English string
          String confirmationMsg = 'This is a sample of the female assistant voice.';
          await bleController.speak(confirmationMsg);
        } else {
          // Tap Right: Navigate to Continue button
          await _handleSingleTapForNavigation();
        }
      } else if (_currentFocus == AssistantVoice.none) {
        // If focus is on Continue button: Navigate back to Male
        await _handleSingleTapForNavigation();
      }
    } else if (count == 2) {
      // Double Tap Logic (Selection/Action)
      await _handleDoubleTap();
    }
  }

  Future<void> _handleSingleTapForNavigation() async {
    setState(() {
      switch (_currentFocus) {
        case AssistantVoice.male:
          _currentFocus = AssistantVoice.female;
          break;
        case AssistantVoice.female:
          _currentFocus = AssistantVoice.none;
          break;
        case AssistantVoice.none:
          _currentFocus = AssistantVoice.male;
          break;
      }
    });
    await _speakFocusDescription(_currentFocus);
  }

  Future<void> _handleDoubleTap() async {
    HapticFeedback.heavyImpact();

    switch (_currentFocus) {
      case AssistantVoice.male:
      case AssistantVoice.female:
        await _handleVoiceSelection(_currentFocus);
        setState(() => _currentFocus = AssistantVoice.none);
        // ❌ Hardcoded English string
        await _speakInstruction('Voice selected. Focus moved to the continue button.');
        break;

      case AssistantVoice.none:
      // Must select a voice first before continuing
        if (_selectedVoice != AssistantVoice.none) {
          await _saveAndContinue();
        } else {
          // ❌ Hardcoded English string
          await _speakInstruction('Please double tap one of the voices to select it first.');
        }
        break;
    }
  }

  // ----------------------------------------------------------------------
  // 💾 Core Functionality
  // ----------------------------------------------------------------------

  // 💡 Modified: الآن تستدعي setLocaleAndTTS (الوظيفة الصحيحة)
  Future<void> _handleVoiceSelection(AssistantVoice voice) async {
    setState(() {
      _selectedVoice = voice;
    });

    // 🔑 FIX: استبدال 'updateAssistantVoice' بـ 'setLocaleAndTTS'
    // هذه الدالة تقوم بتحديث إعدادات TTS وحفظ الاختيار في BleController.
    await bleController.setLocaleAndTTS('en-US', voice);

    // ❌ Hardcoded English string
    String confirmationMsg = 'The ${voice.name} voice has been set as your personal assistant. Tap right to continue.';
    await bleController.speak(confirmationMsg);
  }

  // 💡 Modified: Uses setLocaleAndTTS to ensure language, voice, and TTS settings are updated
  Future<void> _saveAndContinue() async {
    // 1. Check if a voice is selected
    if (_selectedVoice == AssistantVoice.none) {
      // ❌ Hardcoded English string
      await _speakInstruction('Please select a voice before continuing.');
      return;
    }

    // 2. The critical step: Call the comprehensive function that updates Locale and TTS settings in BleController.
    // Locale is fixed to 'en-US' in the controller, so we pass a dummy value here.
    // 🔑 هذا الاستدعاء سيتأكد من حفظ الإعدادات للمرة الأخيرة قبل الانتقال
    await bleController.setLocaleAndTTS('en-US', _selectedVoice);

    // 3. Speak the continuation message
    // ❌ Hardcoded English string
    await _speakInstruction('Selection saved. Moving to the sign up screen.');

    // 4. Continue to the Sign Up screen
    Get.offAll(() => const SignUpScreen());
  }

  // ----------------------------------------------------------------------
  // 🎨 UI Builders
  // ----------------------------------------------------------------------

  Widget _buildVoiceOption({
    required AssistantVoice voice,
    required String imagePath,
    required String checkmarkImagePath,
  }) {
    final bool isSelected = _selectedVoice == voice;
    final bool isFocused = _currentFocus == voice;

    // ✅ Background color: activeSelectionColor when selected, darkBackground otherwise
    final Color boxColor = isSelected ? activeSelectionColor.withOpacity(0.8) : darkBackground;

    // ✅ Border and Shadow logic
    Color borderColor = Colors.transparent;
    double borderWidth = 0;
    List<BoxShadow>? boxShadows;

    if (isSelected) {
      // Selected state
      borderColor = selectedBorderColor;
      borderWidth = 2.0;
      boxShadows = [
        BoxShadow(
          color: activeSelectionColor,
          blurRadius: 10,
          spreadRadius: 0,
        )
      ];
    } else if (isFocused) {
      // Focused state
      borderColor = accentColor;
      borderWidth = 3.0;
      boxShadows = [
        BoxShadow(
          color: accentColor.withOpacity(0.3),
          blurRadius: 10,
          spreadRadius: 2,
        ),
      ];
    }

    final Color fixedPlayIconColor = playIconColor;
    final bool isAnimating = isFocused;

    return GestureDetector(
      // 🔑 Direct tap: Selects the voice, updates TTS, and speaks confirmation.
      onTap: () async {
        await _handleVoiceSelection(voice); // Selects voice, updates TTS, and speaks confirmation
        setState(() => _currentFocus = AssistantVoice.none); // Moves focus to continue button
        await _speakFocusDescription(AssistantVoice.none); // Speaks continue button instructions
      },
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Transform.scale(
            scale: isAnimating ? _animation.value : 1.0,
            child: child,
          );
        },
        child: Container(
          width: 145,
          height: 240,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: boxColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: borderColor,
              width: borderWidth,
            ),
            boxShadow: boxShadows,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Layer to color the image background area orange when selected.
              if (isSelected)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    width: double.infinity,
                    height: 170,
                    decoration: const BoxDecoration(
                      color: activeSelectionColor,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                    ),
                  ),
                ),

              // 1. Character Image (120x120)
              Positioned(
                top: 30,
                child: Image.asset(
                  imagePath,
                  width: 120,
                  height: 120,
                  fit: BoxFit.contain,
                ),
              ),

              // 2. Play/Stop icons (at the bottom)
              Positioned(
                bottom: 25,
                left: 10,
                right: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Voice wave icon
                    Image.asset(
                      'assets/images/mingcute_voice_fill.png',
                      width: 28,
                      height: 28,
                      color: fixedPlayIconColor,
                    ),
                    const SizedBox(width: 20),
                    // Play icon
                    Image.asset(
                      'assets/images/icon_park_solid_play.png',
                      width: 28,
                      height: 28,
                      color: fixedPlayIconColor,
                    ),
                  ],
                ),
              ),

              // 3. Checkmark - appears only when selected
              if (isSelected)
                Positioned(
                  top: 15,
                  right: 15,
                  child: Image.asset(
                    checkmarkImagePath,
                    width: 28,
                    height: 28,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    // 🔑 Ensure the image file names used are the same in your assets folder
    const String maleImagePath = 'assets/images/male_assistant_icon.png';
    const String femaleImagePath = 'assets/images/female_assistant_icon.png';
    const String checkmarkImagePath = 'assets/images/lets_icons_check_fill.png';

    final double screenWidth = MediaQuery.of(context).size.width;

    return GestureDetector(
      onTapUp: (details) {
        final double x = details.globalPosition.dx;
        final TapSide side = (x < screenWidth / 2) ? TapSide.left : TapSide.right;
        _handleScreenTap(side);
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: backgroundGradient,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 2),

                  // 1. Main Title
                  Text(
                    // ❌ Hardcoded English text
                    'Choose a voice for your assistant',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: accentColor,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const Spacer(flex: 3),

                  // 2. Voice Options
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildVoiceOption(
                        voice: AssistantVoice.male,
                        imagePath: maleImagePath,
                        checkmarkImagePath: checkmarkImagePath,
                      ),
                      _buildVoiceOption(
                        voice: AssistantVoice.female,
                        imagePath: femaleImagePath,
                        checkmarkImagePath: checkmarkImagePath,
                      ),
                    ],
                  ),

                  const Spacer(flex: 5),

                  // 3. "Continue" Button
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      // ✅ Button is enabled only when a voice is selected
                      onPressed: (_selectedVoice != AssistantVoice.none)
                          ? _saveAndContinue
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor, // ✅ Fixed color #CA842B
                        foregroundColor: continueButtonTextColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'NeoSansArabic', // Keep the font family name
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                        shadowColor: accentColor, // ✅ Fixed shadow
                        elevation: 10, // ✅ Fixed elevation
                      ),
                      child: const Text('Continue'), // ❌ Hardcoded English text
                    ),
                  ),
                  const SizedBox(height: 25),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}