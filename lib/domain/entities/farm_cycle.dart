/// A finished farm cycle, archived read-only.
class FarmCycle {
  final String id;
  final String farmId;
  final int cycleNo;
  final DateTime startedAt;
  final DateTime endedAt;
  final double totalSales;
  final double totalCollected;
  final double totalOutgoings;
  final Map<String, dynamic> data;
  final bool wasCurrent;

  const FarmCycle({
    required this.id,
    required this.farmId,
    required this.cycleNo,
    required this.startedAt,
    required this.endedAt,
    required this.totalSales,
    required this.totalCollected,
    required this.totalOutgoings,
    required this.data,
    this.wasCurrent = false,
  });

  List<Map<String, dynamic>> list(String key) {
    final v = data[key];
    if (v is! List) return const [];
    return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  factory FarmCycle.fromRow(Map<String, dynamic> r) {
    double d(dynamic v) => (v as num?)?.toDouble() ?? 0;
    return FarmCycle(
      id: r['id'] as String,
      farmId: r['farm_id'] as String,
      cycleNo: (r['cycle_no'] as num).toInt(),
      startedAt: DateTime.tryParse(r['started_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      endedAt: DateTime.tryParse(r['ended_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      totalSales: d(r['total_sales']),
      totalCollected: d(r['total_collected']),
      totalOutgoings: d(r['total_outgoings']),
      data: Map<String, dynamic>.from((r['data'] as Map?) ?? const {}),
      wasCurrent: (r['was_current'] as bool?) ?? false,
    );
  }
}
