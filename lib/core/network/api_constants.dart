/// Central API configuration for the Salamtak backend.
class ApiConstants {
  ApiConstants._();

  static const String baseUrl = 'http://62.84.179.155:8080';

  // Auth
  static const String loginPath = '/auth/login';

  // Users (GET = list, POST = create, DELETE = remove)
  static const String usersPath = '/users';

  // Update user role
  static const String updateRolePath = '/users/updateRole';

  // Update user password
  static const String updatePasswordPath = '/users/updatePassword';

  // Profile — search user by username or ID
  static const String searchByKeyPath = '/users/SearchByKey';

  // Alerts — Worker feature
  static const String alertsByUsernamePath = '/api/Alerts/getByUserName';
  static const String confirmAlertPath = '/api/Alerts/confirmationAlert';
  static const String lastAlertPath = '/api/Alerts/lastAlert';

  // Alerts — Officer feature (all alerts, no username filter)
  static const String officerAlertsPath = '/api/Alerts';

  // Alerts — Unknown-worker alerts only (officer confirm flow)
  static const String unknownWorkerAlertsPath =
      '/api/Alerts/getAlertsToConfirm';

  // Dashboard — Officer analytics summary
  static const String officerDashboardPath = '/api/dashboard/officerDashboard';

  // Officer confirm — assign a worker to an alert
  static const String officerConfirmPath = '/api/ppe-alerts/officerConfirm';

  // Export — Report listing and PDF download
  static const String exportFilteringPath = '/Export/export-filtering';
  static const String exportDownloadPath  = '/Export/download';
}
