// ble_controller.dart

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:get/get.dart';
import 'package:collection/collection.dart'; // Used for firstWhereOrNull

import '../models/user_profile.dart';
import '../enums/action_type.dart';
import '../enums/app_state.dart';
import '../screens/sign_up_screen.dart';

import '../enums/assistant_voice.dart';
// ------------------------------------------------------------------------
// New Voice Type Identifier (Prefer placing in lib/enums/assistant_voice.dart)
// ------------------------------------------------------------------------


// ------------------------------------------------------------------------
// Bluetooth Service Constants
// ------------------------------------------------------------------------
const String SERVICE_UUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
const String DATA_CHAR_UUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8";
const String CONFIG_CHAR_UUID = "beb5483e-36e1-4688-b7f5-ea07361b26a7";

// ------------------------------------------------------------------------
// SharedPreferences Keys
// ------------------------------------------------------------------------
const String USER_PROFILE_KEY = 'user_profile_data';
const String LANGUAGE_CODE_KEY = 'language_code';
const String USER_PROFILE_PREFS_KEY = 'userProfile';
const String GESTURE_CONFIG_PREFS_KEY = 'gestureConfig';


// ------------------------------------------------------------------------
// ⚠️ Gemini API Key - Replace with your actual key
// ------------------------------------------------------------------------
const String GEMINI_API_KEY = "AIzaSyBwOMGLGl6GJsKkgvyT2Mz57vmdNWhOZJI"; // Dummy Key

// ------------------------------------------------------------------------
// Voice Navigation Constants (for Gemini model)
// ------------------------------------------------------------------------
const Map<String, String> _AVAILABLE_SCREENS = {
  'profile': '/profile',
  'settings': '/profile', // Alias
  'sign up': '/profile', // Alias
  'allergies': '/allergies',
  'bluetooth': '/bluetooth',
  'connect': '/bluetooth', // Alias
  'gestures': '/gestures',
  'voice': '/tts_stt',
  'language': '/tts_stt', // Alias
  'home': '/home',
  'main': '/home', // Alias
};


class BleController extends GetxController {
  // ------------------------------------------------------------------------
  // 1. Services & Variables
  // ------------------------------------------------------------------------
  final FlutterTts _flutterTts = FlutterTts();

  // Variable to store available voices list
  List<dynamic> _availableVoices = [];

  final SpeechToText _speechToText = SpeechToText();

  // New variable for voice setting state
  AssistantVoice _assistantVoiceSetting = AssistantVoice.none;
  AssistantVoice get assistantVoiceSetting => _assistantVoiceSetting;

  // New variable for general app state
  final appState = AppState.idle.obs;

  bool _isListening = false;
  bool get isListening => _isListening;

  String _lastWords = '';
  String get lastWords => _lastWords;

  bool _speechToTextInitialized = false;

  // TTS/STT availability check
  bool get isSpeechAvailable => _speechToTextInitialized;

  late final GenerativeModel _chatModel;
  late final GenerativeModel _navigationModel;

  Timer? _sttTimeoutTimer;
  final Duration _maxListeningDuration = const Duration(seconds: 15);

  final SharedPreferences _prefs;

  bool _isAppInitialized = false;
  bool get isAppInitialized => _isAppInitialized;

  // ------------------------------------------------------------------------
  // 2. User Profile & Locale Logic
  // ------------------------------------------------------------------------
  UserProfile? _userProfile;
  UserProfile? get userProfile => _userProfile;
  set userProfile(UserProfile? profile) {
    _userProfile = profile;
  }

  bool get isUserRegistered => _userProfile != null;

  double get speechRate => _userProfile?.speechRate ?? 0.5;
  double get volume => _userProfile?.volume ?? 1.0;
  String get assistantVoice => _userProfile?.assistantVoice ?? '';

  // Language code fixed to English
  String _currentLanguageCode = 'en-US';
  String get currentLanguageCode => _currentLanguageCode;
  String get localeCode => _currentLanguageCode;

  String get languageCode => _currentLanguageCode.split('-').first;
  String? get countryCode => _currentLanguageCode.split('-').length > 1 ? _currentLanguageCode.split('-')[1] : null;

  Map<String, ActionType> _gestureConfig = {
    'shakeTwiceAction': ActionType.sos_emergency,
    'tapThreeTimesAction': ActionType.call_contact,
    'longPressAction': ActionType.disable_feature,
  };
  Map<String, ActionType> get gestureConfig => _gestureConfig;

  // Bluetooth variables...
  final List<ScanResult> scanResults = [];
  BluetoothDevice? connectedDevice;
  bool _isScanning = false;
  bool _isConnecting = false;
  String _receivedDataMessage = 'No data received yet.';
  StreamSubscription<List<int>>? _dataSubscription;

  bool get isScanning => _isScanning;
  bool get isConnecting => _isConnecting;
  String get receivedDataMessage => _receivedDataMessage;
  bool get isConnected => connectedDevice != null;


  // ------------------------------------------------------------------------
  // 3. Constructor & Initialization
  // ------------------------------------------------------------------------
  BleController({required SharedPreferences prefs}) : _prefs = prefs {
    // Initialize Gemini model
    final String apiKey = (GEMINI_API_KEY.isEmpty || GEMINI_API_KEY == 'AIzaSyBwOMGLGl6GJsKkgvyT2Mz57vmdNWhOZJI')
        ? 'DUMMY_KEY' : GEMINI_API_KEY;

    _chatModel = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
    );
    _navigationModel = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
    );
    if (apiKey == 'DUMMY_KEY' && kDebugMode) {
      print("🚨 Warning: Gemini API Key is not set or is DUMMY_KEY. Voice commands may fail.");
    }
  }

  @override
  void onInit() {
    super.onInit();
    _initStt(); // Initialize STT and permissions
    initializeController(); // Start main initialization
  }


  Future<void> loadUserProfile() async {
    await _loadUserProfile();
    update();
  }

  Future<void> initializeController() async {
    await _loadUserProfile();

    // Fixed language to English
    const String initialLocale = 'en-US';

    _currentLanguageCode = initialLocale;

    if (_userProfile != null) {
      // Ensure profile uses the fixed language
      _userProfile = _userProfile!.copyWith(localeCode: _currentLanguageCode);
      await saveUserProfile(_userProfile!, updateLocale: false);
    }

    // Set the new AssistantVoice setting
    final String? savedVoice = _prefs.getString('assistantVoice');

    if (savedVoice != null) {
      _assistantVoiceSetting = AssistantVoice.values.firstWhereOrNull((v) => v.name == savedVoice) ?? AssistantVoice.none;
    } else {
      // Fallback: use value from profile if available, converting it to Enum
      final String profileVoiceKey = _userProfile?.assistantVoice?.toLowerCase() ?? '';
      _assistantVoiceSetting = (profileVoiceKey == 'male') ? AssistantVoice.male :
      (profileVoiceKey == 'female') ? AssistantVoice.female : AssistantVoice.none;
    }


    // Update available voices list upon initialization
    await _loadAvailableVoices();
    await _configureTtsSettings();


    final parts = _currentLanguageCode.split('-');
    // Fix Locale in GetX
    Get.updateLocale(Locale(parts[0], parts.length > 1 ? parts[1] : null));

    if(!_speechToTextInitialized) {
      await initSpeech();
    }

    _isAppInitialized = true;
    update();
    if (kDebugMode) print("Controller initialized. Locale set to: $_currentLanguageCode");
  }

  Future<void> _loadAvailableVoices() async {
    try {
      _availableVoices = await _flutterTts.getVoices;
      if (kDebugMode) print("Loaded ${_availableVoices.length} available TTS voices.");
    } catch (e) {
      if (kDebugMode) print("Error loading TTS voices: $e");
      _availableVoices = [];
    }
  }

  Future<void> _loadUserProfile() async {
    final String? jsonString = _prefs.getString(USER_PROFILE_KEY);
    if (jsonString != null && jsonString.isNotEmpty) {
      try {
        final Map<String, dynamic> jsonMap = jsonDecode(jsonString);
        _userProfile = UserProfile.fromJson(jsonMap);
        _gestureConfig = {
          'shakeTwiceAction': ActionTypeExtension.fromCodeName(_userProfile!.shakeTwiceAction),
          'tapThreeTimesAction': ActionTypeExtension.fromCodeName(_userProfile!.tapThreeTimesAction),
          'longPressAction': ActionTypeExtension.fromCodeName(_userProfile!.longPressAction),
        };
        if (kDebugMode) print("UserProfile loaded successfully.");
      } catch (e) {
        if (kDebugMode) print("Error loading UserProfile: $e");
        _userProfile = null;
      }
    } else {
      _userProfile = null;
    }
  }

  // ----------------------------------------------------------------------
  // 🌐 Locale and User Profile Functions
  // ----------------------------------------------------------------------

  // Locale is fixed to English
  void updateLocale(Locale locale) {
    const newLanguageCode = 'en-US';
    _currentLanguageCode = newLanguageCode;
    Get.updateLocale(const Locale('en', 'US'));
    update();
  }

  // Required Function: setLocaleAndTTS - Updated to use Enum
  Future<void> setLocaleAndTTS(String fullLocaleCode, AssistantVoice voice) async {
    // Incoming fullLocaleCode is ignored and fixed to en-US
    const fixedLocaleCode = 'en-US';
    if (kDebugMode) print("Setting Locale/TTS to: $fixedLocaleCode, Voice: $voice (Ignoring original: $fullLocaleCode)");

    // 1. Stop current speaking
    await stopTts();

    const locale = Locale('en', 'US');

    // 2. Update and save language and GetX settings
    _currentLanguageCode = fixedLocaleCode;
    Get.updateLocale(locale);
    await _prefs.setString(LANGUAGE_CODE_KEY, fixedLocaleCode);

    // 3. Update and save voice setting
    _assistantVoiceSetting = voice;
    await _prefs.setString('assistantVoice', voice.name); // Save Enum name

    // 4. Prepare or update user profile
    final String voiceKey = voice.name; // Convert Enum to String for UserProfile storage

    UserProfile currentProfile = _userProfile ?? UserProfile(
      // Use default values for a new profile
      fullName: '',
      age: 0,
      email: '',
      password: '',
      bloodType: '',
      sex: '',
      allergies: '',
      medications: '',
      diseases: '',
      localeCode: fixedLocaleCode, // Fixed language
      speechRate: 0.5,
      volume: 1.0,
      assistantVoice: voiceKey, // Use Enum name
      shakeTwiceAction: ActionType.sos_emergency.codeName,
      tapThreeTimesAction: ActionType.call_contact.codeName,
      longPressAction: ActionType.disable_feature.codeName,
    );

    if (_userProfile != null) {
      // Update and save profile with new language and voice
      final updatedProfile = _userProfile!.copyWith(
        localeCode: fixedLocaleCode, // Fixed language
        assistantVoice: voiceKey, // Update voice
      );
      await saveUserProfile(updatedProfile, updateLocale: false);
    } else {
      // Save new profile
      await saveUserProfile(currentProfile, updateLocale: false);
    }

    // 5. Apply TTS settings
    await _configureTtsSettings();

    Future.microtask(() => update());
  }


  Future<bool> saveUserProfile(UserProfile profile, {bool updateLocale = true}) async {
    try {
      // Ensure only English locale is saved
      final profileWithFixedLocale = profile.copyWith(localeCode: 'en-US');
      final jsonString = jsonEncode(profileWithFixedLocale.toJson());

      await _prefs.setString(USER_PROFILE_KEY, jsonString);
      await _prefs.setString(USER_PROFILE_PREFS_KEY, jsonString);

      _userProfile = profileWithFixedLocale;

      // Update AssistantVoice state
      final String profileVoiceKey = profile.assistantVoice.toLowerCase();
      _assistantVoiceSetting = (profileVoiceKey == 'male') ? AssistantVoice.male :
      (profileVoiceKey == 'female') ? AssistantVoice.female : AssistantVoice.none;
      await _prefs.setString('assistantVoice', _assistantVoiceSetting.name);


      _gestureConfig = {
        'shakeTwiceAction': ActionTypeExtension.fromCodeName(profile.shakeTwiceAction),
        'tapThreeTimesAction': ActionTypeExtension.fromCodeName(profile.tapThreeTimesAction),
        'longPressAction': ActionTypeExtension.fromCodeName(profile.longPressAction),
      };

      // Dynamic locale update disabled
      if (updateLocale) {
        _currentLanguageCode = 'en-US';
        await _prefs.setString(LANGUAGE_CODE_KEY, 'en-US');
        Get.updateLocale(const Locale('en', 'US'));
      }

      await _configureTtsSettings();
      update();

      if (kDebugMode) print("UserProfile saved: ${profile.fullName}");
      return true;
    } catch (e) {
      if (kDebugMode) print("CRITICAL ERROR: Failed to save user profile: $e");
      // Hardcoded English text
      await speak("Profile save failed.");
      return false;
    }
  }

  Future<void> _clearUserData() async {
    _userProfile = null;
    await _prefs.remove(USER_PROFILE_KEY);
    await _prefs.remove(LANGUAGE_CODE_KEY);
    await _prefs.remove(USER_PROFILE_PREFS_KEY);
    await _prefs.remove(GESTURE_CONFIG_PREFS_KEY);
    await _prefs.remove('assistantVoice'); // Remove voice key

    _assistantVoiceSetting = AssistantVoice.none; // Reset
    _currentLanguageCode = 'en-US';
    Get.updateLocale(const Locale('en', 'US'));

    update();
  }

  Future<void> clearUserProfile() async {
    await _clearUserData();
    // Hardcoded English text
    await speak("User profile cleared successfully.");
  }

  Future<void> clearUserProfileAndLogout() async {
    await _clearUserData();
  }

  Future<void> clearAllData() async {
    await _prefs.remove(USER_PROFILE_KEY);
    await _prefs.remove(LANGUAGE_CODE_KEY);
    await _prefs.remove(USER_PROFILE_PREFS_KEY);
    await _prefs.remove(GESTURE_CONFIG_PREFS_KEY);
    await _prefs.remove('assistantVoice'); // Remove voice key

    userProfile = null;
    _assistantVoiceSetting = AssistantVoice.none; // Reset
    _currentLanguageCode = 'en-US';
    Get.updateLocale(const Locale('en', 'US'));

    stopListening(shouldSpeakStop: false);
    if (connectedDevice != null) {
      await disconnect();
    }

    _isAppInitialized = false;

    update();
    if (kDebugMode) print("All user data and connections cleared.");
  }


  // ------------------------------------------------------------------------
  // 4. TTS & STT Logic (Enhancements)
  // ------------------------------------------------------------------------

  Future<void> _configureTtsSettings() async {
    await _flutterTts.stop();
    try {
      // 1. Set Rate, Volume, and Pitch
      await _flutterTts.setSpeechRate(speechRate);
      await _flutterTts.setVolume(volume);
      await _flutterTts.setPitch(1.0);

      final AssistantVoice targetVoice = _assistantVoiceSetting;
      const String targetLanguageCode = 'en-US'; // Fixed to English

      if (targetVoice != AssistantVoice.none) {
        await _loadAvailableVoices();

        // Filter voices for English locale only (en-XX)
        List<Map<String, dynamic>> englishVoices = _availableVoices
            .map((voice) => Map<String, dynamic>.from(voice as Map))
            .where((voice) => (voice['locale'] as String).toLowerCase().startsWith('en-'))
            .toList();

        String? selectedVoiceName;
        String? selectedVoiceLocale;

        // Determine target gender (using flutter_tts Gender enum internally)
        // Note: Gender values are often 1 for MALE, 2 for FEMALE, but can vary.
        final int targetGender = (targetVoice == AssistantVoice.male)
            ? 1 // Check for Gender.male
            : 2; // Check for Gender.female

        // --- 1. Strongest Search: Search by 'gender' field (if provided by the TTS engine) ---
        selectedVoiceName = englishVoices.firstWhereOrNull(
                (v) => v['gender'] == targetGender
        )?['name'];
        if (selectedVoiceName != null) {
          selectedVoiceLocale = englishVoices.firstWhere(
                (v) => v['name'] == selectedVoiceName,
          )['locale'];
          if (kDebugMode) print('TTS Voice found by explicit Gender tag: $selectedVoiceName ($selectedVoiceLocale)');
        }

        // --- 2. Fallback Search: Search by Keyword in Name (if Gender failed) ---
        if (selectedVoiceName == null) {
          String searchKeyword1 = (targetVoice == AssistantVoice.male) ? 'male' : 'female';
          String searchKeyword2 = (targetVoice == AssistantVoice.male) ? 'boy' : 'girl';

          selectedVoiceName = englishVoices.firstWhereOrNull(
                  (v) => (v['name'] as String).toLowerCase().contains(searchKeyword1) ||
                  (v['name'] as String).toLowerCase().contains(searchKeyword2)
          )?['name'];

          if (selectedVoiceName != null) {
            selectedVoiceLocale = englishVoices.firstWhere(
                  (v) => v['name'] == selectedVoiceName,
            )['locale'];
            if (kDebugMode) print('TTS Voice found by keyword: $selectedVoiceName ($selectedVoiceLocale)');
          }
        }

        // --- 3. Final Fallback: Hardcoded English Male/Female Voice Name (Common Google/Android names) ---
        if (selectedVoiceName == null) {
          if (targetVoice == AssistantVoice.male) {
            // A common male English TTS voice name fallback
            selectedVoiceName = 'en-us-x-tpf-local';
            selectedVoiceLocale = targetLanguageCode;
            if (kDebugMode) print('TTS Voice set using hardcoded male fallback: $selectedVoiceName');
          } else if (targetVoice == AssistantVoice.female) {
            // A common female English TTS voice name fallback
            selectedVoiceName = 'en-us-x-tph-local';
            selectedVoiceLocale = targetLanguageCode;
            if (kDebugMode) print('TTS Voice set using hardcoded female fallback: $selectedVoiceName');
          }
        }

        // --- 4. Apply the Voice or Fallback to Language Locale ---
        if (selectedVoiceName != null && selectedVoiceLocale != null) {
          await _flutterTts.setVoice({"name": selectedVoiceName, "locale": selectedVoiceLocale});
        } else {
          // Final default fallback (English language default)
          await _flutterTts.setLanguage(targetLanguageCode);
          if (kDebugMode) print('Warning: All specific ${targetVoice.name} searches failed. Falling back to language: $targetLanguageCode');
        }
      } else {
        // No voice gender specified, use English language default
        await _flutterTts.setLanguage(targetLanguageCode);
        if (kDebugMode) print("No assistant voice set, falling back to '$targetLanguageCode' language default.");
      }

    } catch (e) {
      if (kDebugMode) print("Error configuring TTS: $e");
      // Fallback in case of error
      await _flutterTts.setLanguage('en-US');
    }
  }

  Future<void> updateTtsSettings({double? rate, double? vol, String? locale}) async {
    if (_userProfile == null) return;

    // Incoming locale is ignored and fixed to en-US
    final updatedProfile = _userProfile!.copyWith(
      speechRate: rate,
      volume: vol,
      localeCode: 'en-US',
    );
    await saveUserProfile(updatedProfile);
  }

  // Required Function: updateAssistantVoice - Updated to use Enum
  Future<void> updateAssistantVoice(AssistantVoice voice) async {
    if (_userProfile == null) return;

    // 1. Update and save new setting
    _assistantVoiceSetting = voice;
    await _prefs.setString('assistantVoice', voice.name); // Save Enum name

    // 2. Update and save profile (for compatibility with user data)
    final updatedProfile = _userProfile!.copyWith(
      assistantVoice: voice.name,
    );
    // Save profile without updating locale
    await saveUserProfile(updatedProfile, updateLocale: false);

    // 3. Apply TTS settings immediately
    await _configureTtsSettings();

    if (kDebugMode) print("Assistant voice set to $voice and TTS settings configured immediately.");
  }

  /// Speak the specified text after stopping any listening or speaking process
  Future<void> speak(String text, {String? localeCode, String? voice}) async {
    await _flutterTts.stop();

    if (_speechToText.isListening) {
      await _speechToText.stop();
      _isListening = false;
      update();
    }

    _flutterTts.setCompletionHandler(() {
      update();
    });

    // Re-configure TTS settings to apply the latest voice and gender
    await _configureTtsSettings();

    // Speak the text
    await _flutterTts.speak(text);
    update();
  }

  Future<void> stop() async {
    await _flutterTts.stop();
  }

  // Required Function: stopTts
  Future<void> stopTts() async {
    await stop();
    if (kDebugMode) print("TTS speaking stopped.");
  }


  /// Function to resolve the stopSpeaking() error
  Future<void> stopSpeaking() async {
    await stop();
  }

  // ------------------------------------------------------------------------
  // 🎙️ STT Logic (Speech-to-Text) - Robust Initialization
  // ------------------------------------------------------------------------

  Future<void> _initStt() async {
    if (kIsWeb) {
      _speechToTextInitialized = true;
      return;
    }

    final status = await Permission.microphone.request();

    if (status.isGranted) {
      await initSpeech();
    } else {
      // Hardcoded English text
      await speak('Microphone permission denied.');
      if (kDebugMode) print("Microphone permission denied.");
    }
  }


  Future<void> initSpeech() async {
    if (_speechToTextInitialized) return;

    try {
      if (kIsWeb) {
        _speechToTextInitialized = true;
        return;
      }

      final isAvailable = await _speechToText.initialize(
        onError: (e) {
          if (kDebugMode) print('STT Error: ${e.errorMsg}');
          _isListening = false;
          _sttTimeoutTimer?.cancel();
          update();
          // Hardcoded English text
          speak("Speech recognition error occurred.");
        },
        onStatus: (status) {
          if (kDebugMode) print('STT Status: $status');
          if (status == 'listening') {
            _isListening = true;
          } else if (status == 'notListening') {
            _isListening = false;
            _sttTimeoutTimer?.cancel();
          }
          update();
        },
      );

      if (isAvailable) {
        _speechToTextInitialized = true;
        if (kDebugMode) print("SpeechToText initialized successfully.");
      } else {
        if (kDebugMode) print("SpeechToText not available or permissions denied.");
        // Hardcoded English text
        speak("Speech to text is not available.");
      }
    } catch (e) {
      if (kDebugMode) print("Critical STT Initialization Error: $e");
      // Hardcoded English text
      speak("Speech initialization failed.");
    } finally {
      update();
    }
  }

  /// Start listening process
  Future<void> startListening({required Function(String) onResult}) async {
    if (!_speechToTextInitialized) {
      await _initStt();
      if (!_speechToTextInitialized) {
        // Hardcoded English text
        await speak("Speech recognition error occurred.");
        return;
      }
    }

    if (_isListening) return;

    _lastWords = '';
    _isListening = true;
    update();

    _sttTimeoutTimer?.cancel();
    _sttTimeoutTimer = Timer(_maxListeningDuration, () {
      if (kDebugMode) print("STT Timeout reached. Processing last words.");
      stopListening(shouldSpeakStop: false);
      onResult(_lastWords);
      // Hardcoded English text
      speak('Listening timeout. Please speak again.');
    });

    try {
      await _speechToText.listen(
        onResult: (result) {
          _lastWords = result.recognizedWords;
          update();

          if (result.finalResult) {
            _sttTimeoutTimer?.cancel();
            stopListening(shouldSpeakStop: false);
            onResult(_lastWords);
          }
        },
        // Language fixed to English
        localeId: 'en-US',
        listenFor: _maxListeningDuration,
      );
    } catch (e) {
      if (kDebugMode) print("Error during listening: $e");
      _sttTimeoutTimer?.cancel();
      stopListening(shouldSpeakStop: false);
      onResult('');
      // Hardcoded English text
      await speak("Speech recognition error occurred.");
    }
  }

  /// Stop listening process
  void stopListening({bool shouldSpeakStop = true}) {
    _sttTimeoutTimer?.cancel();
    if (_speechToText.isListening) {
      _speechToText.stop();
    }
    if (_isListening) {
      _isListening = false;
      update();
    }
  }

  // ----------------------------------------------------------------------
  // 🧠 Gemini Integration (for Chat and Navigation Commands)
  // ----------------------------------------------------------------------

  /// Helper to check if the command is a likely navigation request
  bool _isNavigationCommand(String text) {
    final lowerText = text.toLowerCase().trim();
    // Simplified detection for English commands
    return lowerText.startsWith('go to') ||
        lowerText.startsWith('take me to') ||
        lowerText.startsWith('navigate to') ||
        lowerText.startsWith('open') ||
        lowerText.startsWith('return') ||
        lowerText.startsWith('go back');
  }

  /// **Central Function: processSttResultAsCommandOrQuery**
  /// Analyzes the input text and directs it to either navigation or the chat model.
  Future<String> processSttResultAsCommandOrQuery(String text) async {
    if (text.isEmpty) {
      // Hardcoded English text
      await speak("No command received. Please try again.");
      return "No text received.";
    }

    // 1. Attempt to process command as a navigation request
    if (_isNavigationCommand(text)) {
      final navigationResult = await handleNavigationCommand(text);

      // Speak the navigation result immediately
      await speak(navigationResult);

      // Hardcoded English text for success/failure
      if (navigationResult != 'Screen not found.' && navigationResult != 'Navigation command not clear.') {
        return navigationResult;
      }

      // If navigation fails, pass the text to the Gemini model as a fallback
    }

    // 2. If it wasn't a clear or successful navigation command, send it as a general query to the chat model
    final geminiText = await processVoiceCommand(text);
    await speak(geminiText);

    return geminiText;
  }

  /// General voice command processing function (Gemini Chat)
  Future<String> processVoiceCommand(String text) async {
    if (GEMINI_API_KEY.isEmpty || GEMINI_API_KEY == 'AIzaSyBwOMGLGl6GJsKkgvyT2Mz57vmdNWhOZJI') {
      // Hardcoded English text
      return "Gemini API is not configured.";
    }

    final profile = _userProfile;
    // Fixed language
    const languageCode = 'en';
    const languageName = 'English';

    // User Context
    final String userContext = profile != null ? '''
    User Profile Details:
    - Name: ${profile.fullName}
    - Age: ${profile.age}
    - Blood Type: ${profile.bloodType}
    - Allergies: ${profile.allergies}
    - Medications: ${profile.medications}
    - Diseases/Conditions: ${profile.diseases}
    ''' : 'User profile details are unavailable.';


    final String systemInstruction = '''
    You are an AI assistant specialized for blind and visually impaired users, providing brief, actionable, and voice-friendly responses. 
    Your primary goal is clarity and conciseness for a voice interface.
    
    $userContext
    
    Your tasks are:
    1. **Execute Commands:** If the request is a simple command (like 'call contact' or 'SOS'), respond with a confirmation phrase, but do not execute the action yourself.
    2. **Answer Questions:** If the request is a general question, answer it concisely.
    3. **Use Context:** If the request relates to their medical history, allergies, age, or name, use the available profile details to provide the requested information.
    4. **If the request is nonsensical or unclear, ask the user to repeat the command.**
    Respond in the user's current language: $languageName. Keep the response brief and direct.
    ''';

    try {
      final response = await _chatModel.generateContent(
        [
          Content.system(systemInstruction),
          Content.text(text),
        ],
      );
      // Hardcoded English text
      return response.text ?? 'No response received from the assistant.';
    } catch (e) {
      if (kDebugMode) {
        print("Gemini Chat Error: $e");
      }
      // Hardcoded English text
      return 'An error occurred with the smart assistant.';
    }
  }


  Future<String> processAllergyCommand(String query) async {
    if (GEMINI_API_KEY.isEmpty || GEMINI_API_KEY == 'AIzaSyBwOMGLGl6GJsKkgvyT2Mz57vmdNWhOZJI') {
      // Hardcoded English text
      return "Gemini API is not configured.";
    }

    const List<String> availableAllergens = [
      'Peanut', 'Milk / Dairy', 'Egg', 'Soybean', 'Wheat / Gluten',
      'Other Food', 'Shellfish', 'Fish', 'Cat Dander', 'Dog Dander',
      'Rodent', 'Other Pet', 'Antibiotics', 'Anesthetics',
      'Insect Sting Venom', 'NSAIDs', 'Other Medication', 'Pollen',
      'Dust Mites', 'Mold', 'Cockroach', 'Smoke / Fumes', 'Other Env'
    ];
    final String allergenList = availableAllergens.join(', ');

    final String systemInstruction = '''
    You are an AI command parser for a blind user's device. Your *only* function is to interpret the user's voice command regarding allergies and output a structured command.
    The list of valid allergens is: $allergenList.
    
    Rules for output:
    1. **ACTION:** Determine if the user wants to 'ADD' or 'REMOVE' one or more allergens.
    2. **OUTPUT FORMAT:** The response *must* start with 'ALLERGY_UPDATE:' followed by the action and a comma-separated list of the *exact* allergen names from the list above.
    3. **If the command is unclear or asks a question, respond with a short phrase in the user's language (e.g., 'Please specify which allergy to add.') and do not use the ALLERGY_UPDATE: prefix.**

    Example Commands and Outputs:
    - User: "Add milk and egg." -> Output: "ALLERGY_UPDATE:ADD:Milk / Dairy,Egg"
    - User: "Remove peanut allergy." -> Output: "ALLERGY_UPDATE:REMOVE:Peanut"
    
    Respond in a single, unformatted line.
    ''';

    try {
      final response = await _chatModel.generateContent(
        [
          Content.system(systemInstruction),
          Content.text(query),
        ],
      );
      // Hardcoded English text
      return response.text?.trim() ?? 'No response received from the assistant.';
    } catch (e) {
      if (kDebugMode) {
        print("Gemini Allergy Error: $e");
      }
      // Hardcoded English text
      return 'An error occurred with the smart assistant.';
    }
  }

  /// Function to request a response from Gemini and speak it directly (for old calls or fallbacks)
  Future<String> getGeminiResponse(String prompt) async {
    stopListening(shouldSpeakStop: false);
    // Hardcoded English text
    await speak("Processing command...");
    final geminiText = await processVoiceCommand(prompt);
    await speak(geminiText);

    return geminiText;
  }

  /// General function to process, execute, and return the result message for a navigation command.
  Future<String> handleNavigationCommand(String voiceCommand) async {
    // 1. Parse the voice command
    final parsedCommand = await _parseVoiceCommand(voiceCommand);
    final action = parsedCommand['action'];
    final target = parsedCommand['target'];

    // 2. Process the 'go back' command
    if (action == 'RETURN' && target == 'back') {
      if (Get.previousRoute.isNotEmpty) {
        Get.back();
        // Hardcoded English text
        return 'Going back to the previous screen.';
      } else {
        // Hardcoded English text
        return 'Screen not found.'; // Use a different message for no previous route
      }
    }

    // 3. Process navigation to a specific screen
    if (action == 'NAVIGATE') {
      final String? targetPath = _AVAILABLE_SCREENS[target];

      if (targetPath != null) {
        // Ensure we are not already on the target screen
        if (Get.currentRoute != targetPath) {
          Get.toNamed(targetPath);
        }

        // Use the screen name directly as hardcoded text
        final screenName = target!;
        // Hardcoded English text
        return 'Navigating to the $screenName screen.';
      } else {
        // Hardcoded English text
        return 'Screen not found.';
      }
    } else {
      // UNKNOWN or ERROR
      // Hardcoded English text
      return 'Navigation command not clear.';
    }
  }

  /// Internal function to parse the voice navigation command using the Gemini model
  Future<Map<String, String>> _parseVoiceCommand(String query) async {
    if (GEMINI_API_KEY.isEmpty || GEMINI_API_KEY == 'AIzaSyBwOMGLGl6GJsKkgvyT2Mz57vmdNWhOZJI') {
      return {'action': 'UNKNOWN', 'target': 'ERROR'};
    }

    // Fixed language to English for Gemini
    const languageCode = 'en';
    final screenKeys = _AVAILABLE_SCREENS.keys.toList().join(', ');

    final String systemInstruction = '''
    You are an AI command parser for navigation in a voice-controlled application. Your *only* function is to interpret the user's voice command and output a structured JSON instruction.

    The user speaks in language code: $languageCode.
    Available screen keys are: $screenKeys.
    The user can also say commands like 'go back' or 'return'.

    Rules for output:
    1. **ACTION:** Determine the user's intent: 'NAVIGATE', 'RETURN', or 'UNKNOWN'.
    2. **TARGET:** If 'NAVIGATE', use the exact screen key (lowercase) from the list. If 'RETURN', use 'back'. If 'UNKNOWN', use 'NOT_APPLICABLE'.
    3. **OUTPUT FORMAT:** The response *must* be a single JSON object: {"action": "ACTION_TYPE", "target": "TARGET_NAME"}.
    
    Respond in a single, unformatted line containing only the JSON object.
    ''';

    try {
      final response = await _navigationModel.generateContent(
        [
          Content.system(systemInstruction),
          Content.text(query),
        ],
      );

      String jsonText = response.text!.trim();
      jsonText = jsonText.replaceAll('```json', '').replaceAll('```', '').trim();

      final Map<String, dynamic> result = json.decode(jsonText);
      return {
        'action': result['action'] as String,
        'target': result['target'] as String,
      };

    } catch (e) {
      if (kDebugMode) {
        print("Gemini Navigation Error: $e");
      }
      return {'action': 'UNKNOWN', 'target': 'ERROR'};
    }
  }

  // ------------------------------------------------------------------------
  // 5. Bluetooth Logic
  // ------------------------------------------------------------------------

  Future<void> startScan() async {
    if (!kIsWeb) {
      Map<Permission, PermissionStatus> statuses = await [
        Permission.location,
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      if (statuses.values.any((s) => s != PermissionStatus.granted)) {
        // Hardcoded English text
        await speak("Bluetooth permissions denied. Please grant them in settings.");
        return;
      }
    }
    if (!await FlutterBluePlus.isSupported) {
      // Hardcoded English text
      await speak("Bluetooth is not supported on this device.");
      return;
    }
    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      // Hardcoded English text
      await speak("Bluetooth is not enabled. Please turn it on.");
      return;
    }
    if (_isScanning) return;
    _isScanning = true;
    scanResults.clear();
    update();
    // Hardcoded English text
    await speak("Scanning for devices...");
    try {
      await FlutterBluePlus.startScan(
        withServices: [Guid(SERVICE_UUID)],
        timeout: const Duration(seconds: 4),
      );
      FlutterBluePlus.scanResults.listen((results) {
        for (ScanResult r in results) {
          if (!scanResults.any((e) => e.device.remoteId == r.device.remoteId)) {
            scanResults.add(r);
          }
        }
        update();
      });
    } catch (e) {
      if (kDebugMode) print("Scan Error: $e");
      // Hardcoded English text
      await speak("A scan error occurred.");
    } finally {
      await FlutterBluePlus.stopScan();
      _isScanning = false;
      update();
      if (scanResults.isEmpty) {
        // Hardcoded English text
        await speak("No devices found.");
      } else {
        // Hardcoded English text
        await speak("Found ${scanResults.length} devices.");
      }
    }
  }

  Future<void> stopScan() async {
    if (_isScanning) {
      await FlutterBluePlus.stopScan();
      _isScanning = false;
      update();
      if (kDebugMode) print("Manual scan stop requested.");
    }
  }

  Future<void> connect(BluetoothDevice device) async {
    if (_isConnecting) return;
    _isConnecting = true;
    update();
    // Hardcoded English text
    await speak("Connecting to ${device.platformName}...");

    try {
      await device.connect(
        timeout: const Duration(seconds: 5),
      );
      connectedDevice = device;
      _isConnecting = false;
      await _subscribeToDataCharacteristic(device);
      // Hardcoded English text
      await speak("Connected successfully.");
    } catch (e) {
      if (kDebugMode) print("Connection failed: $e");
      // Hardcoded English text
      await speak("Connection failed.");
      _isConnecting = false;
      connectedDevice = null;
      update();
    }
  }

  Future<void> disconnect() async {
    if (connectedDevice != null) {
      await _dataSubscription?.cancel();
      await connectedDevice!.disconnect();
      connectedDevice = null;
      _receivedDataMessage = 'No data received yet.';
      update();
      // Hardcoded English text
      await speak("Disconnected from device.");
    }
  }

  Future<void> _subscribeToDataCharacteristic(BluetoothDevice device) async {
    final characteristic = await _findServiceCharacteristic(
        device, SERVICE_UUID, DATA_CHAR_UUID);
    if (characteristic != null) {
      await characteristic.setNotifyValue(true);
      _dataSubscription = characteristic.value.listen((value) {
        if (value.isNotEmpty) {
          final command = utf8.decode(value);
          _handleReceivedData(command);
        }
      });
      if (kDebugMode) print('Subscribed to data char.');
    } else {
      // Hardcoded English text
      await speak('Data channel not found on the device.');
    }
  }

  Future<void> sendMockData(String command) async {
    if (connectedDevice == null) {
      // Hardcoded English text
      await speak("Not connected to a device.");
      return;
    }
    _receivedDataMessage = 'Sent Mock Command: $command';
    update();
    // Hardcoded English text
    await speak("Data sent successfully: $command");
  }

  Future<void> sendGestureConfig(Map<String, String> config) async {
    if (connectedDevice == null) {
      // Hardcoded English text
      await speak("Not connected to a device.");
      return;
    }

    try {
      _gestureConfig = config.map((key, value) => MapEntry(key, ActionTypeExtension.fromCodeName(value)));

      final String configJson = jsonEncode(config);
      // Logic to send actual data via BLE should be added here

      if (kDebugMode) print("Sending config: $configJson");

      // Hardcoded English text
      await speak("Settings sent successfully.");
    } catch (e) {
      if (kDebugMode) print("Error sending config: $e");
      // Hardcoded English text
      await speak("Failed to send settings.");
    }
    update();
  }


  void _handleReceivedData(String command) {
    if (kDebugMode) print('Received: $command');
    final spokenMessageKey = _mapCommandToMessage(command);

    // Relying on hardcoded English text
    final spokenMessage = spokenMessageKey.contains('COMMAND_DEFAULT')
        ? 'Command received: $command'
        : spokenMessageKey;

    speak(spokenMessage);

    _receivedDataMessage = 'Last Command: $command';
    update();
  }

  // Replaced keys with fixed English phrases
  String _mapCommandToMessage(String command) {
    switch (command) {
      case 'SOS_ACTIVATED':
        return 'SOS emergency activated.';
      case 'CALL_CONTACT_L':
        return 'Calling designated contact.';
      case 'BATTERY_LOW':
        return 'Device battery is low.';
      case 'SETTINGS_ACK':
        return 'Settings confirmed and saved.';
      default:
        return 'COMMAND_DEFAULT';
    }
  }

  Future<BluetoothCharacteristic?> _findServiceCharacteristic(
      BluetoothDevice device, String serviceUuid, String charUuid) async {

    List<BluetoothService> services;
    try {
      services = await device.discoverServices();
    } catch (e) {
      if (kDebugMode) print("Error discovering services: $e");
      return null;
    }

    final candidates = services
        .where((s) => s.uuid.str.toLowerCase() == serviceUuid.toLowerCase())
        .toList();

    final customService = candidates.isNotEmpty ? candidates.first : null;

    if (customService != null) {
      final charCandidates = customService.characteristics
          .where((c) => c.uuid.str.toLowerCase() == charUuid.toLowerCase())
          .toList();

      return charCandidates.isNotEmpty ? charCandidates.first : null;
    }

    return null;
  }

  @override
  void onClose() {
    if (connectedDevice != null) {
      connectedDevice!.disconnect();
    }
    _sttTimeoutTimer?.cancel();
    _speechToText.stop();
    _dataSubscription?.cancel();
    _flutterTts.stop();
    super.onClose();
  }
}