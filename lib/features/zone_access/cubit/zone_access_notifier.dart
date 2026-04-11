import 'package:flutter/foundation.dart';
import '../data/zone_access_service.dart';

enum ZoneAccessStatus { initial, loading, loaded, error }

class ZoneAccessNotifier extends ChangeNotifier {
  ZoneAccessStatus _status = ZoneAccessStatus.initial;
  String? _errorMessage;
  bool _isSubmitting = false;

  final List<ZoneRequestModel> _history = [];

  ZoneAccessStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isSubmitting => _isSubmitting;
  List<ZoneRequestModel> get history => List.unmodifiable(_history);

  Future<void> loadHistory({required String token}) async {
    _status = ZoneAccessStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await MockZoneAccessService.fetchHistory(token: token);
      
      _history.clear();
      _history.addAll(data);
      
      // Sort newest first
      _history.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      
      _status = ZoneAccessStatus.loaded;
    } catch (e) {
      _status = ZoneAccessStatus.error;
      _errorMessage = 'تعذر تحميل سجل النشاطات. تأكد من اتصالك.';
      debugPrint('ZoneAccessNotifier.loadHistory error: $e');
    }

    notifyListeners();
  }

  Future<bool> submitRequest({
    required String token,
    required String zoneName,
    required String duration,
    required String purpose,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newRequest = await MockZoneAccessService.submitRequest(
        token: token,
        zoneName: zoneName,
        duration: duration,
        purpose: purpose,
      );

      // Append to the local history list newest first
      _history.insert(0, newRequest);

      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isSubmitting = false;
      _errorMessage = 'حدث خطأ أثناء إرسال الطلب. يرجى المحاولة مرة أخرى.';
      debugPrint('ZoneAccessNotifier.submitRequest error: $e');
      notifyListeners();
      return false;
    }
  }

  void reset() {
    _status = ZoneAccessStatus.initial;
    _errorMessage = null;
    _isSubmitting = false;
    _history.clear();
    notifyListeners();
  }
}
