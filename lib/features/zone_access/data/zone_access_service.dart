import 'dart:async';

enum ZoneRequestStatus { pending, approved, denied }

class ZoneRequestModel {
  final String id;
  final String zoneName;
  final String duration;
  final String purpose;
  final DateTime timestamp;
  final ZoneRequestStatus status;

  ZoneRequestModel({
    required this.id,
    required this.zoneName,
    required this.duration,
    required this.purpose,
    required this.timestamp,
    required this.status,
  });

  ZoneRequestModel copyWith({ZoneRequestStatus? status}) {
    return ZoneRequestModel(
      id: id,
      zoneName: zoneName,
      duration: duration,
      purpose: purpose,
      timestamp: timestamp,
      status: status ?? this.status,
    );
  }
}

/// A mock service to simulate backend API calls for Zone Access requests.
class MockZoneAccessService {
  MockZoneAccessService._();

  static final List<ZoneRequestModel> _mockHistory = [
    ZoneRequestModel(
      id: 'z1',
      zoneName: 'المنطقة ج', // Zone C
      duration: '30 دقيقة',
      purpose: 'فحص الصيانة', // Maintenance Check
      timestamp: DateTime.now().subtract(const Duration(minutes: 12)),
      status: ZoneRequestStatus.pending,
    ),
    ZoneRequestModel(
      id: 'z2',
      zoneName: 'المنطقة أ', // Zone A
      duration: 'ساعتان',
      purpose: 'جرد المخزون', // Inventory Audit
      timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      status: ZoneRequestStatus.approved,
    ),
    ZoneRequestModel(
      id: 'z3',
      zoneName: 'المستودع ب', // Warehouse B
      duration: '4 ساعات',
      purpose: 'بروتوكولات السلامة', // Safety Protocols
      timestamp: DateTime.now().subtract(const Duration(days: 1)),
      status: ZoneRequestStatus.denied,
    ),
  ];

  static Future<List<ZoneRequestModel>> fetchHistory({required String token}) async {
    await Future.delayed(const Duration(milliseconds: 800)); // Simulate latency
    return List.from(_mockHistory); // Return a copy
  }

  static Future<ZoneRequestModel> submitRequest({
    required String token,
    required String zoneName,
    required String duration,
    required String purpose,
  }) async {
    await Future.delayed(const Duration(seconds: 1)); // Simulate processing

    // Create a new request assigned a mock ID
    final newRequest = ZoneRequestModel(
      id: 'z_${DateTime.now().microsecondsSinceEpoch}',
      zoneName: zoneName,
      duration: duration,
      purpose: purpose,
      timestamp: DateTime.now(),
      status: ZoneRequestStatus.pending, // New requests start as pending
    );

    // Mock backend behavior: add to in-memory store
    _mockHistory.insert(0, newRequest);

    return newRequest;
  }
}
