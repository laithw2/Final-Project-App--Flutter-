import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:open_filex/open_filex.dart';

import '../data/report_model.dart';
import '../data/reports_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  States
// ─────────────────────────────────────────────────────────────────────────────

abstract class ReportsState {
  const ReportsState();
}

class ReportsInitial extends ReportsState {
  const ReportsInitial();
}

class ReportsLoading extends ReportsState {
  const ReportsLoading();
}

class ReportsLoaded extends ReportsState {
  final List<ReportModel> reports;

  /// IDs of reports that have been opened/downloaded in this session.
  final Set<String> openedIds;

  const ReportsLoaded({required this.reports, this.openedIds = const {}});

  ReportsLoaded copyWith({List<ReportModel>? reports, Set<String>? openedIds}) {
    return ReportsLoaded(
      reports: reports ?? this.reports,
      openedIds: openedIds ?? this.openedIds,
    );
  }
}

class DownloadingReport extends ReportsState {
  final List<ReportModel> reports;
  final String downloadingId;
  final Set<String> openedIds;

  const DownloadingReport({
    required this.reports,
    required this.downloadingId,
    this.openedIds = const {},
  });
}

class DownloadSuccess extends ReportsState {
  final List<ReportModel> reports;
  final String filePath;
  final Set<String> openedIds;

  const DownloadSuccess({
    required this.reports,
    required this.filePath,
    this.openedIds = const {},
  });
}

class ReportsError extends ReportsState {
  final String message;
  const ReportsError(this.message);
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

class ReportsCubit extends Cubit<ReportsState> {
  ReportsCubit() : super(const ReportsInitial());

  /// Fetches reports for a given date range.
  /// Defaults to the full current year if [from]/[to] are not provided.
  Future<void> loadReports({
    required String token,
    String? from,
    String? to,
  }) async {
    emit(const ReportsLoading());

    try {
      final now = DateTime.now();
      final effectiveFrom = from ?? '${now.year}-01-01';
      final effectiveTo   = to   ?? '${now.year}-12-31';

      final reports = await ReportsService.fetchReports(
        token: token,
        from: effectiveFrom,
        to: effectiveTo,
      );

      // Sort newest first
      reports.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      emit(ReportsLoaded(reports: reports));
    } catch (e) {
      debugPrint('ReportsCubit.loadReports error: $e');
      emit(const ReportsError(
        'خطأ في تحميل التقارير. تحقق من اتصالك بالإنترنت.',
      ));
    }
  }

  /// Downloads a report PDF, saves locally, then opens it.
  Future<void> downloadAndOpen({
    required String token,
    required String reportId,
  }) async {
    final current = state;
    List<ReportModel> reports = [];
    Set<String> openedIds = {};

    if (current is ReportsLoaded) {
      reports = current.reports;
      openedIds = current.openedIds;
    } else if (current is DownloadingReport) {
      reports = current.reports;
      openedIds = current.openedIds;
    } else if (current is DownloadSuccess) {
      reports = current.reports;
      openedIds = current.openedIds;
    }

    emit(DownloadingReport(
      reports: reports,
      downloadingId: reportId,
      openedIds: openedIds,
    ));

    try {
      final filePath = await ReportsService.downloadReport(
        token: token,
        reportId: reportId,
      );

      // Mark as opened
      final updatedOpened = {...openedIds, reportId};

      emit(DownloadSuccess(
        reports: reports,
        filePath: filePath,
        openedIds: updatedOpened,
      ));

      // Open the PDF file
      await OpenFilex.open(filePath);

      // Return to loaded state with updated opened set
      emit(ReportsLoaded(reports: reports, openedIds: updatedOpened));
    } catch (e) {
      debugPrint('ReportsCubit.downloadAndOpen error: $e');
      emit(ReportsLoaded(reports: reports, openedIds: openedIds));
    }
  }

  /// Returns true if a report should show the "new/flagged" indicator.
  bool isNew(ReportModel report, Set<String> openedIds) {
    return report.flagged && !openedIds.contains(report.reportId);
  }
}
