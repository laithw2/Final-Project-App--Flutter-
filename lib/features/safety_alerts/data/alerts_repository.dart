import 'package:flutter/foundation.dart';
import '../../../core/network/api_constants.dart';
import 'alert_model.dart';
import 'alerts_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Alert type filter — which alert types to include
// ─────────────────────────────────────────────────────────────────────────────

/// UI-level filter for alert type chips.
enum AlertTypeFilter { all, ppe, fall, zone }

// ─────────────────────────────────────────────────────────────────────────────
//  Alert filter mode — known vs unknown worker endpoints
// ─────────────────────────────────────────────────────────────────────────────

/// UI-level toggle: all workers vs unknown workers only.
enum AlertFilterMode { all, unknown }

// ─────────────────────────────────────────────────────────────────────────────
//  AggregatedResult
// ─────────────────────────────────────────────────────────────────────────────

/// Return type for the aggregator, carrying the merged list and a flag
/// indicating whether ALL dispatched endpoints have been exhausted.
class AggregatedResult {
  /// Chronologically sorted (newest-first), flattened alerts from all
  /// concurrently dispatched endpoints.
  final List<AlertModel> alerts;

  /// `true` only when **every** dispatched endpoint returned fewer items
  /// than [limit] — i.e., there is no more data on any table.
  final bool hasReachedMax;

  const AggregatedResult({
    required this.alerts,
    required this.hasReachedMax,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
//  AlertsRepository — Aggregator Layer
//
//  Orchestrates concurrent API dispatches across the 6 type-specific
//  endpoints, resolving which paths to call based on the active UI filters
//  (AlertFilterMode × AlertTypeFilter), then flattens, deduplicates, and
//  chronologically sorts the results.
// ─────────────────────────────────────────────────────────────────────────────

class AlertsRepository {
  const AlertsRepository();

  /// Resolves the correct endpoint path(s) based on [filterMode] and
  /// [typeFilter], dispatches concurrent fetches via [Future.wait], and
  /// returns a chronologically sorted, flattened result.
  ///
  /// [hasReachedMax] in the result is `true` only when ALL dispatched
  /// endpoints returned fewer than [limit] results.
  Future<AggregatedResult> getUnifiedAlerts({
    required String token,
    required int page,
    required int limit,
    required AlertFilterMode filterMode,
    required AlertTypeFilter typeFilter,
  }) async {
    // 1. Resolve which endpoint paths to dispatch
    final paths = _resolvePaths(
      filterMode: filterMode,
      typeFilter: typeFilter,
    );

    debugPrint('── AlertsRepository.getUnifiedAlerts ───────────────────────');
    debugPrint('  filterMode : $filterMode');
    debugPrint('  typeFilter : $typeFilter');
    debugPrint('  page       : $page');
    debugPrint('  paths      : $paths');
    debugPrint('────────────────────────────────────────────────────────────');

    // 2. Dispatch all endpoint calls concurrently
    final futures = paths.map(
      (path) => AlertsService.fetchAlertsFromEndpoint(
        token: token,
        path: path,
        page: page,
        limit: limit,
      ),
    );

    final results = await Future.wait(futures);

    // 3. Flatten all results into a single list
    final allAlerts = results.expand((list) => list).toList();

    // 4. Sort newest-first (chronological, descending)
    allAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // 5. Determine hasReachedMax:
    //    Only true when EVERY dispatched endpoint returned < limit results.
    //    This means there is no more data left on any of the tables.
    final hasReachedMax = results.every((list) => list.length < limit);

    return AggregatedResult(
      alerts: allAlerts,
      hasReachedMax: hasReachedMax,
    );
  }

  // ── Path resolution ───────────────────────────────────────────────────────

  /// Returns the list of API paths to dispatch based on filter combination.
  ///
  /// | filterMode | typeFilter | Endpoints dispatched              |
  /// |------------|------------|-----------------------------------|
  /// | all        | all        | ppeKnown + fallKnown + zoneKnown  |
  /// | all        | ppe        | ppeKnown only                     |
  /// | all        | fall       | fallKnown only                    |
  /// | all        | zone       | zoneKnown only                    |
  /// | unknown    | all        | ppeUnknown + fallUnknown + zoneUnknown |
  /// | unknown    | ppe        | ppeUnknown only                   |
  /// | unknown    | fall       | fallUnknown only                  |
  /// | unknown    | zone       | zoneUnknown only                  |
  List<String> _resolvePaths({
    required AlertFilterMode filterMode,
    required AlertTypeFilter typeFilter,
  }) {
    final isKnown = filterMode == AlertFilterMode.all;

    return switch (typeFilter) {
      AlertTypeFilter.all => isKnown
          ? [
              ApiConstants.ppeKnownAlertsPath,
              ApiConstants.fallKnownAlertsPath,
              ApiConstants.zoneKnownAlertsPath,
            ]
          : [
              ApiConstants.ppeUnknownAlertsPath,
              ApiConstants.fallUnknownAlertsPath,
              ApiConstants.zoneUnknownAlertsPath,
            ],
      AlertTypeFilter.ppe => [
          isKnown
              ? ApiConstants.ppeKnownAlertsPath
              : ApiConstants.ppeUnknownAlertsPath,
        ],
      AlertTypeFilter.fall => [
          isKnown
              ? ApiConstants.fallKnownAlertsPath
              : ApiConstants.fallUnknownAlertsPath,
        ],
      AlertTypeFilter.zone => [
          isKnown
              ? ApiConstants.zoneKnownAlertsPath
              : ApiConstants.zoneUnknownAlertsPath,
        ],
    };
  }

  // ── Worker aggregator ─────────────────────────────────────────────────────

  /// Concurrently fetches PPE and Fall alerts for a specific worker,
  /// merges them into a single list, and sorts newest-first.
  ///
  /// Zone alerts are **not included yet** — the backend endpoint is not ready.
  /// When it becomes available, add `ApiConstants.workerZoneAlertsPath` to
  /// the `basePaths` list below.
  Future<List<AlertModel>> getUnifiedWorkerAlerts({
    required String userId,
    required String token,
  }) async {
    const basePaths = [
      ApiConstants.workerPpeAlertsPath,
      ApiConstants.workerFallAlertsPath,
      // TODO: Add ApiConstants.workerZoneAlertsPath when backend is ready
    ];

    debugPrint('── AlertsRepository.getUnifiedWorkerAlerts ─────────────────');
    debugPrint('  userId    : $userId');
    debugPrint('  endpoints : ${basePaths.length} (PPE + Fall)');
    debugPrint('────────────────────────────────────────────────────────────');

    // Dispatch all endpoint calls concurrently
    final futures = basePaths.map(
      (basePath) => AlertsService.fetchWorkerAlertsByType(
        token: token,
        basePath: basePath,
        userId: userId,
      ),
    );

    final results = await Future.wait(futures);

    // Flatten all results into a single list
    final allAlerts = results.expand((list) => list).toList();

    // Sort newest-first (chronological, descending)
    allAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return allAlerts;
  }
}
