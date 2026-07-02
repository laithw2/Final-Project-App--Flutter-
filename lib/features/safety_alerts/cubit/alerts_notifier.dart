import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../data/alert_model.dart';
import '../data/alerts_repository.dart';
import '../data/alerts_service.dart';
import 'alert_notification_args.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Status & filter enums
// ─────────────────────────────────────────────────────────────────────────────

enum AlertsStatus { initial, loading, loaded, error }

/// Filter applied to the confirmed (history) list.
enum AlertHistoryFilter { all, ppe, zone, fall }

// ─────────────────────────────────────────────────────────────────────────────
//  AlertsNotifier — Cubit-style state manager (ChangeNotifier)
//
//  Design intent:
//   • Mirrors Cubit semantics so it can be swapped to flutter_bloc later.
//   • [loadAlerts] does the initial fetch and splits alerts into two lists.
//   • [confirmAlert] calls the API and moves the item active → history.
//   • [pushRealTimeAlert] is the WebSocket hook — inserts a new live alert.
//   • [loadLastAlert] fetches only the most-recent alert for the Home page.
// ─────────────────────────────────────────────────────────────────────────────

class AlertsNotifier extends ChangeNotifier {
  // ── Dependencies ────────────────────────────────────────────────────────
  final AlertsRepository _repository = const AlertsRepository();

  // ── State fields ─────────────────────────────────────────────────────────

  AlertsStatus _status        = AlertsStatus.initial;
  String?       _errorMessage;

  /// Unconfirmed alerts (conf == false) shown on the Alerts tab.
  final List<AlertModel> _activeAlerts    = [];

  /// Confirmed alerts (conf == true) shown on the History tab.
  final List<AlertModel> _confirmedHistory = [];

  /// Most-recent alert used by the Home screen.
  AlertModel? _lastAlert;

  /// Currently selected history filter.
  AlertHistoryFilter _historyFilter = AlertHistoryFilter.all;

  /// IDs currently being confirmed (to show per-card loading state in UI).
  final Set<String> _confirmingIds = {};

  /// Dynamic safety score (0–100) computed from the worker's violation history.
  ///
  /// Starts at 100 and applies a time-weighted penalty per violation:
  ///   • Last 7 days  → −5 pts (recent violations weigh heavily)
  ///   • 8–30 days    → −3 pts (moderate impact)
  ///   • 31+ days     → −1 pt  (fading impact over time)
  ///
  /// Clamped to [0, 100].
  int get safetyScore {
    final allAlerts = [..._confirmedHistory, ..._activeAlerts];
    if (allAlerts.isEmpty) return 100;

    final now = DateTime.now();
    double penalty = 0;

    for (final alert in allAlerts) {
      final daysAgo = now.difference(alert.timestamp).inDays;
      if (daysAgo <= 7) {
        penalty += 5; // Recent — high impact
      } else if (daysAgo <= 30) {
        penalty += 3; // Mid-range — moderate impact
      } else {
        penalty += 1; // Old — fading impact
      }
    }

    return (100 - penalty).clamp(0, 100).toInt();
  }

  /// WebSocket channel for real-time updates
  WebSocketChannel? _channel;

  /// Optional callback invoked when the user taps an in-app notification
  /// banner. Set by the parent screen so the notifier can trigger navigation.
  VoidCallback? onNotificationTap;

  // ── Read-only getters ─────────────────────────────────────────────────────

  AlertsStatus         get status          => _status;
  String?              get errorMessage     => _errorMessage;
  List<AlertModel>     get activeAlerts     => List.unmodifiable(_activeAlerts);
  List<AlertModel>     get confirmedHistory => List.unmodifiable(_confirmedHistory);
  AlertModel?          get lastAlert        => _lastAlert;
  AlertHistoryFilter   get historyFilter    => _historyFilter;
  Set<String>          get confirmingIds    => Set.unmodifiable(_confirmingIds);

  /// Filtered history list based on [_historyFilter].
  List<AlertModel> get filteredHistory {
    if (_historyFilter == AlertHistoryFilter.all) {
      return List.unmodifiable(_confirmedHistory);
    }
    final targetType = switch (_historyFilter) {
      AlertHistoryFilter.ppe  => AlertType.ppe,
      AlertHistoryFilter.zone => AlertType.zone,
      AlertHistoryFilter.fall => AlertType.fall,
      AlertHistoryFilter.all  => AlertType.unknown, // never reached
    };
    return _confirmedHistory
        .where((a) => a.type == targetType)
        .toList(growable: false);
  }

  /// Safety hours = time elapsed since the last alert's timestamp.
  /// Returns 0 if there is no last alert.
  int get safetyHours {
    if (_lastAlert == null) return 0;
    final diff = DateTime.now().difference(_lastAlert!.timestamp);
    return diff.inHours.abs();
  }

  /// True when the worker has no unconfirmed violations.
  ///
  /// Uses the [_activeAlerts] list (populated by [loadAlerts]) rather than
  /// [_lastAlert] because the last-alert endpoint returns the most recent
  /// alert *ever* — which may be old or from a different data source.
  bool get isCompliant => _activeAlerts.isEmpty;

  /// Count of alerts (active + confirmed) whose timestamp is today.
  int get alertsToday {
    final now = DateTime.now();
    return [..._activeAlerts, ..._confirmedHistory]
        .where((a) =>
            a.timestamp.year == now.year &&
            a.timestamp.month == now.month &&
            a.timestamp.day == now.day)
        .length;
  }

  /// Human-readable relative time since the last incident.
  /// Returns 'لا يوجد' if there has never been an alert.
  String get lastIncidentLabel {
    if (_lastAlert == null) return 'لا يوجد';
    final diff = DateTime.now().difference(_lastAlert!.timestamp);
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays < 30) return 'منذ ${diff.inDays} يوم';
    return 'منذ ${(diff.inDays / 30).floor()} شهر';
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Fetches all alerts for the worker from the new per-type endpoints
  /// (PPE + Fall, concurrently via [AlertsRepository]) and splits them
  /// into active / history.
  ///
  /// [userId] is embedded in the API path: `/api/ppe-alerts/user/{userId}`.
  Future<void> loadAlerts({
    required String token,
    required String userId,
  }) async {
    _status = AlertsStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final all = await _repository.getUnifiedWorkerAlerts(
        userId: userId,
        token: token,
      );

      _activeAlerts.clear();
      _confirmedHistory.clear();

      for (final alert in all) {
        if (alert.conf) {
          _confirmedHistory.add(alert);
        } else {
          _activeAlerts.add(alert);
        }
      }

      // Already sorted newest-first by the repository, but re-sort each
      // sub-list independently since we split by conf status.
      _activeAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _confirmedHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      _status = AlertsStatus.loaded;
    } catch (e) {
      _status = AlertsStatus.error;
      _errorMessage = 'خطأ في الاتصال. تأكد من اتصالك بالإنترنت.';
      debugPrint('AlertsNotifier.loadAlerts error: $e');
    }

    notifyListeners();
  }

  /// Fetches the most-recent alert for the Worker Home screen.
  Future<void> loadLastAlert({required String token}) async {
    try {
      _lastAlert = await AlertsService.fetchLastAlert(token: token);
      notifyListeners();
    } catch (e) {
      debugPrint('AlertsNotifier.loadLastAlert error: $e');
      // Don't change global status — home page has its own fallback UI.
    }
  }

  /// Confirms a single alert:
  ///   1. Calls the backend.
  ///   2. Moves the alert from [_activeAlerts] to [_confirmedHistory].
  Future<bool> confirmAlert({
    required String token,
    required String alertId,
  }) async {
    _confirmingIds.add(alertId);
    notifyListeners();

    try {
      await AlertsService.confirmAlerts(token: token, alertIds: [alertId]);

      // Find and move the alert
      final idx = _activeAlerts.indexWhere((a) => a.alertId == alertId);
      if (idx != -1) {
        final confirmed = _activeAlerts.removeAt(idx).copyWithConfirmed();
        _confirmedHistory.insert(0, confirmed); // newest first
      }

      _confirmingIds.remove(alertId);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('AlertsNotifier.confirmAlert error: $e');
      _confirmingIds.remove(alertId);
      notifyListeners();
      return false;
    }
  }

  /// WebSocket hook — call this when a real-time alert arrives over the socket.
  /// The alert is inserted at the top of the active list and listeners notified.
  void pushRealTimeAlert(AlertModel alert) {
    if (alert.conf) {
      _confirmedHistory.insert(0, alert);
    } else {
      _activeAlerts.insert(0, alert);
    }
    // Also update lastAlert if this is newer
    if (_lastAlert == null ||
        alert.timestamp.isAfter(_lastAlert!.timestamp)) {
      _lastAlert = alert;
    }
    notifyListeners();

    // Show in-app notification banner
    final notifArgs = AlertNotificationArgs.fromAlert(alert);
    InAppNotificationService.instance.show(
      title: notifArgs.title,
      body: notifArgs.body,
      workerName: notifArgs.workerName,
      formattedTime: notifArgs.formattedTime,
      accentColor: notifArgs.accentColor,
      icon: notifArgs.icon,
      gradientStart: notifArgs.gradientStart,
      gradientEnd: notifArgs.gradientEnd,
      onTap: onNotificationTap,
    );
  }

  /// Changes the active filter for the history list.
  void setHistoryFilter(AlertHistoryFilter filter) {
    if (_historyFilter == filter) return;
    _historyFilter = filter;
    notifyListeners();
  }

  /// Resets to initial state (e.g., on logout).
  void reset() {
    _status = AlertsStatus.initial;
    _errorMessage = null;
    _activeAlerts.clear();
    _confirmedHistory.clear();
    _lastAlert = null;
    _historyFilter = AlertHistoryFilter.all;
    _confirmingIds.clear();
    _channel?.sink.close();
    _channel = null;
    notifyListeners();
  }

  /// Connects to the WebSocket for real-time updates.
  void connectWebSocket({required String userId}) {
    if (_channel != null) return; // already connected

    final wsUrl = Uri.parse('ws://62.84.179.155:8080/alerts?userId=$userId');
    try {
      _channel = WebSocketChannel.connect(wsUrl);
      debugPrint('🟢 WebSocket Connected: $wsUrl');

      _channel!.stream.listen(
        (message) {
          debugPrint('📥 WebSocket Message received: $message');
          try {
            final Map<String, dynamic> data = jsonDecode(message);
            final newAlert = AlertModel.fromJson(data);
            pushRealTimeAlert(newAlert);
          } catch (e) {
            debugPrint('⚠️ Error parsing WebSocket message: $e');
          }
        },
        onError: (error) {
          debugPrint('🔴 WebSocket Error: $error');
          _channel = null;
        },
        onDone: () {
          debugPrint('⚪ WebSocket Disconnected');
          _channel = null;
        },
      );
    } catch (e) {
      debugPrint('🔴 Failed to connect WebSocket: $e');
    }
  }

  /// Disconnects the WebSocket.
  /// Call this when the app goes to background so no messages are received
  /// while the UI is not visible.
  void disconnectWebSocket() {
    _channel?.sink.close();
    _channel = null;
    debugPrint('⚪ WebSocket cleanly disconnected (app backgrounded)');
  }

  @override
  void dispose() {
    _channel?.sink.close();
    super.dispose();
  }
}

