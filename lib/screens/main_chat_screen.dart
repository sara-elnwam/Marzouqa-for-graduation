// lib/screens/main_chat_screen.dart

import 'package:flutter/material.dart';
import '../services/ble_controller.dart';
import 'dart:async';
import 'settings_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ble_scan_screen.dart';
import 'glasses_screen.dart';
import 'bracelet_screen.dart';
import 'cane_screen.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import 'user_profile_screen.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'earpods_screen.dart';
import 'package:get/get.dart';
import '../widgets/common_bottom_nav_bar.dart';

const Color neonColor = Color(0xFFFFB267);
const Color darkSurface = Color(0xFF1C1C1C);
const Color darkBackground = Color(0xFF000000);
const Color onBackground = Colors.white;

class MainChatScreen extends StatefulWidget {
  const MainChatScreen({super.key});

  @override
  State<MainChatScreen> createState() => _MainChatScreenState();
}

class _MainChatScreenState extends State<MainChatScreen> {

  late BleController _bleController;

  String _geminiResponse = '';
  String _lastSpokenPrompt = '';
  bool _isAwaitingInput = false;

  // ✅ النصوص الثابتة الجديدة (Hardcoded English Strings)
  static const String _homeTitle = 'Home';
  static const String _devicesCount = 'Devices';
  static const String _statusListening = 'Listening... Lift your finger to stop recording';
  static const String _statusProcessing = 'Processing command...';
  static const String _welcomeMessage = 'Welcome to the main screen. Long press to speak a command.';
  static const String _recordingStarted = 'Recording started. Speak now.';
  static const String _noSpeechRecognized = 'No speech recognized. Long press and try again.';
  static const String _recordingStopped = 'Recording stopped. Processing command.';
  static const String _errorProcessing = 'An error occurred while processing your command.';
  static const String _speakPrompt = 'Long press the screen to issue a voice command.';
  static const String _lastResponsePrefix = 'The last response was: ';
  static const String _navSettings = 'Navigating to Settings screen.';
  static const String _navProfile = 'Navigating to User Profile screen.';
  static const String _navHome = 'You are already on the Home screen.';
  static const String _navigatingToPrefix = 'Navigating to the ';
  static const String _screenUnavailablePrefix = 'The ';
  static const String _screenUnavailableSuffix = ' screen is not available yet.';

  // ✅ تحديث قائمة الأجهزة لاستخدام نصوص إنجليزية ثابتة مباشرة
  final List<Map<String, dynamic>> _devices = [
    {
      'name': 'Glasses',
      'subtitle': 'Smart Glasses',
      'icon': MdiIcons.glasses,
      'screen_builder': () => GlassesScreen(),
      'original_key_segment': 'glasses',
    },
    {
      'name': 'Cane',
      'subtitle': 'Smart Cane',
      'icon': MdiIcons.slashForward,
      'screen_builder': () => const CaneScreen(),
      'original_key_segment': 'cane',
    },
    {
      'name': 'Bracelet',
      'subtitle': 'Assistance Bracelet',
      'icon': MdiIcons.watch,
      'screen_builder': () => BraceletScreen(),
      'original_key_segment': 'bracelet',
    },
    {
      'name': 'Earpods',
      'subtitle': 'Lumos Audio',
      'icon': FluentIcons.surface_earbuds_20_regular,
      'screen_builder': () => const EarpodsScreen(),
      'original_key_segment': 'earbuds',
    },
  ];

  @override
  void initState() {
    super.initState();

    _bleController = Get.find<BleController>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bleController.speak(_welcomeMessage);
    });
  }

  // ----------------------------------------------------------------------
  // 🎙️ STT & Voice Command Logic
  // ----------------------------------------------------------------------

  void _onLongPressStart() {
    if (_isAwaitingInput || _bleController.isListening) return;

    setState(() {
      _isAwaitingInput = true;
    });

    _bleController.speak(_recordingStarted);

    _bleController.startListening(
      onResult: (spokenText) async {
        if (mounted) {
          setState(() {
            _lastSpokenPrompt = spokenText;
            // 💡 تحسين: إذا كان هناك نص منطوق، نبدأ حالة المعالجة
            // وإلا، يتم التعامل مع عدم التعرف على الصوت
            if (spokenText.isNotEmpty) {
              _isAwaitingInput = true; // نضمن أنها لا تزال True لبدء المعالجة
            } else {
              _isAwaitingInput = false; // لا يوجد صوت، نعود لحالة الخمول
            }
          });

          if (spokenText.isNotEmpty) {
            _processVoiceCommand(spokenText);
          } else {
            _bleController.speak(_noSpeechRecognized);
            if (mounted) setState(() {
              _isAwaitingInput = false;
            });
          }
        }
      },
    );
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_bleController.isListening) {
      _bleController.stopListening(shouldSpeakStop: false);
      // 💡 تحسين: لا ننطق رسالة "التوقف عن التسجيل" إلا إذا كانت هناك عملية استماع حقيقية
      if (_isAwaitingInput) {
        // إذا كان _isAwaitingInput صحيحاً، فسننتظر النتيجة في _processVoiceCommand
        _bleController.speak(_recordingStopped);
      }
    }
  }

  Future<void> _processVoiceCommand(String query) async {
    // 💡 تحسين: نوقف أي نطق جارٍ حالياً
    _bleController.stop();

    try {
      final normalizedQuery = query.toLowerCase();

      // 🔑 رسالة الخطأ الثابتة المتوقعة من BleController عندما لا يكون الأمر أمر تنقل
      const String commandNotNavError = 'Navigation command not clear.';

      // 1. محاولة معالجة الأمر كتنقل (يتولى BleController النطق)
      final String navigationMessage = await _bleController.handleNavigationCommand(normalizedQuery);

      // إذا كانت الرسالة المُعادة ليست هي رسالة الخطأ المحددة، فهذا يعني أن الأمر عُولج كتنقل
      if (navigationMessage != commandNotNavError) {
        return; // التنقل تم أو تم النطق برسالة خطأ محددة
      }

      // 2. إذا لم يكن أمراً للتنقل، نرسله إلى Gemini للاستفسارات العامة (يتولى BleController النطق)
      String response = await _bleController.processVoiceCommand(query);

      if (mounted) {
        setState(() {
          _geminiResponse = response;
        });
      }
      // لا نحتاج لـ _bleController.speak(response); هنا، لأن processVoiceCommand يفترض أن يفعل ذلك داخليًا
      // لكن للتأكد من النطق بالرد في حال عدم نطق processVoiceCommand به، يمكن تركها:
      // await _bleController.speak(response);

    } catch (e) {
      if (mounted) {
        setState(() {
          _geminiResponse = 'Error processing command: ${e.toString()}';
        });
      }
      _bleController.speak(_errorProcessing);
    } finally {
      // 🔑 FIX: ضمان إعادة ضبط الحالة للعودة لاستقبال الأوامر الجديدة
      if (mounted) setState(() {
        _isAwaitingInput = false;
      });
    }
  }

  // ----------------------------------------------------------------------
  // ⚙️ Navigation Logic
  // ----------------------------------------------------------------------

  void _navigateToDevice(Map<String, dynamic> device) {
    final deviceName = device['name'] as String;

    final Widget Function()? screenBuilder = device['screen_builder'];

    if (screenBuilder != null) {
      _bleController.speak('$_navigatingToPrefix$deviceName');
      Get.to(screenBuilder);
    } else {
      _bleController.speak('$_screenUnavailablePrefix$deviceName$_screenUnavailableSuffix');
    }
  }

  void _goToSettings() {
    _bleController.speak(_navSettings);
    Get.to(() => const SettingsScreen());
  }

  void _goToProfile() {
    _bleController.speak(_navProfile);
    Get.to(() => const UserProfileScreen());
  }

  // ----------------------------------------------------------------------
  // 🎨 UI Helpers (Device Card)
  // ----------------------------------------------------------------------

  Widget _buildDeviceCard(BuildContext context, Map<String, dynamic> device) {
    final name = device['name'] as String;
    final subtitle = device['subtitle'] as String;
    final iconData = device['icon'] as IconData;
    final originalKeySegment = device['original_key_segment'] as String;

    Widget iconWidget = Icon(
      iconData,
      size: 35,
      color: neonColor,
      shadows: const [
        Shadow(blurRadius: 15.0, color: neonColor),
      ],
    );

    if (originalKeySegment == 'bracelet') {
      iconWidget = Transform.rotate(
        angle: 90 * pi / 180,
        child: iconWidget,
      );
    }

    if (originalKeySegment == 'earbuds') {
      iconWidget = Transform.rotate(
        angle: 15 * pi / 180,
        child: iconWidget,
      );
    }

    if (originalKeySegment == 'cane' && iconData == MdiIcons.slashForward) {
      iconWidget = Icon(
        iconData,
        size: 60,
        color: neonColor,
        shadows: const [
          Shadow(blurRadius: 15.0, color: neonColor),
        ],
      );
    }


    return GestureDetector(
      onTap: () => _navigateToDevice(device),
      child: Card(
        color: darkSurface.withOpacity(0.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.1), width: 0.5),
        ),
        clipBehavior: Clip.antiAlias,
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.all(18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  iconWidget,
                  const SizedBox(height: 5),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: onBackground,
                    ),
                  ),
                ],
              ),

              Center(
                child: Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: onBackground.withOpacity(0.7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------------
  // 🎨 Main Build
  // ----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {

    return GestureDetector(
      onLongPressStart: (_) => _onLongPressStart(),
      onLongPressEnd: _onLongPressEnd,
      onTap: () {
        if (_geminiResponse.isNotEmpty) {
          _bleController.speak('$_lastResponsePrefix$_geminiResponse');
        } else {
          _bleController.speak(_speakPrompt);
        }
      },
      child: Container(
        decoration: const BoxDecoration(
          color: darkBackground,
          image: DecorationImage(
            image: AssetImage('assets/images/background.jpg'),
            fit: BoxFit.cover,
            opacity: 1.0,
            alignment: Alignment(0.1, -0.2),
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,

          bottomNavigationBar: const CommonBottomNavBar(currentIndex: 0),

          body: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverList(
                    delegate: SliverChildListDelegate(
                      [
                        const SizedBox(height: 100),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0),
                          child: Text(
                            _homeTitle,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: onBackground,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0),
                          child: Text(
                            '${_devices.length} $_devicesCount',
                            style: TextStyle(
                              fontSize: 16,
                              color: onBackground.withOpacity(0.6),
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 15,
                        mainAxisSpacing: 15,
                        childAspectRatio: 0.85,
                      ),
                      delegate: SliverChildListDelegate(
                        _devices.map((device) {
                          return _buildDeviceCard(context, device);
                        }).toList(),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 20),
                  ),
                ],
              ),

              // شاشة التحميل/الاستماع العائمة (Gemini/STT status)
              GetBuilder<BleController>(
                init: _bleController,
                builder: (controller) {
                  final isListening = controller.isListening;
                  // 💡 تعديل حالة العرض لتشمل _isAwaitingInput أو isListening
                  if (_isAwaitingInput || isListening) {
                    return Container(
                      color: Colors.black.withOpacity(0.8),
                      constraints: const BoxConstraints.expand(),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: neonColor),
                            const SizedBox(height: 20),
                            Text(
                              isListening
                                  ? _statusListening
                              // 💡 عرض حالة المعالجة إذا لم يكن يستمع (بعد الانتهاء من STT)
                                  : _statusProcessing,
                              style: const TextStyle(color: Colors.white, fontSize: 18),
                            ),
                            if (controller.lastWords.isNotEmpty && isListening)
                              const SizedBox(height: 10),
                            if (controller.lastWords.isNotEmpty && isListening)
                              Text(
                                controller.lastWords,
                                style: const TextStyle(color: Colors.white70, fontSize: 14),
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}