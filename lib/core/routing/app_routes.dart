/// Canonical route paths. Kept separate from the router so screens can reference
/// paths without importing the router (which would create a cycle).
abstract final class AppRoutes {
  const AppRoutes._();

  static const String splash = '/splash';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String onboarding = '/onboarding';

  static const String app = '/app';

  static const String contacts = '/contacts';
  static const String contactEdit = '/contacts/edit';
  static const String protection = '/protection';
  static const String emergency = '/emergency';
  static const String duress = '/duress';

  static const String routePlan = '/routes/plan';
  static const String journeyList = '/journeys';
  static const String journeyCreate = '/journeys/create';
  static const String journeyActive = '/journeys/active';

  static const String communityReport = '/community/report';
  static const String communityMine = '/community/mine';

  static const String evidence = '/evidence';
  static const String history = '/history';

  static const String profileEdit = '/profile/edit';
  static const String permissions = '/profile/permissions';
  static const String privacy = '/profile/privacy';
  static const String notifications = '/profile/notifications';
  static const String recordingPrefs = '/profile/recording';
  static const String dataManagement = '/profile/data';
  static const String settings = '/settings';
  static const String help = '/help';
}
