// lib/screens/devices_screen.dart

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import '../services/ble_controller.dart';
import '../widgets/common_bottom_nav_bar.dart';

// Assume these screens exist for navigation
import 'earpods_screen.dart';
import 'glasses_screen.dart';
import 'cane_screen.dart';
import 'bracelet_screen.dart';
import 'gesture_config_screen.dart';

// ------------------------------------------------------------------------
// Constants & Colors matching Figma (with dark background applied)
// ------------------------------------------------------------------------
const Color neonColor = Color(0xFFFFB267);
// تم التعديل: تطبيق الألوان الجديدة لزيادة التغميق
const Color darkSurface = Color(0xFF2C2C2C);
const Color darkBackground = Color(0xFFF1A1717);
const Color onBackground = Colors.white;
const Color cardColor = Color(0xFF1A1717);
const Color navBarColor = Color(0xFF1A1717);
const Color addDeviceColor = Color(0xFF1A1717); // لون زر Add Device (#1A1717)
const Color addDeviceShadowColor = Color(0xFF000000); // لون الظل لزر Add Device (#000000)


class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});

  // ------------------------------------------------------------------------
  // Build Add Device Button (Matching Figma: Rectangle 3110)
  // ------------------------------------------------------------------------
  Widget _buildAddDeviceButton({
    required VoidCallback onTap,
  }) {
    // الأبعاد من Figma: Width 315px, Height 144px, Radius 40px
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 315, // Width 315px
        height: 144, // Height 144px
        decoration: BoxDecoration(
          color: addDeviceColor, // Color #1A1717
          borderRadius: BorderRadius.circular(40), // Radius 40px
          boxShadow: [
            BoxShadow(
              color: addDeviceShadowColor.withOpacity(0.3), // الظل الأسود
              blurRadius: 40, // Blur 40
              spreadRadius: 0,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Center(
          child: Text(
            'Add Device',
            style: TextStyle(
              color: neonColor, // اللون #FFB267
              fontSize: 33.57, // Size 33.57px
              fontWeight: FontWeight.w600,
              fontFamily: 'Manrope',
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Must get the controller here
    final bleController = Get.find<BleController>();

    return Scaffold(
      // تم التعديل: استخدام darkBackground الجديد (#1B1B1B) كلون أساسي للخلفية
      backgroundColor: darkBackground,

      // شريط التنقل السفلي
      bottomNavigationBar: CommonBottomNavBar(
        currentIndex: 1,
      ),

      body: Stack(
        children: [
          // تم حذف الـ Gradient وتم الاعتماد على لون الخلفية الأساسي (darkBackground) لزيادة التغميق.

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Header (مع سهم الرجوع وعنوان "Add device")
                Padding(
                  padding: const EdgeInsets.only(top: 20, left: 20, right: 20, bottom: 50),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // سهم الرجوع
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        child: const Icon(Icons.arrow_back_ios, color: onBackground, size: 24),
                      ),

                      // العنوان في المنتصف
                      const Text(
                        'Add device',
                        style: TextStyle(
                          color: onBackground,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Manrope',
                        ),
                      ),

                      // مسافة فارغة لموازنة الـ Row
                      const SizedBox(width: 24),
                    ],
                  ),
                ),

                // Add Device Button في المنتصف
                Expanded(
                  child: Center(
                    child: _buildAddDeviceButton(
                      onTap: () {
                        // Navigate to Add Device Screen or similar logic
                        bleController.speak('Add new device button pressed.');
                      },
                    ),
                  ),
                ),

                // ترك مساحة لـ SafeArea السفلية
                const SizedBox(height: 50),
              ],
            ),
          ),
        ],
      ),
    );
  }
}