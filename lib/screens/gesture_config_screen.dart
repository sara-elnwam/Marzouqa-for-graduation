// lib/screens/gesture_config_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart'; // Add kDebugMode
import '../services/ble_controller.dart';
import '../enums/action_type.dart';
import 'package:get/get.dart';
import './sign_up_screen.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';

// Design constants (extracted from other files)
const Color primaryAccentColor = Color(0xFFCA8428);
const Color primaryDarkBackground = Color(0xFF1B1B1B);

class GestureConfigScreen extends StatefulWidget {
  const GestureConfigScreen({super.key});

  @override
  State<GestureConfigScreen> createState() => _GestureConfigScreenState();
}

class _GestureConfigScreenState extends State<GestureConfigScreen> {
  // Key type changed to match enum Gesture
  Map<Gesture, ActionType> _currentActionConfig = {};
  bool _isAwaitingInput = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_initializeSettings);
  }

  // ----------------------------------------------------------------------
  // ⚙️ Settings and Loading
  // ----------------------------------------------------------------------
  void _initializeSettings() {
    final bleController = Provider.of<BleController>(context, listen: false);

    // bleController.gestureConfig is Map<String, ActionType>
    final Map<String, ActionType> currentConfig = bleController.gestureConfig;

    if (currentConfig.isNotEmpty) {
      setState(() {
        // Convert string keys to enum Gesture for internal key
        _currentActionConfig = {
          Gesture.shake_twice: currentConfig['shakeTwiceAction'] ?? ActionType.disable_feature,
          Gesture.tap_three_times: currentConfig['tapThreeTimesAction'] ?? ActionType.disable_feature,
          Gesture.long_press: currentConfig['longPressAction'] ?? ActionType.disable_feature,
        };
      });
    } else {
      // Set default values
      setState(() {
        _currentActionConfig = {
          Gesture.shake_twice: ActionType.sos_emergency,
          Gesture.tap_three_times: ActionType.call_contact,
          Gesture.long_press: ActionType.disable_feature,
        };
      });
    }
  }

  // ----------------------------------------------------------------------
  // 💾 Save settings function
  // ----------------------------------------------------------------------
  void _saveSettings(BleController bleController) async {
    if (_currentActionConfig.isEmpty) return;

    setState(() {
      _isAwaitingInput = true; // Show loading overlay
    });

    try {
      // 1. Convert map from Map<Gesture, ActionType> to Map<String, String>
      // Fix: This conversion solves the type mismatch error.
      // Convert enum Gesture to String (e.g., 'shake_twice') and ActionType to String (e.g., 'sos_emergency')
      final Map<String, String> configToSend = {
        'shakeTwiceAction': _currentActionConfig[Gesture.shake_twice]!.codeName,
        'tapThreeTimesAction': _currentActionConfig[Gesture.tap_three_times]!.codeName,
        'longPressAction': _currentActionConfig[Gesture.long_press]!.codeName,
      };

      // 2. Update and save user profile with new gestures
      final profile = bleController.userProfile!.copyWith(
        shakeTwiceAction: configToSend['shakeTwiceAction'],
        tapThreeTimesAction: configToSend['tapThreeTimesAction'],
        longPressAction: configToSend['longPressAction'],
      );
      await bleController.saveUserProfile(profile, updateLocale: false);

      // 3. Send the converted map to the controller
      // Now configToSend is Map<String, String> and matches the function signature.
      bleController.sendGestureConfig(configToSend);

      // Speak success message (using direct English string)
      await bleController.speak('Settings saved and sent successfully.');

    } catch (e) {
      await bleController.speak('Failed to save or send settings. Please try again.');
      if (kDebugMode) print('Error saving or sending settings: $e');
    }

    setState(() {
      _isAwaitingInput = false; // Hide loading overlay
    });
  }

  // ----------------------------------------------------------------------
  // 🏗️ Build Methods
  // ----------------------------------------------------------------------

  Widget _buildGestureSelector(Gesture gesture, ActionType currentAction) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
      decoration: BoxDecoration(
        color: primaryDarkBackground.withOpacity(0.8),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Gesture Title
          Flexible(
            child: Text(
              gesture.displayName, // Removed .tr
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Actions Dropdown
          DropdownButton<ActionType>(
            value: currentAction,
            dropdownColor: primaryDarkBackground,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            icon: const Icon(FluentIcons.chevron_down_20_regular, color: primaryAccentColor),
            underline: Container(height: 1, color: primaryAccentColor.withOpacity(0.5)),
            onChanged: (ActionType? newValue) {
              if (newValue != null) {
                setState(() {
                  _currentActionConfig[gesture] = newValue;
                });
                // Speak new setting immediately
                Provider.of<BleController>(context, listen: false).speak(
                    '${gesture.displayName} set to ${newValue.displayName}' // Removed .tr
                );
              }
            },
            items: ActionType.values.map<DropdownMenuItem<ActionType>>((ActionType value) {
              return DropdownMenuItem<ActionType>(
                value: value,
                // Display action name (removed .tr)
                child: Text(value.displayName, style: const TextStyle(color: Colors.white70)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildChatOverlay(BleController bleController, ThemeData theme) {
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
              // Use direct English strings
              bleController.isListening
                  ? 'Listening to you...'
                  : 'Processing command...',
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<BleController>(
      builder: (context, bleController, child) {
        return Scaffold(
          appBar: AppBar(
            // Use direct English title
            title: const Text('Gesture Settings'), // Replaced 'gesture_settings_title'.tr
            backgroundColor: primaryDarkBackground,
            foregroundColor: primaryAccentColor,
            elevation: 0,
            iconTheme: const IconThemeData(color: primaryAccentColor),
          ),
          body: Container(
            color: primaryDarkBackground,
            child: Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Use direct English description
                      const Text(
                        'Configure physical gestures to perform specific actions on your smart device.', // Replaced 'gesture_settings_description'.tr
                        style: TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 20),

                      // Build gesture selectors using the Enum
                      ...Gesture.values.map((gesture) {
                        final currentAction = _currentActionConfig[gesture] ?? ActionType.disable_feature;
                        return _buildGestureSelector(gesture, currentAction);
                      }).toList(),

                      const SizedBox(height: 30),

                      Center(
                        child: ElevatedButton.icon(
                          onPressed: _currentActionConfig.isNotEmpty
                              ? () => _saveSettings(bleController) // Save function called
                              : null,
                          icon: const Icon(Icons.send_rounded, size: 24),
                          // Use direct English label
                          label: const Text('Save Settings'), // Replaced 'save_settings_button'.tr
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 30, vertical: 15),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            textStyle: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                            elevation: 5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Display voice processing/loading overlay
                if (_isAwaitingInput || bleController.isListening)
                  _buildChatOverlay(bleController, theme),
              ],
            ),
          ),
        );
      },
    );
  }
}