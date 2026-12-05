import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/providers/auth_providers.dart';
import '../../features/authentication/screens/forgot_password_screen.dart';
import '../../features/authentication/screens/login_screen.dart';
import '../../features/authentication/screens/register_screen.dart';
import '../../features/authentication/screens/splash_screen.dart';
import '../../features/authentication/screens/welcome_screen.dart';
import '../../features/community/screens/community_mine_screen.dart';
import '../../features/community/screens/community_report_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/emergency/screens/duress_screen.dart';
import '../../features/emergency/screens/emergency_screen.dart';
import '../../features/emergency_contacts/screens/contacts_screen.dart';
import '../../features/evidence/screens/evidence_screen.dart';
import '../../features/history/screens/history_screen.dart';
import '../../features/journey_guardian/screens/journey_active_screen.dart';
import '../../features/journey_guardian/screens/journey_create_screen.dart';
import '../../features/journey_guardian/screens/journey_list_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/profile/screens/data_management_screen.dart';
import '../../features/profile/screens/help_screen.dart';
import '../../features/profile/screens/notifications_screen.dart';
import '../../features/profile/screens/permissions_screen.dart';
import '../../features/profile/screens/privacy_screen.dart';
import '../../features/profile/screens/profile_edit_screen.dart';
import '../../features/profile/screens/recording_prefs_screen.dart';
import '../../features/protection_mode/screens/protection_screen.dart';
import '../../features/safe_routes/screens/route_plan_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import 'app_routes.dart';

/// Screens reachable while signed out.
const Set<String> _authRoutes = {
  AppRoutes.welcome,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
};

/// The router, rebuilt only when the auth session changes. The redirect guard is the
/// single place that decides between welcome → onboarding → app, so screens never
/// have to guess where to navigate after a successful call.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref.listen<AuthState>(authControllerProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = refresh.value;
      final path = state.matchedLocation;

      if (auth.isUnknown) {
        return path == AppRoutes.splash ? null : AppRoutes.splash;
      }
      if (!auth.isAuthenticated) {
        return _authRoutes.contains(path) ? null : AppRoutes.welcome;
      }
      if (!auth.onboardingCompleted) {
        return path == AppRoutes.onboarding ? null : AppRoutes.onboarding;
      }
      // Signed in and onboarded: keep them out of the pre-auth screens.
      if (path == AppRoutes.splash ||
          path == AppRoutes.onboarding ||
          _authRoutes.contains(path)) {
        return AppRoutes.app;
      }
      return null;
    },
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.welcome, builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: AppRoutes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(path: AppRoutes.onboarding, builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: AppRoutes.app, builder: (_, _) => const DashboardScreen()),
      GoRoute(path: AppRoutes.contacts, builder: (_, _) => const ContactsScreen()),
      GoRoute(path: AppRoutes.protection, builder: (_, _) => const ProtectionScreen()),
      GoRoute(path: AppRoutes.emergency, builder: (_, _) => const EmergencyScreen()),
      GoRoute(path: AppRoutes.duress, builder: (_, _) => const DuressScreen()),
      GoRoute(path: AppRoutes.routePlan, builder: (_, _) => const RoutePlanScreen()),
      GoRoute(path: AppRoutes.journeyList, builder: (_, _) => const JourneyListScreen()),
      GoRoute(
        path: AppRoutes.journeyCreate,
        builder: (_, _) => const JourneyCreateScreen(),
      ),
      GoRoute(
        path: AppRoutes.journeyActive,
        builder: (_, state) => JourneyActiveScreen(journeyId: state.extra as String?),
      ),
      GoRoute(
        path: AppRoutes.communityReport,
        builder: (_, _) => const CommunityReportScreen(),
      ),
      GoRoute(
        path: AppRoutes.communityMine,
        builder: (_, _) => const CommunityMineScreen(),
      ),
      GoRoute(path: AppRoutes.evidence, builder: (_, _) => const EvidenceScreen()),
      GoRoute(path: AppRoutes.history, builder: (_, _) => const HistoryScreen()),
      GoRoute(
        path: AppRoutes.profileEdit,
        builder: (_, _) => const ProfileEditScreen(),
      ),
      GoRoute(
        path: AppRoutes.permissions,
        builder: (_, _) => const PermissionsScreen(),
      ),
      GoRoute(path: AppRoutes.privacy, builder: (_, _) => const PrivacyScreen()),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.recordingPrefs,
        builder: (_, _) => const RecordingPrefsScreen(),
      ),
      GoRoute(
        path: AppRoutes.dataManagement,
        builder: (_, _) => const DataManagementScreen(),
      ),
      GoRoute(path: AppRoutes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(path: AppRoutes.help, builder: (_, _) => const HelpScreen()),
    ],
  );
});
