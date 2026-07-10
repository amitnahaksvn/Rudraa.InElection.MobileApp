/// A compact donor row for the donor browse/search list, drilling into the full
/// [DonorDetail]. Mirrors the API `DonorSummaryDto`.
class DonorSummary {
  final int id;
  final String name;
  final String kind;
  final String? industrySector;
  final String? city;
  final String? stateName;
  final double totalDonationsInr;
  final int partiesFundedCount;

  const DonorSummary({
    required this.id,
    required this.name,
    required this.kind,
    this.industrySector,
    this.city,
    this.stateName,
    this.totalDonationsInr = 0,
    this.partiesFundedCount = 0,
  });

  /// A human-readable one-line subtitle (industry / location), or null.
  String? get subtitle {
    final parts = <String>[
      if (industrySector != null && industrySector!.trim().isNotEmpty) industrySector!,
      if (city != null && city!.trim().isNotEmpty) city!,
      if (stateName != null && stateName!.trim().isNotEmpty) stateName!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  factory DonorSummary.fromJson(Map<String, dynamic> json) => DonorSummary(
        id: json['id'] as int,
        name: json['name'] as String? ?? '',
        kind: json['kind'] as String? ?? '',
        industrySector: json['industrySector'] as String?,
        city: json['city'] as String?,
        stateName: json['stateName'] as String?,
        totalDonationsInr: (json['totalDonationsInr'] as num?)?.toDouble() ?? 0,
        partiesFundedCount: json['partiesFundedCount'] as int? ?? 0,
      );
}
