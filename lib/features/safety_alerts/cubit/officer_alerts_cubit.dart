import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../data/alert_cache_dao.dart';
import '../data/alert_model.dart';
import '../data/alerts_repository.dart';
import '../data/alerts_service.dart';
import 'alert_notification_args.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Pagination constant
// ─────────────────────────────────────────────────────────────────────────────

const int _kPageLimit = 20;

// ─────────────────────────────────────────────────────────────────────────────
//  Filter enums are defined in alerts_repository.dart:
//    • AlertFilterMode { all, unknown }
//    • AlertTypeFilter { all, ppe, fall, zone }
//
//  Re-exported here so the UI can import from a single file.
// ─────────────────────────────────────────────────────────────────────────────

// (AlertFilterMode and AlertTypeFilter are imported from alerts_repository.dart)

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

  /// True when ALL concurrently dispatched endpoints returned fewer items
  /// than [_kPageLimit] — i.e., no more data on any table.
  final bool hasReachedMax;

  /// True while a fetchMore request is in-flight (shows bottom loader in UI).
  final bool isFetchingMore;

  /// Which API feed is active: all alerts or unknown-worker only.
  final AlertFilterMode currentFilter;

  /// Which alert type is active: all, ppe, fall, or zone.
  final AlertTypeFilter currentTypeFilter;

  const OfficerAlertsLoaded({
    required this.alerts,
    this.newAlertIds = const {},
    this.currentPage = 1,
    this.hasReachedMax = false,
    this.isFetchingMore = false,
    this.currentFilter = AlertFilterMode.all,
    this.currentTypeFilter = AlertTypeFilter.all,
  });

  OfficerAlertsLoaded copyWith({
    List<AlertModel>? alerts,
    Set<String>? newAlertIds,
    int? currentPage,
    bool? hasReachedMax,
    bool? isFetchingMore,
    AlertFilterMode? currentFilter,
    AlertTypeFilter? currentTypeFilter,
  }) {
    return OfficerAlertsLoaded(
      alerts: alerts ?? this.alerts,
      newAlertIds: newAlertIds ?? this.newAlertIds,
      currentPage: currentPage ?? this.currentPage,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isFetchingMore: isFetchingMore ?? this.isFetchingMore,
      currentFilter: currentFilter ?? this.currentFilter,
      currentTypeFilter: currentTypeFilter ?? this.currentTypeFilter,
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

/// Manages officer alert state: paginated REST fetch via the aggregator
/// repository, WebSocket real-time push, and manual worker assignment.
class OfficerAlertsCubit extends Cubit<OfficerAlertsState> {
  /// [repository] and [cache] are injectable for tests; both default to the
  /// real implementations so `OfficerAlertsCubit()` keeps working unchanged.
  OfficerAlertsCubit({AlertsRepository? repository, AlertCacheDao? cache})
    : _repository = repository ?? const AlertsRepository(),
      _cache = cache ?? const AlertCacheDao(),
      super(const OfficerAlertsInitial());

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSubscription;

  // ── Dependencies ──────────────────────────────────────────────────────────
  final AlertsRepository _repository;
  final AlertCacheDao _cache;

  /// Cache scope key for the active filter combination (e.g. `officer:ppe:unknown`).
  String get _feed =>
      'officer:${_currentTypeFilter.name}:${_currentFilter.name}';

  // ── token cache (set on first loadAlerts, reused for fetchMore) ───────────
  String _token = '';

  /// Active worker-anonymity filter — determines known vs unknown endpoints.
  AlertFilterMode _currentFilter = AlertFilterMode.all;

  /// Active alert-type filter — determines which type endpoints to dispatch.
  AlertTypeFilter _currentTypeFilter = AlertTypeFilter.all;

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

  /// Switches the alert type filter (all / ppe / fall / zone).
  /// Resets pagination and loads page 1 from the selected API combination.
  Future<void> changeTypeFilter(AlertTypeFilter filter) async {
    if (_currentTypeFilter == filter) return;
    _currentTypeFilter = filter;
    await _loadPage1();
  }

  /// Fetches page 1 and resets all pagination state.
  Future<void> loadAlerts({required String token}) async {
    _token = token;
    await _loadPage1();
  }

  Future<void> _loadPage1() async {
    final feed = _feed;

    // 1. Cache-first: show cached page 1 instantly (no spinner if cached). WI-4c.
    final cached = await _cache.getByFeed(feed, limit: _kPageLimit);
    if (cached.isNotEmpty) {
      emit(
        OfficerAlertsLoaded(
          alerts: cached,
          currentPage: 1,
          hasReachedMax: false, // unknown until the network confirms
          currentFilter: _currentFilter,
          currentTypeFilter: _currentTypeFilter,
        ),
      );
    } else {
      emit(const OfficerAlertsLoading());
    }

    // 2. Background refresh: network page 1 → upsert cache → re-emit. On failure
    //    keep cached data (offline-first); only error on a cold cache.
    try {
      final result = await _repository.getUnifiedAlerts(
        token: _token,
        page: 1,
        limit: _kPageLimit,
        filterMode: _currentFilter,
        typeFilter: _currentTypeFilter,
      );

      await _cache.upsertAll(feed, result.alerts);

      emit(
        OfficerAlertsLoaded(
          alerts: result.alerts,
          currentPage: 1,
          hasReachedMax: result.hasReachedMax,
          currentFilter: _currentFilter,
          currentTypeFilter: _currentTypeFilter,
        ),
      );
    } catch (e) {
      debugPrint('OfficerAlertsCubit._loadPage1 error: $e');
      if (state is! OfficerAlertsLoaded) {
        emit(
          const OfficerAlertsError(
            'خطأ في تحميل التنبيهات. تحقق من اتصالك بالإنترنت.',
          ),
        );
      }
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
      final result = await _repository.getUnifiedAlerts(
        token: _token,
        page: nextPage,
        limit: _kPageLimit,
        filterMode: _currentFilter,
        typeFilter: _currentTypeFilter,
      );

      await _cache.upsertAll(_feed, result.alerts);

      emit(
        current.copyWith(
          alerts: [...current.alerts, ...result.alerts], // append
          currentPage: nextPage,
          hasReachedMax: result.hasReachedMax,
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

  /// Inserts a live-arriving alert at index 0 (top) without affecting
  /// pagination.
  ///
  /// Dual-axis filtering:
  ///   1. Worker anonymity: When "unknown workers" is active, skip alerts
  ///      where the worker IS known.
  ///   2. Alert type: When a specific type (PPE/FALL/ZONE) is active, skip
  ///      alerts that don't match the selected type.
  ///
  /// The in-app notification banner is ALWAYS shown (regardless of filter)
  /// so the officer is aware of all incoming alerts.
  void pushLiveAlert(AlertModel alert) {
    final current = state;
    if (current is! OfficerAlertsLoaded) return;

    // Always show in-app notification banner regardless of active filter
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

    // ── Axis 1: Worker anonymity filter ─────────────────────────────────
    if (_currentFilter == AlertFilterMode.unknown && alert.isWorkerKnown) {
      return;
    }

    // ── Axis 2: Alert type filter ───────────────────────────────────────
    if (_currentTypeFilter != AlertTypeFilter.all) {
      final expectedType = switch (_currentTypeFilter) {
        AlertTypeFilter.ppe => AlertType.ppe,
        AlertTypeFilter.fall => AlertType.fall,
        AlertTypeFilter.zone => AlertType.zone,
        AlertTypeFilter.all => null, // unreachable
      };
      if (expectedType != null && alert.type != expectedType) {
        return;
      }
    }

    final updatedAlerts = [alert, ...current.alerts];
    final updatedNewIds = {...current.newAlertIds, alert.alertId};

    // Write-through so this live alert survives a background/foreground toggle
    // or screen re-entry (it matched the active filter, so it belongs in this
    // feed). Fire-and-forget: the state is already updated. WI-4d.
    unawaited(_cache.upsertAll(_feed, [alert]));

    // Preserve all pagination fields — only prepend to the list
    emit(current.copyWith(alerts: updatedAlerts, newAlertIds: updatedNewIds));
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
  ///                                 → [OfficerAlertsError] (on failure,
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
      AlertModel? patched;
      final updatedAlerts = previous.alerts.map((a) {
        if (a.alertId == alertId) {
          patched = a.copyWithWorker(
            workerId: workerUserId,
            workerName: workerDisplayName,
          );
          return patched!;
        }
        return a;
      }).toList();

      // Write-through the patched alert so a re-entry reads the assigned worker
      // from cache rather than the stale "unknown" row. WI-4d.
      if (patched != null) {
        await _cache.upsertAll(_feed, [patched!]);
      }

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
      emit(const OfficerAlertsError('فشل تعيين العامل. حاول مجدداً.'));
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
