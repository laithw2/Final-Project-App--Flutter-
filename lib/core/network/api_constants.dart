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

  // Alerts — Worker feature (legacy)
  static const String alertsByUsernamePath = '/api/Alerts/getByUserName';
  static const String confirmAlertPath = '/api/Alerts/confirmationAlert';
  static const String lastAlertPath = '/api/Alerts/lastAlert';

  // Alerts — Worker feature: per-type endpoints (userId in path)
  static const String workerPpeAlertsPath  = '/api/ppe-alerts/user/';
  static const String workerFallAlertsPath = '/api/fall-alerts/user/';
  // Zone alerts for workers — NOT READY YET (backend pending)

  // Alerts — Officer feature: Known Workers (imgImage is null)
  static const String ppeKnownAlertsPath  = '/api/ppe-alerts/allAlerts';
  static const String fallKnownAlertsPath = '/api/fall-alerts/allAlerts';
  static const String zoneKnownAlertsPath = '/api/zone-alerts/allAlerts';

  // Alerts — Officer feature: Unknown Workers (imgImage contains base64)
  static const String ppeUnknownAlertsPath  = '/api/ppe-alerts/getAlertsToConfirm';
  static const String fallUnknownAlertsPath = '/api/fall-alerts/getAlertsToConfirm';
  static const String zoneUnknownAlertsPath = '/api/zone-alerts/getAlertsToConfirm';

  // Alerts — Single-alert detail (imgImage / full payload), fetched on-demand
  // when a card is tapped. The alert id is appended to the prefix, e.g.
  //   GET /api/ppe-alerts/{alertId}
  // Bulk list endpoints above no longer return the heavy base64 image.
  static const String ppeAlertDetailPath  = '/api/ppe-alerts/';
  static const String fallAlertDetailPath = '/api/fall-alerts/';
  static const String zoneAlertDetailPath = '/api/zone-alerts/';

  // Dashboard — Officer analytics summary
  static const String officerDashboardPath = '/api/dashboard/officerDashboard';

  // Officer confirm — assign a worker to an alert
  static const String officerConfirmPath = '/api/ppe-alerts/officerConfirm';

  // Export — Report listing and PDF download
  static const String exportFilteringPath = '/Export/export-filtering';
  static const String exportDownloadPath  = '/Export/download';
}
