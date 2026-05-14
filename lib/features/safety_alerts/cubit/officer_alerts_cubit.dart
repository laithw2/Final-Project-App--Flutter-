import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../data/alert_model.dart';
import '../data/alerts_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Pagination constant
// ─────────────────────────────────────────────────────────────────────────────

const int _kPageLimit = 20;

// ─────────────────────────────────────────────────────────────────────────────
//  Filter mode — which API feeds the list
// ─────────────────────────────────────────────────────────────────────────────

enum AlertFilterMode { all, unknown }

// ─────────────────────────────────────────────────────────────────────────────
//  States
// ─────────────────────────────────────────────────────────────────────────────

abstract class OfficerAlertsState {
  const OfficerAlertsState();
}

class OfficerAlertsInitial extends OfficerAlertsState {
  const OfficerAlertsInitial();
}

class OfficerAlertsLoading extends OfficerAlertsState {
  const OfficerAlertsLoading();
}

class OfficerAlertsLoaded extends OfficerAlertsState {
  final List<AlertModel> alerts;

  /// Set of alertIds that arrived via WebSocket and have not been tapped yet.
  final Set<String> newAlertIds;

  /// The last page number that was successfully fetched.
  final int currentPage;

  /// True when an API page returned fewer items than [_kPageLimit] (no more data).
  final bool hasReachedMax;

  /// True while a fetchMore request is in-flight (shows bottom loader in UI).
  final bool isFetchingMore;

  /// Which API feed is active: all alerts or unknown-worker only.
  final AlertFilterMode currentFilter;

  const OfficerAlertsLoaded({
    required this.alerts,
    this.newAlertIds = const {},
    this.currentPage = 1,
    this.hasReachedMax = false,
    this.isFetchingMore = false,
    this.currentFilter = AlertFilterMode.all,
  });

  OfficerAlertsLoaded copyWith({
    List<AlertModel>? alerts,
    Set<String>? newAlertIds,
    int? currentPage,
    bool? hasReachedMax,
    bool? isFetchingMore,
    AlertFilterMode? currentFilter,
  }) {
    return OfficerAlertsLoaded(
      alerts: alerts ?? this.alerts,
      newAlertIds: newAlertIds ?? this.newAlertIds,
      currentPage: currentPage ?? this.currentPage,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isFetchingMore: isFetchingMore ?? this.isFetchingMore,
      currentFilter: currentFilter ?? this.currentFilter,
    );
  }
}

class OfficerAlertsError extends OfficerAlertsState {
  final String message;
  const OfficerAlertsError(this.message);
}

/// Emitted while the officer-confirm API call is in-flight.
class OfficerAlertsAssigningWorker extends OfficerAlertsState {
  /// The alertId being assigned so the UI can target a specific card.
  final String alertId;
  const OfficerAlertsAssigningWorker(this.alertId);
}

/// Emitted once the API call succeeds and the list has been updated.
class OfficerAlertsAssignSuccess extends OfficerAlertsState {
  final String alertId;

  /// Updated list already contains the patched alert.
  final OfficerAlertsLoaded updatedLoaded;
  const OfficerAlertsAssignSuccess({
    required this.alertId,
    required this.updatedLoaded,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

/// Manages officer alert state: paginated REST fetch, WebSocket real-time push,
/// and manual worker assignment.
class OfficerAlertsCubit extends Cubit<OfficerAlertsState> {
  OfficerAlertsCubit() : super(const OfficerAlertsInitial());

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSubscription;

  // ── token cache (set on first loadAlerts, reused for fetchMore) ───────────
  String _token = '';

  /// Active filter — determines which API is called.
  AlertFilterMode _currentFilter = AlertFilterMode.all;

  /// Optional callback invoked when the user taps an in-app notification
  /// banner. Set by the parent view so the cubit can trigger navigation.
  VoidCallback? onNotificationTap;

  // ── Public actions ────────────────────────────────────────────────────────

  /// Switches between "all alerts" and "unknown workers" feeds.
  /// Resets pagination and loads page 1 from the selected API.
  Future<void> changeFilter(AlertFilterMode mode) async {
    if (_currentFilter == mode) return;
    _currentFilter = mode;
    await _loadPage1();
  }

  /// Fetches page 1 and resets all pagination state.
  Future<void> loadAlerts({required String token}) async {
    _token = token;
    await _loadPage1();
  }

  Future<void> _loadPage1() async {
    emit(const OfficerAlertsLoading());
    try {
      final alerts = _currentFilter == AlertFilterMode.all
          ? await AlertsService.fetchOfficerAlerts(
              token: _token,
              page: 1,
              limit: _kPageLimit,
            )
          : await AlertsService.fetchUnknownWorkerAlerts(
              token: _token,
              page: 1,
              limit: _kPageLimit,
            );
      // Sort newest-first
      alerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      emit(
        OfficerAlertsLoaded(
          alerts: alerts,
          currentPage: 1,
          hasReachedMax: alerts.length < _kPageLimit,
          currentFilter: _currentFilter,
        ),
      );
    } catch (e) {
      debugPrint('OfficerAlertsCubit._loadPage1 error: $e');
      emit(
        const OfficerAlertsError(
          'خطأ في تحميل التنبيهات. تحقق من اتصالك بالإنترنت.',
        ),
      );
    }
  }

  /// Fetches the next page and appends the results.
  ///
  /// No-op if:
  ///  - current state is not [OfficerAlertsLoaded]
  ///  - [hasReachedMax] is true (nothing more to load)
  ///  - [isFetchingMore] is true (request already in-flight)
  Future<void> fetchMoreAlerts() async {
    final current = state;
    if (current is! OfficerAlertsLoaded) return;
    if (current.hasReachedMax || current.isFetchingMore) return;

    // Show bottom loader
    emit(current.copyWith(isFetchingMore: true));

    try {
      final nextPage = current.currentPage + 1;
      final newAlerts = _currentFilter == AlertFilterMode.all
          ? await AlertsService.fetchOfficerAlerts(
              token: _token,
              page: nextPage,
              limit: _kPageLimit,
            )
          : await AlertsService.fetchUnknownWorkerAlerts(
              token: _token,
              page: nextPage,
              limit: _kPageLimit,
            );

      // Sort the new page newest-first before merging
      newAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      final reached = newAlerts.isEmpty || newAlerts.length < _kPageLimit;

      emit(
        current.copyWith(
          alerts: [...current.alerts, ...newAlerts], // append
          currentPage: nextPage,
          hasReachedMax: reached,
          isFetchingMore: false,
        ),
      );
    } catch (e) {
      debugPrint('OfficerAlertsCubit.fetchMoreAlerts error: $e');
      // Restore previous state minus the loader so the list stays usable
      emit(current.copyWith(isFetchingMore: false));
    }
  }

  // ── WebSocket ─────────────────────────────────────────────────────────────

  /// Connects to the global WebSocket and pushes new alerts to the top of
  /// the list with a "new" badge.
  void connectWebSocket({required String userId}) {
    if (_channel != null) return; // already connected

    final wsUrl = Uri.parse('ws://62.84.179.155:8080/alerts?userId=$userId');
    try {
      _channel = WebSocketChannel.connect(wsUrl);
      debugPrint('🟢 Officer WebSocket Connected: $wsUrl');

      _wsSubscription = _channel!.stream.listen(
        (message) {
          debugPrint('📥 Officer WS Message: $message');
          try {
            final Map<String, dynamic> data = jsonDecode(message as String);
            final newAlert = AlertModel.fromJson(data);
            pushLiveAlert(newAlert);
          } catch (e) {
            debugPrint('⚠️ Officer WS parse error: $e');
          }
        },
        onError: (error) {
          debugPrint('🔴 Officer WebSocket Error: $error');
          _channel = null;
        },
        onDone: () {
          debugPrint('⚪ Officer WebSocket Disconnected');
          _channel = null;
        },
      );
    } catch (e) {
      debugPrint('🔴 Failed to connect Officer WebSocket: $e');
    }
  }

  /// Disconnects the WebSocket without closing the cubit.
  void disconnectWebSocket() {
    _wsSubscription?.cancel();
    _wsSubscription = null;
    _channel?.sink.close();
    _channel = null;
    debugPrint('⚪ Officer WebSocket cleanly disconnected (app backgrounded)');
  }

  /// Inserts a live-arriving alert at index 0 (top) without affecting pagination.
  ///
  /// When the "unknown workers" filter is active, only alerts with an unknown
  /// worker are added to the list (matching the API filter).
  void pushLiveAlert(AlertModel alert) {
    final current = state;
    if (current is! OfficerAlertsLoaded) return;

    // Skip alerts that don't match the active filter
    if (_currentFilter == AlertFilterMode.unknown && alert.isWorkerKnown) {
      return;
    }

    final updatedAlerts = [alert, ...current.alerts];
    final updatedNewIds = {...current.newAlertIds, alert.alertId};

    // Preserve all pagination fields — only prepend to the list
    emit(current.copyWith(alerts: updatedAlerts, newAlertIds: updatedNewIds));

    // Show in-app notification banner
    InAppNotificationService.instance.show(
      alert: alert,
      onTap: onNotificationTap,
    );
  }

  /// Clears the "new" badge after the officer has tapped on the card.
  void clearNewBadge(String alertId) {
    final current = state;
    if (current is! OfficerAlertsLoaded) return;

    final updatedNewIds = {...current.newAlertIds}..remove(alertId);
    emit(current.copyWith(newAlertIds: updatedNewIds));
  }

  /// Calls POST /api/ppe-alerts/officerConfirm, then patches the in-memory
  /// alert list so [isWorkerKnown] becomes true and the screenshot is hidden.
  ///
  /// State flow:
  ///   [OfficerAlertsAssigningWorker] → [OfficerAlertsAssignSuccess]
  ///                                 \u2192 [OfficerAlertsError] (on failure,
  ///                                      previous loaded state is restored)
  Future<void> assignWorker({
    required String alertId,
    required String workerUsername,
    required String workerUserId,
    required String workerDisplayName,
  }) async {
    final previous = state;
    if (previous is! OfficerAlertsLoaded) return;

    // 1. Show loading indicator
    emit(OfficerAlertsAssigningWorker(alertId));

    try {
      // 2. Call the real API
      await AlertsService.assignWorkerToAlert(
        token: _token,
        alertId: alertId,
        username: workerUsername,
        userId: workerUserId,
      );

      // 3. Patch the alert in the current list
      final updatedAlerts = previous.alerts.map((a) {
        if (a.alertId == alertId) {
          return a.copyWithWorker(
            workerId: workerUserId,
            workerName: workerDisplayName,
          );
        }
        return a;
      }).toList();

      final updatedLoaded = previous.copyWith(alerts: updatedAlerts);

      // 4. Emit success — UI rebuilds with isWorkerKnown = true → hides screenshot
      emit(
        OfficerAlertsAssignSuccess(
          alertId: alertId,
          updatedLoaded: updatedLoaded,
        ),
      );

      // 5. Immediately settle back to the loaded state so the list is normal again
      emit(updatedLoaded);
    } catch (e) {
      debugPrint('OfficerAlertsCubit.assignWorker error: $e');
      // Restore the previous loaded state so the list is still usable
      emit(previous);
      emit(OfficerAlertsError('فشل تعيين العامل. حاول مجدداً.'));
      // Recover back to loaded after emitting error so BlocBuilder sees it
      emit(previous);
    }
  }

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    _channel?.sink.close();
    return super.close();
  }
}
