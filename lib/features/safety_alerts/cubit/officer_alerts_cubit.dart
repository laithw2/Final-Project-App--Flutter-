import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../data/alert_model.dart';
import '../data/alerts_service.dart';
import '../../user_management/data/user_api_service.dart';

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

  const OfficerAlertsLoaded({
    required this.alerts,
    this.newAlertIds = const {},
  });

  OfficerAlertsLoaded copyWith({
    List<AlertModel>? alerts,
    Set<String>? newAlertIds,
  }) {
    return OfficerAlertsLoaded(
      alerts:      alerts      ?? this.alerts,
      newAlertIds: newAlertIds ?? this.newAlertIds,
    );
  }
}

class OfficerAlertsError extends OfficerAlertsState {
  final String message;
  const OfficerAlertsError(this.message);
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

/// Manages officer alert state: initial fetch, WebSocket real-time push,
/// and manual worker assignment.
class OfficerAlertsCubit extends Cubit<OfficerAlertsState> {
  OfficerAlertsCubit() : super(const OfficerAlertsInitial());

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSubscription;

  // ── Public actions ────────────────────────────────────────────────────────

  /// Fetches all alerts from the Officer endpoint.
  Future<void> loadAlerts({required String token}) async {
    emit(const OfficerAlertsLoading());
    try {
      final alerts = await AlertsService.fetchOfficerAlerts(token: token);
      // Sort newest-first
      alerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      emit(OfficerAlertsLoaded(alerts: alerts));
    } catch (e) {
      debugPrint('OfficerAlertsCubit.loadAlerts error: $e');
      emit(OfficerAlertsError('خطأ في تحميل التنبيهات. تحقق من اتصالك بالإنترنت.'));
    }
  }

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
  /// Call this when the app goes to background so no messages are received
  /// while the UI is not visible.
  void disconnectWebSocket() {
    _wsSubscription?.cancel();
    _wsSubscription = null;
    _channel?.sink.close();
    _channel = null;
    debugPrint('⚪ Officer WebSocket cleanly disconnected (app backgrounded)');
  }

  /// Inserts a live-arriving alert at the top of the list and marks it as new.
  void pushLiveAlert(AlertModel alert) {
    final current = state;
    if (current is! OfficerAlertsLoaded) {
      // Not yet loaded — queue for after load or just ignore
      return;
    }

    final updatedAlerts   = [alert, ...current.alerts];
    final updatedNewIds   = {...current.newAlertIds, alert.alertId};

    emit(current.copyWith(alerts: updatedAlerts, newAlertIds: updatedNewIds));
  }

  /// Clears the "new" badge after the officer has tapped on the card.
  void clearNewBadge(String alertId) {
    final current = state;
    if (current is! OfficerAlertsLoaded) return;

    final updatedNewIds = {...current.newAlertIds}..remove(alertId);
    emit(current.copyWith(newAlertIds: updatedNewIds));
  }

  /// Updates the in-state alert to reflect a newly assigned worker,
  /// then shows a success event via the updated state (UI shows SnackBar).
  void assignWorker({
    required String alertId,
    required ApiUser worker,
  }) {
    final current = state;
    if (current is! OfficerAlertsLoaded) return;

    final updatedAlerts = current.alerts.map((a) {
      if (a.alertId == alertId) {
        return a.copyWithWorker(
          workerId:   worker.txtId,
          workerName: worker.txtName,
        );
      }
      return a;
    }).toList();

    emit(current.copyWith(alerts: updatedAlerts));
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    _channel?.sink.close();
    return super.close();
  }
}
