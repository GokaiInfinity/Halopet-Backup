import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

import '../features/admin/admin_screens.dart';
import '../features/auth/auth_screens.dart';
import '../features/doctor/doctor_screens.dart';
import '../features/owner/owner_screens.dart';
import '../features/owner/pet_detail_tabs_screen.dart';
import '../features/owner/pet_diseases_screen.dart';
import '../features/owner/pet_vaccinations_screen.dart';
import '../features/owner/pet_add_wizard_screen.dart';
import '../features/owner/screens/emergency_clinic_screen.dart';
import '../features/owner/screens/notification_settings_screen.dart';
import '../features/owner/consultation_wizard_screen.dart';
import '../features/owner/monitoring_log_screen.dart';
import '../features/owner/telemedicine_result_screens.dart';
import '../features/owner/state_demo_screen.dart';
import '../features/owner/telemedicine_flow_screens.dart';
import '../features/owner/review_form_screen.dart';
import '../features/owner/help_center_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/profile/screens/user_activity_log_screen.dart';
import '../features/profile/screens/change_password_screen.dart';
import '../features/doctor/doctor_notification_settings_screen.dart';
import '../features/doctor/doctor_daily_schedule_screen.dart';
import '../features/doctor/doctor_add_schedule_screen.dart';
import '../features/admin/admin_consultations_screen.dart';
import '../features/admin/admin_filtered_list_screens.dart';
import '../features/admin/admin_tickets_screen.dart';
import '../features/admin/admin_notification_settings_screen.dart';
import '../core/widgets/common_widgets.dart';
import '../utils/windows_camera_delegate.dart';
import 'routes.dart';
import 'theme.dart';

class HaloPetApp extends StatelessWidget {
  const HaloPetApp({super.key});

  @override
  Widget build(BuildContext context) {
    registerWindowsCameraDelegate();
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: 'HaloPet',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        return DefaultTextStyle(
          style: GoogleFonts.chewy(
            color: const Color(0xFF24324A),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'), // Indonesian
        Locale('en', 'US'), // English (fallback)
      ],
      locale: const Locale('id', 'ID'),
      initialRoute: AppRoutes.splash,
      onGenerateRoute: (settings) {
        final args = settings.arguments;
        Map<String, dynamic> asDynMap(Object? raw) =>
            raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
        Map<String, Object?> asObjMap(Object? raw) =>
            raw is Map ? Map<String, Object?>.from(raw) : <String, Object?>{};
        
        MaterialPageRoute<void> page(Widget child) =>
            MaterialPageRoute(builder: (_) => child, settings: settings);

        switch (settings.name) {
          case AppRoutes.splash:
            return page(const SplashScreen());
          case AppRoutes.welcome:
            return page(const WelcomeScreen());
          case AppRoutes.authChoice:
            return page(const AuthChoiceScreen());
          case AppRoutes.login:
            return page(const LoginScreen());
          case AppRoutes.registerRole:
            return page(const RegisterScreen());
          case AppRoutes.register:
            return page(const RegisterScreen());
          case AppRoutes.doctorRegister:
            return page(const DoctorRegisterScreen());
          case AppRoutes.adminRegister:
            return page(const AdminRegisterScreen());
          case AppRoutes.forgot:
            return page(const ForgotPasswordScreen());
          case AppRoutes.otp:
            final argsMap = asDynMap(args);
            final emailArgs = argsMap['email'] as String? ?? '';
            final phoneArgs = argsMap['phone'] as String? ?? '';
            final sentOtpArgs = argsMap['sentOtp'] as String? ?? '';
            final nameArgs = argsMap['name'] as String? ?? '';
            final passwordArgs = argsMap['password'] as String? ?? '';
            final roleArgs = argsMap['role'] as String? ?? 'owner';
            final userIdArgs = (argsMap['userId'] as num?)?.toInt();
            final doctorDataArgs = argsMap['doctorData'] is Map
                ? Map<String, dynamic>.from(argsMap['doctorData'] as Map)
                : null;
            final adminDataArgs = argsMap['adminData'] is Map
                ? Map<String, dynamic>.from(argsMap['adminData'] as Map)
                : null;
            return page(OtpScreen(
              email: emailArgs,
              phone: phoneArgs,
              sentOtp: sentOtpArgs,
              name: nameArgs,
              password: passwordArgs,
              role: roleArgs,
              userId: userIdArgs,
              doctorData: doctorDataArgs,
              adminData: adminDataArgs,
            ));
          case AppRoutes.resetPassword:
            final argsMap = asDynMap(args);
            return page(ResetPasswordScreen(
              email: argsMap['email'] as String? ?? '',
              userId: (argsMap['userId'] as num?)?.toInt(),
            ));
          case AppRoutes.authSuccess:
            return page(const AuthSuccessScreen());
          case AppRoutes.ownerHome:
            return page(const OwnerDashboardScreen());
          case AppRoutes.ownerPets:
            return page(const PetListScreen());
          case AppRoutes.petAdd:
            return page(const PetAddWizardScreen());
          case AppRoutes.petEdit:
            return page(PetFormScreen(pet: args is Map ? asObjMap(args) : null));
          case AppRoutes.petDetail:
            return page(PetDashboardScreen(pet: asObjMap(args)));
          case AppRoutes.petInfo:
            final map = asDynMap(args);
            return page(PetDetailTabsScreen(
                pet: asObjMap(map['pet']),
                initialTabIndex: map['tabIndex'] as int? ?? 0));
          case AppRoutes.petDiseases:
            return page(PetDiseasesScreen(pet: asObjMap(args)));
          case AppRoutes.petVaccinations:
            return page(PetVaccinationsScreen(pet: asObjMap(args)));
          case AppRoutes.consultationWizard:
            return page(const ConsultationWizardScreen());
          case AppRoutes.doctorList:
            return page(DoctorListScreen(
                consultationArgs: args is Map ? asDynMap(args) : null));
          case AppRoutes.doctorDetail:
            return page(DoctorDetailScreen(doctor: asObjMap(args)));
          case AppRoutes.booking:
            return page(BookingScreen(doctor: asObjMap(args)));
          case AppRoutes.emergencyVisit:
            return page(EmergencyClinicScreen(args: asDynMap(args)));
          case AppRoutes.payment:
            return page(PaymentScreen(args: asDynMap(args)));
          case AppRoutes.paymentSuccess:
            return page(PaymentSuccessScreen(args: asDynMap(args)));

          case AppRoutes.medicineCheckout:
            return page(MedicineCheckoutScreen(args: asDynMap(args)));
          case AppRoutes.medicinePayment:
            return page(MedicinePaymentScreen(args: asDynMap(args)));
          case AppRoutes.medicineTracker:
            return page(MedicineTrackerScreen(args: asDynMap(args)));
          case AppRoutes.consultationPrep:
            return page(ConsultationPrepScreen(args: asDynMap(args)));
          case AppRoutes.ownerConsultations:
            return page(const OwnerConsultationsScreen());
          case AppRoutes.reviewForm:
            return page(ReviewFormScreen(args: asDynMap(args)));
          case AppRoutes.helpCenter:
            return page(const HelpCenterScreen());
          case AppRoutes.consultationRoom:
            return page(ConsultationRoomScreen(args: asDynMap(args)));
          case AppRoutes.videoCall:
            return page(VideoCallScreen(args: asDynMap(args)));
          case AppRoutes.consultationFinished:
            return page(ConsultationFinishedScreen(args: asDynMap(args)));
          case AppRoutes.consultationResult:
            return page(ConsultationResultScreen(args: asDynMap(args)));
          case AppRoutes.electronicPrescription:
            return page(ElectronicPrescriptionScreen(args: asDynMap(args)));
          case AppRoutes.pharmacySelection:
            return page(PharmacySelectionScreen(args: asDynMap(args)));
          case AppRoutes.monitoringLog:
            return page(MonitoringLogScreen(args: asDynMap(args)));
          case AppRoutes.stateDemo:
            return page(const StateDemoScreen());
          case AppRoutes.chat:
            return page(ChatScreen(consultation: asObjMap(args)));
          case AppRoutes.ownerMedical:
            return page(const OwnerMedicalRecordsScreen());
          case AppRoutes.ownerProfile:
            return page(const OwnerProfileScreen());
          case AppRoutes.ownerProfileDetail:
            return page(const OwnerProfileDetailScreen());
          case AppRoutes.editProfile:
            return page(const EditProfileScreen());
          case AppRoutes.userActivityLog:
            return page(const UserActivityLogScreen());
          case AppRoutes.changePassword:
            return page(const ChangePasswordScreen());
          case AppRoutes.ownerNotifications:
            return page(const OwnerNotificationScreen());
          case AppRoutes.notificationSettings:
            return page(const NotificationSettingsScreen());
          case AppRoutes.doctorHome:
            return page(const DoctorDashboardScreen());
          case AppRoutes.doctorNotifications:
            return page(const DoctorNotificationScreen());
          case AppRoutes.doctorSchedule:
            return page(const DoctorScheduleScreen());
          case AppRoutes.doctorConsultations:
            return page(const DoctorConsultationsScreen());
          case AppRoutes.doctorAppointmentDetail:
            return page(DoctorAppointmentDetailScreen(args: asDynMap(args)));
          case AppRoutes.doctorPatients:
            return page(const DoctorPatientListScreen());
          case AppRoutes.doctorPatientDetail:
            return page(DoctorPatientDetailScreen(patient: asDynMap(args)));
          case AppRoutes.doctorMedicalHistory:
            return page(DoctorMedicalHistoryScreen(
                args: args is Map ? asDynMap(args) : null));
          case AppRoutes.doctorMedicalNotes:
            final map = args is Map ? asDynMap(args) : null;
            return page(DoctorMedicalNotesScreen(
              petId: (map?['pet_id'] as num?)?.toInt(),
              petName: map?['pet_name']?.toString(),
            ));
          case AppRoutes.doctorAddNote:
            return page(
                DoctorAddNoteScreen(args: args is Map ? asDynMap(args) : null));
          case AppRoutes.doctorConsultationResultForm:
            return page(DoctorConsultationResultFormScreen(args: asDynMap(args)));
          case AppRoutes.doctorProfile:
            return page(const DoctorProfileScreen());
          case AppRoutes.doctorProfileDetail:
            return page(const DoctorProfileScreen());
          case AppRoutes.doctorSettings:
            return page(const DoctorSettingsScreen());
          case AppRoutes.doctorNotificationSettings:
            return page(const DoctorNotificationSettingsScreen());
          case AppRoutes.doctorDailySchedule:
            final map = asDynMap(args);
            return page(DoctorDailyScheduleScreen(
              date: map['date'] is DateTime ? map['date'] as DateTime : DateTime.now(),
              rawData: map['rawData'] is List
                  ? List<Map<String, dynamic>>.from(
                      (map['rawData'] as List).map((e) => Map<String, dynamic>.from(e as Map)))
                  : const [],
            ));
          case AppRoutes.doctorAddSchedule:
            return page(const DoctorAddScheduleScreen());
          case AppRoutes.doctorSupport:
            return page(const DoctorSupportScreen());
          case AppRoutes.adminHome:
            return page(const AdminDashboardScreen());
          case AppRoutes.adminNotifications:
            return page(const AdminNotificationScreen());
          case AppRoutes.adminPatients:
            return page(const AdminPatientManagementScreen());
          case AppRoutes.adminFilteredPatients:
            return page(const AdminFilteredPatientsScreen());
          case AppRoutes.adminPatientDetail:
            return page(const AdminPatientDetailScreen());
          case AppRoutes.adminDoctors:
            return page(const AdminDoctorManagementScreen());
          case AppRoutes.adminDoctorDetail:
            return page(AdminDoctorDetailScreen(doctor: asDynMap(args)));
          case AppRoutes.adminFilteredDoctors:
            return page(const AdminFilteredDoctorsScreen());
          case AppRoutes.adminAddDoctor:
            return page(const DoctorRegisterScreen(isAdminAdd: true));
          case AppRoutes.adminMedicines:
            return page(const AdminMedicineManagementScreen());
          case AppRoutes.adminAddMedicine:
            return page(const AdminAddMedicineScreen());
          case AppRoutes.adminTransactions:
            return page(const AdminTransactionScreen());
          case AppRoutes.adminFilteredTransactions:
            return page(const AdminFilteredTransactionsScreen());
          case AppRoutes.adminReports:
            return page(const AdminReportScreen());
          case AppRoutes.adminConsultations:
            final dateArgs = args is Map ? asDynMap(args) : null;
            return page(AdminConsultationsScreen(
              startDate: dateArgs?['startDate'] as DateTime?,
              endDate: dateArgs?['endDate'] as DateTime?,
            ));
          case AppRoutes.adminIntegration:
            return page(const AdminIntegrationScreen());
          case AppRoutes.adminTickets:
            return page(const AdminTicketsScreen());
          case AppRoutes.adminSettings:
            return page(const AdminSettingsScreen());
          case AppRoutes.adminNotificationSettings:
            return page(const AdminNotificationSettingsScreen());
          case AppRoutes.adminUsers:
            return page(const AdminUserAccessScreen());
          case AppRoutes.adminUserDetail:
            return page(AdminUserDetailScreen(adminUser: asDynMap(args)));
          case AppRoutes.adminOwnerDetail:
            return page(AdminOwnerDetailScreen(owner: asDynMap(args)));
          default:
            return page(const NotFoundScreen());
        }
      },
    );
  }
}
