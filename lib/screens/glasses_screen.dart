import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/ble_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'dart:ui'; // ✅ لا يزال مطلوبًا للـ BackdropFilter - إذا أردنا استخدامه في المستقبل أو لأغراض أخرى

import 'main_chat_screen.dart';
import 'bracelet_screen.dart';
import 'cane_screen.dart';
import 'gesture_config_screen.dart';
import '../widgets/common_bottom_nav_bar.dart';

const Color neonColor = Color(0xFFFFB267);
const Color darkSurface = Color(0xFF2D2929);
const Color onBackground = Colors.white;

const Color newDarkBackground = Color(0xFF211D1D);

const Color figmaCardBaseColor = Color(0xFF282424);
const Color figmaBorderColor = Color(0xFF3B3535);

const Color gradientColor1 = Color(0x1A212B44); // هذا اللون الشفاف سيساعد في التدرج
const Color gradientColor2 = Color(0xFF070915); // اللون الداكن في الأسفل

const Color figmaBottomNavBarColor = Color(0xFF151827);


class GlassesScreen extends StatefulWidget {
  const GlassesScreen({super.key});

  @override
  State<GlassesScreen> createState() => _GlassesScreenState();
}

class _GlassesScreenState extends State<GlassesScreen> {
  bool _isConnected = true;
  final String _batteryLevel = '36%';
  final String _timeRemaining = '3h 20m';

  bool _isAwaitingInput = false;
  String _lastSpokenPrompt = '';
  String _geminiResponse = '';

  late BleController _bleController;

  static const String _screenTitle = 'Smart Glasses';
  static const String _recordingStarted = 'Recording started. Speak your command.';
  static const String _recordingStopped = 'Recording stopped. Processing command.';
  static const String _noSpeechRecognized = 'No speech recognized. Long press and try again.';
  static const String _errorProcessing = 'An error occurred while processing your command.';
  static const String _welcomeMessage = 'You are now in the Smart Glasses screen. Long press to give a voice command.';
  static const String _speakPrompt = 'Long press the screen to issue a voice command.';
  static const String _lastResponsePrefix = 'The last response was: ';
  static const String _statusListening = 'Listening... Lift your finger to stop recording';
  static const String _statusProcessing = 'Processing command...';
  static const String _connectionStatus = 'Connection Status: ';
  static const String commandNotNavError = 'Navigation command not clear.';


  @override
  void initState() {
    super.initState();

    _bleController = Get.find<BleController>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bleController.speak(_welcomeMessage);
    });
  }

  void _onLongPressStart() {
    if (_isAwaitingInput || _bleController.isListening) return;

    setState(() {
      _isAwaitingInput = true;
      _geminiResponse = '';
    });

    _bleController.speak(_recordingStarted);

    _bleController.startListening(
      onResult: (spokenText) async {
        if (mounted) {
          setState(() {
            _lastSpokenPrompt = spokenText;
            if (spokenText.isNotEmpty) {
              _isAwaitingInput = true;
            } else {
              _isAwaitingInput = false;
            }
          });
        }

        if (spokenText.isNotEmpty) {
          _processVoiceCommand(spokenText);
        } else {
          _bleController.speak(_noSpeechRecognized);
          if (mounted) setState(() {
            _isAwaitingInput = false;
          });
        }
      },
    );
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (_bleController.isListening) {
      _bleController.stopListening(shouldSpeakStop: false);
      if (_isAwaitingInput) {
        _bleController.speak(_recordingStopped);
      }
    }
  }

  Future<void> _processVoiceCommand(String query) async {
    _bleController.stop();

    try {
      final normalizedQuery = query.toLowerCase();

      final String navigationMessage = await _bleController.handleNavigationCommand(normalizedQuery);

      if (navigationMessage != commandNotNavError) {
        return;
      }

      String response = await _bleController.processVoiceCommand(query);

      if (mounted) {
        setState(() {
          _geminiResponse = response;
        });
      }

    } catch (e) {
      if (mounted) {
        setState(() {
          _geminiResponse = 'Error processing command: ${e.toString()}';
        });
      }
      _bleController.speak(_errorProcessing);
    } finally {
      if (mounted) setState(() {
        _isAwaitingInput = false;
      });
    }
  }

  void _triggerEmergencyCall() async {
    const url = 'tel:911';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      _bleController.speak('Sorry, emergency call cannot be placed.');
    }
  }

  void _goToSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const GestureConfigScreen()),
    );
  }

  void _toggleConnection(BleController bleController) {
    setState(() {
      _isConnected = !_isConnected;
    });
    final status = _isConnected ? 'Connected' : 'Disconnected';
    bleController.speak('The connection status for Glasses has been changed to: $status.');
  }

  void _handleDoubleTap(BleController bleController) {
    bleController.speak('Returning to the Home Screen.');
    Navigator.of(context).pop();
  }


  @override
  Widget build(BuildContext context) {

    return GetBuilder<BleController>(
      init: _bleController,
      builder: (bleController) {

        final chatOverlay = Container(
          color: Colors.black.withOpacity(0.8),
          constraints: const BoxConstraints.expand(),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: neonColor),
                const SizedBox(height: 20),
                Text(
                  bleController.isListening
                      ? _statusListening
                      : _statusProcessing,
                  style: const TextStyle(color: onBackground, fontSize: 18),
                ),
                if (bleController.lastWords.isNotEmpty && bleController.isListening)
                  const SizedBox(height: 10),
                if (bleController.lastWords.isNotEmpty && bleController.isListening)
                  Text(
                    bleController.lastWords,
                    style: TextStyle(color: onBackground.withOpacity(0.7), fontSize: 14),
                  ),
              ],
            ),
          ),
        );


        return GestureDetector(
          onLongPressStart: (_) => _onLongPressStart(),
          onLongPressEnd: _onLongPressEnd,
          onDoubleTap: () => _handleDoubleTap(bleController),
          onTap: () {
            if (_geminiResponse.isNotEmpty) {
              bleController.speak('$_lastResponsePrefix$_geminiResponse');
            } else {
              bleController.speak(_speakPrompt);
            }
          },
          child: Scaffold(
            backgroundColor: newDarkBackground,
            // 🚨 تمرير شريط التنقل المعدَّل
            bottomNavigationBar: const CommonBottomNavBar(
              currentIndex: 0,
              backgroundColor: figmaBottomNavBarColor,
            ),
            body: Stack(
              children: [
                // 🛑 الصورة الرئيسية: حادة، ومحركّة قليلاً لليمين وللأعلى
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/images/glasses.jpg'),
                        fit: BoxFit.cover,
                        alignment: Alignment(-0.5, -1.3),
                      ),
                    ),
                  ),
                ),

                // 🚨 إضافة التدرج اللوني في الجزء السفلي فقط لدمج الصورة مع شريط التنقل
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: MediaQuery.of(context).size.height * 0.5, // يبدأ التغميق من النصف تقريباً
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            gradientColor1.withOpacity(0.6), // بداية التغميق باللون #212B441A
                            gradientColor2, // اللون الداكن بالكامل #070915
                            figmaBottomNavBarColor, // اللون الداكن لشريط التنقل #151827
                          ],
                          stops: const [0.0, 0.4, 0.8, 1.0], // توزيع التدرج
                        ),
                      ),
                    ),
                  ),
                ),


                // الأيقونات العلوية
                Positioned(
                  top: 50,
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        child: const Icon(Icons.arrow_back_ios, color: onBackground, size: 24),
                      ),
                      const Text(
                        _screenTitle,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: onBackground),
                      ),
                      InkWell(
                        onTap: _goToSettings,
                        child: const  Icon(Icons.notifications_none,),
                      ),
                    ],
                  ),
                ),

                // بوكس حالة النظارة
                Positioned(
                  top: 457.0,
                  left: 35.0, // ✅ تم تغيير الـ left إلى 35.0 حسب الطلب
                  child: Container(
                    width: 272.0,
                    height: 240.0,
                    padding: const EdgeInsets.symmetric(horizontal: 25.0, vertical: 30.0),
                    decoration: BoxDecoration(
                      // 🔑 تم استخدام اللون المطلوب #28242466
                      color: const Color(0x66282424),
                      borderRadius: BorderRadius.circular(24.0),
                      // ❌ تم إزالة الـ border لجعلها بدون حدود
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _batteryLevel,
                              textAlign: TextAlign.left,
                              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: onBackground),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Estimated time remaining: $_timeRemaining',
                              textAlign: TextAlign.left,
                              style: TextStyle(fontSize: 14, color: onBackground.withOpacity(0.8)),
                            ),
                            const SizedBox(height: 35),
                          ],
                        ),

                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _isConnected ? 'On' : 'Off',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    color: onBackground,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Switch(
                                  value: _isConnected,
                                  onChanged: (val) => _toggleConnection(bleController),
                                  activeTrackColor: neonColor,
                                  activeThumbColor: Colors.black,
                                  inactiveTrackColor: Colors.black.withOpacity(0.5),
                                  inactiveThumbColor: Colors.black,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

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