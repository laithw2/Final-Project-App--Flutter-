import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../data/alert_model.dart';
import '../data/alert_cache_dao.dart';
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
  /// [repository] and [cache] are injectable for tests; both default to the
  /// real implementations so `AlertsNotifier()` keeps working unchanged.
  AlertsNotifier({AlertsRepository? repository, AlertCacheDao? cache})
    : _repository = repository ?? const AlertsRepository(),
      _cache = cache ?? const AlertCacheDao();

  // ── Dependencies ────────────────────────────────────────────────────────
  final AlertsRepository _repository;
  final AlertCacheDao _cache;

  /// Cache scope key for the current worker feed (`worker:<userId>`), set by
  /// [loadAlerts] and reused by write-through updates like [confirmAlert].
  String? _feed;

  // ── State fields ─────────────────────────────────────────────────────────

  AlertsStatus _status = AlertsStatus.initial;
  String? _errorMessage;

  /// Unconfirmed alerts (conf == false) shown on the Alerts tab.
  final List<AlertModel> _activeAlerts = [];

  /// Confirmed alerts (conf == true) shown on the History tab.
  final List<AlertModel> _confirmedHistory = [];

  /// Most-recent alert used by the Home screen.
  AlertModel? _lastAlert;

  /// Currently selected history filter.
  AlertHistoryFilter _historyFilter = AlertHistoryFilter.all;

  /// IDs currently being confirmed (to show per-card loading state in UI).
  final Set<String> _confirmingIds = {};

  // ── Memoized derived state ──────────────────────────────────────────────
  // Recomputed only when the alert lists / filter change (see
  // [_recomputeDerived]) instead of on every getter read. Perf Plan 2.3.
  int _safetyScore = 100;
  int _alertsToday = 0;
  List<AlertModel> _filteredHistory = const [];

  // Non-copying unmodifiable views over the mutable lists, allocated once so
  // reads inside build() don't copy the whole collection each call. Perf 2.4.
  late final List<AlertModel> _activeAlertsView = UnmodifiableListView(
    _activeAlerts,
  );
  late final List<AlertModel> _confirmedHistoryView = UnmodifiableListView(
    _confirmedHistory,
  );
  late final Set<String> _confirmingIdsView = UnmodifiableSetView(
    _confirmingIds,
  );

  /// WebSocket channel for real-time updates
  WebSocketChannel? _channel;

  /// Optional callback invoked when the user taps an in-app notification
  /// banner. Set by the parent screen so the notifier can trigger navigation.
  VoidCallback? onNotificationTap;

  // ── Read-only getters ─────────────────────────────────────────────────────

  AlertsStatus get status => _status;
  String? get errorMessage => _errorMessage;
  List<AlertModel> get activeAlerts => _activeAlertsView;
  List<AlertModel> get confirmedHistory => _confirmedHistoryView;
  AlertModel? get lastAlert => _lastAlert;
  AlertHistoryFilter get historyFilter => _historyFilter;
  Set<String> get confirmingIds => _confirmingIdsView;

  /// Dynamic safety score (0–100), time-weighted by violation recency.
  /// Cached — recomputed in [_recomputeDerived] when the lists change.
  int get safetyScore => _safetyScore;

  /// Filtered history list based on [_historyFilter]. Cached.
  List<AlertModel> get filteredHistory => _filteredHistory;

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

  /// Count of alerts (active + confirmed) whose timestamp is today. Cached.
  int get alertsToday => _alertsToday;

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
    final feed = 'worker:$userId';
    _feed = feed;

    // 1. Cache-first: with nothing in memory yet, paint cached alerts instantly
    //    (no spinner). Falls back to the loading state on a cold, empty cache.
    //    WI-4b.
    if (_activeAlerts.isEmpty && _confirmedHistory.isEmpty) {
      final cached = await _cache.getByFeed(feed);
      if (cached.isNotEmpty) {
        _replaceAlerts(cached);
        _status = AlertsStatus.loaded;
        _recomputeDerived();
        notifyListeners();
      } else {
        _status = AlertsStatus.loading;
        _errorMessage = null;
        notifyListeners();
      }
    }

    // 2. Background refresh: fetch from the network, update the UI, and upsert
    //    the cache for next time. On failure keep showing cached data
    //    (offline-first) — only surface an error when nothing is cached.
    try {
      final all = await _repository.getUnifiedWorkerAlerts(
        userId: userId,
        token: token,
      );
      _replaceAlerts(all);
      _status = AlertsStatus.loaded;
      _errorMessage = null;
      await _cache.upsertAll(feed, all);
    } catch (e) {
      debugPrint('AlertsNotifier.loadAlerts refresh error: $e');
      if (_activeAlerts.isEmpty && _confirmedHistory.isEmpty) {
        _status = AlertsStatus.error;
        _errorMessage = 'خطأ في الاتصال. تأكد من اتصالك بالإنترنت.';
      }
    }

    _recomputeDerived();
    notifyListeners();
  }

  /// Clears and re-splits [all] into the active / confirmed lists, each sorted
  /// newest-first.
  void _replaceAlerts(List<AlertModel> all) {
    _activeAlerts.clear();
    _confirmedHistory.clear();
    for (final alert in all) {
      if (alert.conf) {
        _confirmedHistory.add(alert);
      } else {
        _activeAlerts.add(alert);
      }
    }
    _activeAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _confirmedHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));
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
        // Write-through so a screen re-entry reads the confirmed status from
        // cache rather than the stale active row. WI-4b.
        if (_feed != null) {
          await _cache.upsertAll(_feed!, [confirmed]);
        }
      }

      _confirmingIds.remove(alertId);
      _recomputeDerived();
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
    if (_lastAlert == null || alert.timestamp.isAfter(_lastAlert!.timestamp)) {
      _lastAlert = alert;
    }
    // Write-through so a background/foreground toggle or screen re-entry reads
    // this live alert from cache instead of losing it until the next fetch.
    // Fire-and-forget: the UI has already been updated in memory. WI-4d.
    if (_feed != null) {
      unawaited(_cache.upsertAll(_feed!, [alert]));
    }
    _recomputeDerived();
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
    _filteredHistory = _computeFilteredHistory();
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
    _recomputeDerived();
    _channel?.sink.close();
    _channel = null;
    notifyListeners();
  }

  // ── Derived-state recomputation ────────────────────────────────────────────

  /// Recomputes memoized derived state ([safetyScore], [alertsToday],
  /// [filteredHistory]) from the current lists. Call after any mutation to the
  /// alert lists or [_historyFilter], before [notifyListeners]. Perf Plan 2.3.
  void _recomputeDerived() {
    final all = [..._confirmedHistory, ..._activeAlerts];
    final now = DateTime.now();

    // Safety score — time-weighted penalty per violation, clamped to [0, 100].
    if (all.isEmpty) {
      _safetyScore = 100;
    } else {
      double penalty = 0;
      for (final alert in all) {
        final daysAgo = now.difference(alert.timestamp).inDays;
        if (daysAgo <= 7) {
          penalty += 5; // Recent — high impact
        } else if (daysAgo <= 30) {
          penalty += 3; // Mid-range — moderate impact
        } else {
          penalty += 1; // Old — fading impact
        }
      }
      _safetyScore = (100 - penalty).clamp(0, 100).toInt();
    }

    // Count of alerts (active + confirmed) whose timestamp is today.
    _alertsToday = all
        .where(
          (a) =>
              a.timestamp.year == now.year &&
              a.timestamp.month == now.month &&
              a.timestamp.day == now.day,
        )
        .length;

    _filteredHistory = _computeFilteredHistory();
  }

  List<AlertModel> _computeFilteredHistory() {
    if (_historyFilter == AlertHistoryFilter.all) {
      return UnmodifiableListView(_confirmedHistory);
    }
    final targetType = switch (_historyFilter) {
      AlertHistoryFilter.ppe => AlertType.ppe,
      AlertHistoryFilter.zone => AlertType.zone,
      AlertHistoryFilter.fall => AlertType.fall,
      AlertHistoryFilter.all => AlertType.unknown, // never reached
    };
    return List.unmodifiable(
      _confirmedHistory.where((a) => a.type == targetType),
    );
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
