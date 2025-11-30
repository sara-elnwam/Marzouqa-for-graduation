import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:get/get.dart'; // Retained for its general utility, but localization functions removed
import '../services/ble_controller.dart';
import 'gesture_config_screen.dart';

// Color constants
const Color neonColor = Color(0xFFFFB267);
const Color onBackground = Colors.white; // Define onBackground for consistency

class BleScanScreen extends StatefulWidget {
  const BleScanScreen({super.key});

  @override
  State<BleScanScreen> createState() => _BleScanScreenState();
}

class _BleScanScreenState extends State<BleScanScreen> {
  bool _isAwaitingInput = false;
  late BleController _bleController;

  final List<Map<String, String>> mockCommands = const [
    {"command": "OBSTACLE_FRONT", "label": "Obstacle Front"},
    {"command": "GESTURE_SOS", "label": "SOS"},
    {"command": "OBSTACLE_LEFT", "label": "Obstacle Left"},
    {"command": "GESTURE_CALL", "label": "Call"},
    {"command": "BATTERY_LOW", "label": "Battery Low"},
    {"command": "SETTINGS_ACK", "label": "Settings ACK"},
  ];

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      _bleController = Provider.of<BleController>(context, listen: false);
      _bleController.speak('Welcome to the Bluetooth Scan screen. Double tap to return. Long press to give a voice command.');
    });
  }

  // ----------------------------------------------------------------------
  // 🗣️ Unified Voice Interaction Functions
  // ----------------------------------------------------------------------

  void _onLongPressStart() {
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

  void _handleDoubleTap() {
    _bleController.speak('Returning to the Home screen.');
    Navigator.of(context).pop();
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
    });

    await _bleController.speak('Processing your command now.');

    await _handleCommand(text);

    setState(() {
      _isAwaitingInput = false;
    });
  }

  Future<void> _handleCommand(String command) async {
    final normalizedCommand = command.toLowerCase().trim();

    if (normalizedCommand.contains('scan') || normalizedCommand.contains('start scan')) {
      await _bleController.startScan();
    } else if (normalizedCommand.contains('stop') || normalizedCommand.contains('stop scan')) {
      await _bleController.stopScan();
    } else if (normalizedCommand.contains('disconnect')) {
      await _bleController.disconnect();
    } else if (normalizedCommand.contains('settings') || normalizedCommand.contains('configuration')) {
      _bleController.speak('Navigating to the Settings screen.');
      Navigator.of(context).push(MaterialPageRoute(builder: (context) => const GestureConfigScreen()));
    } else {
      // Attempt to connect to a specific device
      final connectMatch = RegExp(r'(connect to) (.+)', caseSensitive: false).firstMatch(normalizedCommand);
      if (connectMatch != null) {
        final deviceName = connectMatch.group(2)?.trim() ?? '';
        final results = _bleController.scanResults;
        final targetDevice = results.firstWhereOrNull(
                (r) => r.device.platformName.toLowerCase().contains(deviceName.toLowerCase()));

        if (targetDevice != null) {
          await _bleController.connect(targetDevice.device);
        } else {
          await _bleController.speak('Device $deviceName not found.');
        }
      } else {
        // Send to Gemini if not a local command
        await _bleController.getGeminiResponse(command);
      }
    }
  }

  // ----------------------------------------------------------------------
  // 🎨 UI Components - Localized strings removed
  // ----------------------------------------------------------------------

  Widget _buildScanResultTile(BleController bleController, ScanResult result) {
    final bool isConnectedToThisDevice = bleController.connectedDevice?.remoteId == result.device.remoteId;

    final isScanning = bleController.isScanning;
    final isConnecting = bleController.isConnecting && bleController.connectedDevice?.remoteId == result.device.remoteId;

    Widget trailingWidget;
    Function()? onPressedAction;
    Color buttonColor;
    String buttonText;

    if (isConnectedToThisDevice) {
      trailingWidget = const Icon(Icons.check_circle, color: Colors.green);
      onPressedAction = bleController.disconnect;
      buttonColor = Colors.red.shade300;
      buttonText = 'Disconnect';
    } else if (isConnecting) {
      trailingWidget = const CircularProgressIndicator(color: neonColor, strokeWidth: 2);
      onPressedAction = null;
      buttonColor = Colors.grey.shade300;
      buttonText = 'Connecting...';
    } else {
      trailingWidget = isScanning
          ? const CircularProgressIndicator(color: neonColor, strokeWidth: 2)
          : const Icon(Icons.bluetooth, color: neonColor);
      onPressedAction = () => bleController.connect(result.device);
      buttonColor = neonColor;
      buttonText = 'Connect';
    }

    return ListTile(
      leading: trailingWidget,
      title: Text(
        result.device.platformName.isEmpty
            ? 'Unknown Device'
            : result.device.platformName,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text('ID: ${result.device.remoteId} (RSSI: ${result.rssi})'),
      trailing: ElevatedButton(
        onPressed: onPressedAction,
        style: ElevatedButton.styleFrom(
          backgroundColor: buttonColor,
          foregroundColor: Colors.black,
        ),
        child: Text(buttonText),
      ),
    );
  }

  Widget _buildStatusSection(BleController bleController) {
    final bool isConnected = bleController.isConnected;
    final String statusMessage = isConnected ? 'Connected' : 'Disconnected';
    final String statusPrompt = isConnected ? 'System is ready' : 'Please connect a device';

    return Container(
      color: isConnected ? Colors.green.shade100 : Colors.red.shade100,
      padding: const EdgeInsets.all(16.0),
      child: Semantics(
        label: 'Connection Status: $statusMessage. Last message: ${bleController.receivedDataMessage}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'System Status: $statusPrompt',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isConnected ? Colors.green.shade800 : Colors.red.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              bleController.receivedDataMessage,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockDataSection(BleController bleController) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Send Mock Data',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: mockCommands.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 2.5,
            ),
            itemBuilder: (context, index) {
              final item = mockCommands[index];
              return ElevatedButton(
                onPressed: () => bleController.sendMockData(item["command"]!),
                style: ElevatedButton.styleFrom(
                  backgroundColor: neonColor,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                ),
                child: Text(
                  item["label"]!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              );
            },
          ),
        ],
      ),
    );
  }


  Widget _buildChatOverlay(BleController bleController) {
    return Container(
      color: Colors.black.withOpacity(0.7),
      constraints: const BoxConstraints.expand(),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.black87,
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
                style: const TextStyle(color: onBackground, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BleController>(
      builder: (context, bleController, child) {
        final bool isScanning = bleController.isScanning;
        final bool isConnected = bleController.isConnected;

        return GestureDetector(
          onLongPressStart: (_) => _onLongPressStart(),
          onLongPressEnd: _onLongPressEnd,
          onDoubleTap: _handleDoubleTap,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Bluetooth Devices'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.settings),
                  onPressed: () {
                    _bleController.speak('Navigating to the Settings screen.');
                    Navigator.of(context).push(MaterialPageRoute(builder: (context) => const GestureConfigScreen()));
                  },
                ),
              ],
            ),
            body: Stack(
              children: [
                ListView(
                  children: <Widget>[
                    _buildStatusSection(bleController),
                    const Divider(height: 1, thickness: 1),
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isScanning
                                  ? bleController.stopScan
                                  : bleController.startScan,
                              icon: Icon(
                                isScanning ? Icons.stop : Icons.search,
                                color: Colors.black,
                              ),
                              label: Text(
                                isScanning ? 'Stop Scan' : 'Scan',
                                style: const TextStyle(color: Colors.black),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isScanning ? Colors.red.shade300 : neonColor,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          if (isConnected) const SizedBox(width: 10),
                          if (isConnected)
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: bleController.disconnect,
                                icon: const Icon(Icons.close, color: Colors.black),
                                label: const Text(
                                  'Disconnect',
                                  style: TextStyle(color: Colors.black),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.shade300,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, thickness: 1),
                    ListTile(
                      title: const Text(
                        'Scan Results',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      trailing: Text(
                        'Devices Found: ${bleController.scanResults.length}',
                        style: TextStyle(color: neonColor),
                      ),
                    ),
                    ...bleController.scanResults.map((r) =>
                        _buildScanResultTile(bleController, r)).toList(),
                    const Divider(height: 1, thickness: 1),
                    _buildMockDataSection(bleController),
                  ],
                ),
                if (_isAwaitingInput || bleController.isListening)
                  _buildChatOverlay(bleController),
              ],
            ),
          ),
        );
      },
    );
  }
}