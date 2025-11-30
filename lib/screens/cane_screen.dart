import 'package:flutter/material.dart';
import '../services/ble_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'dart:ui';
import 'package:get/get.dart';

import 'main_chat_screen.dart';
import 'glasses_screen.dart';
import 'bracelet_screen.dart';
import 'gesture_config_screen.dart';
import 'earpods_screen.dart';
import '../widgets/common_bottom_nav_bar.dart';

const Color neonColor = Color(0xFFFFB267);
const Color darkSurface = Color(0xFF242020);
const Color darkBackground = Color(0xFF141318);

const Color generalTextColor = Color(0xFFCCCCCC);
const Color batteryPercentageColor = Color(0xFFFFFFFF);

class CustomOrangeSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const CustomOrangeSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Container(
        width: 60.0,
        height: 32.0,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18.0),
          color: value ? neonColor : darkSurface,
          border: Border.all(
            color: value ? neonColor : generalTextColor.withOpacity(0.3),
            width: 1.5,
          ),
        ),
        child: Stack(
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5.0),
              child: Container(
                width: 22.0,
                height: 22.0,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? darkBackground : generalTextColor.withOpacity(0.8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CaneScreen extends StatefulWidget {
  const CaneScreen({super.key});

  @override
  State<CaneScreen> createState() => _CaneScreenState();
}

class _CaneScreenState extends State<CaneScreen> {
  bool _isDeviceOn = true;
  final String _batteryLevel = '36%';
  final String _timeRemaining = '3h 20m';

  bool _isAwaitingInput = false;
  String _lastSpokenPrompt = '';

  late BleController _bleController;

  @override
  void initState() {
    super.initState();
    _bleController = Get.find<BleController>();
    Future.delayed(Duration.zero, () {
      _speakWelcome(_bleController);
    });
  }

  void _speakWelcome(BleController controller) {
    controller.speak('You are now in the Smart Cane screen. Battery level is $_batteryLevel, with an estimated $_timeRemaining remaining.');
  }

  // ----------------------------------------------------------------------
  // 🗣️ Unified Voice Interaction Functions
  // ----------------------------------------------------------------------

  void _onLongPressStart() {
    if (!_isDeviceOn) {
      _bleController.speak('The Smart Cane is currently turned off. Please switch it on to use voice commands.');
      return;
    }
    if (_isAwaitingInput || _bleController.isListening) return;

    setState(() {
      _isAwaitingInput = true;
    });

    _bleController.speak('Listening to you. Speak now.');

    _bleController.startListening(
      onResult: (spokenText) => _handleVoiceInput(spokenText),
    );
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_bleController.isListening) {
      _bleController.stopListening(shouldSpeakStop: false);
      _bleController.speak('Processing command.');
    }
  }

  void _handleVoiceInput(String text) async {
    if (text.isEmpty) {
      _bleController.speak('Command not recognized. Please try again.');
      setState(() {
        _isAwaitingInput = false;
      });
      return;
    }

    setState(() {
      _isAwaitingInput = true;
      _lastSpokenPrompt = text;
    });

    await _bleController.speak('Processing your command now.');

    final bool isNavigation = await _handleCommand(_bleController, text);

    if (!isNavigation) {
      // If the command wasn't navigation, send it to Gemini
      await _bleController.getGeminiResponse(text);
    }

    setState(() {
      _isAwaitingInput = false;
    });
  }

  Future<bool> _handleCommand(BleController bleController, String command) async {
    final normalizedCommand = command.toLowerCase().trim();
    bool isNavigation = false;

    void navigateTo(Widget screen, String name) async {
      await bleController.speak('Navigating to the $name screen.');
      Get.off(() => screen);
      isNavigation = true;
    }

    if (normalizedCommand.contains('glasses')) {
      navigateTo(const GlassesScreen(), 'Glasses');
    } else if (normalizedCommand.contains('bracelet')) {
      navigateTo(const BraceletScreen(), 'Bracelet');
    } else if (normalizedCommand.contains('earpods')) {
      navigateTo(const EarpodsScreen(), 'Earpods');
    } else if (normalizedCommand.contains('cane') || normalizedCommand.contains('stick')) {
      bleController.speak('You are already on the Smart Cane screen.');
      isNavigation = true;
    } else if (normalizedCommand.contains('home') || normalizedCommand.contains('main')) {
      await bleController.speak('Returning to the Home screen.');
      Get.back();
      isNavigation = true;
    } else if (normalizedCommand.contains('settings') || normalizedCommand.contains('configuration')) {
      await bleController.speak('Navigating to the Settings screen.');
      _goToSettings();
      isNavigation = true;
    } else if (normalizedCommand.contains('emergency') || normalizedCommand.contains('911') || normalizedCommand.contains('help')) {
      _triggerEmergencyCall(bleController);
      isNavigation = true;
    }

    return isNavigation;
  }

  void _triggerEmergencyCall(BleController bleController) async {
    const url = 'tel:911';
    if (await launchUrl(Uri.parse(url))) {
      bleController.speak('Initiating emergency call to 911.');
    } else {
      bleController.speak('Emergency call failed. The action could not be completed.');
    }
  }

  void _goToSettings() {
    Get.to(() => const GestureConfigScreen());
  }

  void _toggleDevice(bool value) {
    setState(() {
      _isDeviceOn = value;
    });
    final status = _isDeviceOn ? 'On' : 'Off';
    _bleController.speak('The Smart Cane is now turned $status.');
  }

  void _handleDoubleTap() {
    _bleController.speak('Returning to the Home screen.');
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final estimatedTimeStyle = TextStyle(
      fontSize: 14,
      color: generalTextColor.withOpacity(0.8),
      fontFamily: 'Manrope',
    );

    return GetBuilder<BleController>(
      builder: (bleController) {
        final chatOverlay = Container(
          color: Colors.black.withOpacity(0.7),
          constraints: const BoxConstraints.expand(),
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: darkSurface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: neonColor),
                  const SizedBox(height: 20),
                  Text(
                    bleController.isListening
                        ? 'Listening to you...'
                        : 'Processing command...',
                    style: const TextStyle(color: generalTextColor, fontSize: 18),
                  ),
                ],
              ),
            ),
          ),
        );

        return GestureDetector(
          onTap: () => bleController.speak(_isDeviceOn ? 'Cane status is On. Battery is $_batteryLevel.' : 'Cane status is Off.'),
          onLongPressStart: (_) => _onLongPressStart(),
          onLongPressEnd: _onLongPressEnd,
          onDoubleTap: () => _handleDoubleTap(),

          child: Scaffold(
            bottomNavigationBar: CommonBottomNavBar(currentIndex: 0),
            body: Stack(
              children: [
                // 1. Background Image
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/cane.jpg',
                    fit: BoxFit.cover,
                  ),
                ),

                // 3. Navigation/Title Bar
                Positioned(
                  top: screenHeight * 0.07,
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: () => Get.back(),
                        child: const Icon(Icons.arrow_back_ios, color: generalTextColor, size: 24),
                      ),
                      const Text(
                        'Smart Cane',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: generalTextColor,
                          fontFamily: 'Manrope',
                        ),
                      ),
                      const Icon(Icons.notifications_none, color: generalTextColor, size: 24),
                    ],
                  ),
                ),

                // 4. Main Card
                Positioned(
                  top: screenHeight * 0.15,
                  right: 20,
                  child: SizedBox(
                    width: 230,
                    height: 190,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24.0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                        decoration: BoxDecoration(
                          color: darkSurface.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(24.0),
                          border: Border.all(color: generalTextColor.withOpacity(0.1), width: 1),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _batteryLevel,
                              textAlign: TextAlign.left,
                              style: const TextStyle(fontSize: 55, fontWeight: FontWeight.bold, color: batteryPercentageColor, fontFamily: 'Manrope'),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Estimated time remaining: $_timeRemaining',
                              style: estimatedTimeStyle,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _isDeviceOn ? 'On' : 'Off',
                                  style: const TextStyle(
                                    color: generalTextColor,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Manrope',
                                  ),
                                ),
                                CustomOrangeSwitch(
                                  value: _isDeviceOn,
                                  onChanged: _toggleDevice,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 5. Loading/Listening Overlay
                if (_isAwaitingInput || bleController.isListening)
                  chatOverlay,
              ],
            ),
          ),
        );
      },
    );
  }
}