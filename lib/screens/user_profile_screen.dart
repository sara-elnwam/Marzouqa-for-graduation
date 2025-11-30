// user_profile_screen.dart

import 'package:flutter/material.dart';
import '../services/ble_controller.dart';
import 'registration_screen.dart'; // Contains MedicalProfileScreen
import 'package:get/get.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import '../widgets/common_bottom_nav_bar.dart';

// ------------------------------------------------------------------------
// Constants & Colors
// ------------------------------------------------------------------------
const Color neonColor = Color(0xFFFFB267);
const Color onBackground = Color(0xFFE0E0E0);
const Color secondaryText = Color(0xFFA0A0A0);

// الألوان من Figma
const Color gradientTopColor = Color(0xFF2D2929);
const Color gradientBottomColor = Color(0xFF110F0F);
const Color cardBackground = Color(0xFF282424);
const Color darkBackground = Color(0xFF141318);

// ------------------------------------------------------------------------
// Custom Widgets
// ------------------------------------------------------------------------

class MedicalInfoField extends StatelessWidget {
  final String label;
  final String value;
  final bool showArrow;

  const MedicalInfoField({
    Key? key,
    required this.label,
    required this.value,
    this.showArrow = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Label/Field Name
            Text(
              label,
              style: TextStyle(
                color: onBackground,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            // Value
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: secondaryText,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 5),
            // سهم الانتقال (يظهر حسب الحاجة)
            if (showArrow)
              const Icon(
                Icons.arrow_forward_ios,
                color: secondaryText,
                size: 14,
              ),
          ],
        ),
        // الخط الفاصل
        const Padding(
          padding: EdgeInsets.only(top: 8.0, bottom: 8.0),
          child: Divider(color: secondaryText, thickness: 0.2),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------------
// UserProfileScreen (Medical Profile)
// ------------------------------------------------------------------------

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});

  // دالة مساعدة للتعامل مع حقول النص المنفرد
  String _formatMedicalData(dynamic data) {
    if (data == null || data.toString().trim().isEmpty || data.toString() == 'Not Set') {
      return 'Not Set';
    }
    if (data is List) {
      return data.isNotEmpty ? data.join(', ') : 'Not Set';
    }
    return data.toString();
  }

  @override
  Widget build(BuildContext context) {
    final bleController = Get.find<BleController>();
    final profile = bleController.userProfile;

    if (profile == null) {
      return Scaffold(
        body: Center(child: Text('Profile Not Found', style: TextStyle(color: onBackground))),
      );
    }

    // الحقول المؤكدة من الموديل
    final fullName = profile.fullName;
    final bloodType = profile.bloodType;
    final sex = profile.sex;
    // الحقول المفقودة في موديل UserProfile أو تم حذفها لتطابق الصورة
    final medications = profile.medications;
    final diseases = profile.diseases;

    // الحقول المفقودة في موديل UserProfile (بقيت كقيم ثابتة)
    const dateOfBirthValue = 'Not Set';
    const allergiesValue = 'Not Set'; // حقل مضاف لتطابق الصورة

    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: const CommonBottomNavBar(currentIndex: 2),

      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [gradientTopColor, gradientBottomColor],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. Header (Back Arrow + Title) - تم تعديل الـ Padding لإزالة الفصل البصري
              Padding(
                padding: const EdgeInsets.only(top: 20, left: 20, right: 20, bottom: 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // سهم الرجوع
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Icon(Icons.arrow_back_ios, color: onBackground, size: 24),
                    ),

                    // العنوان "Medical Profile"
                    const Text(
                      'Medical Profile',
                      style: TextStyle(
                        color: Color(0xFFFBFBFB),
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Manrope',
                      ),
                    ),

                    const SizedBox(width: 24),
                  ],
                ),
              ),

              // 2. Body Content
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  children: [
                    // مسافة إضافية بعد العنوان المدمج مع الخلفية
                    const SizedBox(height: 20),

                    // أيقونة المستخدم - تم إزالة تأثير التوهج/boxShadow
                    Center(
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: const BoxDecoration( // تم حذف `boxShadow`
                          shape: BoxShape.circle,
                          color: Colors.transparent,
                        ),
                        child: Icon(
                            FluentIcons.person_48_filled, // المرجح أنك تقصد person_48_filled بناءً على الكود الأصلي
                            color: neonColor.withOpacity(0.8),
                            size: 70
                        ),
                      ),
                    ),

                    const SizedBox(height: 30),

                    // 3. Medical Info Card
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.all(20.0),
                      decoration: BoxDecoration(
                          color: cardBackground.withOpacity(0.52),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0x4D3A1F1F),
                            width: 1,
                          )
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [

                          // 1. الاسم الأول
                          MedicalInfoField(
                            label: 'First Name',
                            value: fullName.split(' ').first,
                            showArrow: false,
                          ),

                          // 2. الاسم الأخير
                          MedicalInfoField(
                            label: 'Last Name',
                            value: fullName.split(' ').length > 1 ? fullName.split(' ').last : 'Not Set',
                            showArrow: false,
                          ),

                          // 3. تاريخ الميلاد
                          MedicalInfoField(
                            label: 'Date of Birth',
                            value: dateOfBirthValue,
                            showArrow: false,
                          ),

                          // 4. الجنس (Sex)
                          MedicalInfoField(
                            label: 'Sex',
                            value: sex,
                            showArrow: false,
                          ),

                          // 5. فصيلة الدم (Blood Type)
                          MedicalInfoField(
                            label: 'Blood Type',
                            value: bloodType,
                            showArrow: false,
                          ),

                          // 6. الحساسيات (Allergies)
                          MedicalInfoField(
                            label: 'Allergies',
                            value: allergiesValue,
                            showArrow: true,
                          ),

                          // 7. الأدوية (Medications)
                          MedicalInfoField(
                            label: 'Medications',
                            value: _formatMedicalData(medications),
                            showArrow: true,
                          ),

                          // 8. الأمراض (Diseases)
                          MedicalInfoField(
                            label: 'Diseases',
                            value: _formatMedicalData(diseases),
                            showArrow: true,
                          ),

                        ],
                      ),
                    ),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}