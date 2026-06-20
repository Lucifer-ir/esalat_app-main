class DamageReport {
  final int? id;
  final String caseNumber;
  final String date;
  final String attachment;
  final String reportText;
  final String opinion;
  final String vehicleType;
  final String system;
  final String tip;
  final String policeNumber;
  final String engineNo;
  final String chassisNo;
  final String color;
  final String axles;
  final String model;
  final String damageParts;
  final String priceDrop;
  final String expertSignature;
  final String pdfBytes; // base64
  final DateTime createdAt;

  DamageReport({
    this.id,
    required this.caseNumber,
    required this.date,
    required this.attachment,
    required this.reportText,
    required this.opinion,
    required this.vehicleType,
    required this.system,
    required this.tip,
    required this.policeNumber,
    required this.engineNo,
    required this.chassisNo,
    required this.color,
    required this.axles,
    required this.model,
    required this.damageParts,
    required this.priceDrop,
    required this.expertSignature,
    required this.pdfBytes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'caseNumber': caseNumber,
      'date': date,
      'attachment': attachment,
      'reportText': reportText,
      'opinion': opinion,
      'vehicleType': vehicleType,
      'system': system,
      'tip': tip,
      'policeNumber': policeNumber,
      'engineNo': engineNo,
      'chassisNo': chassisNo,
      'color': color,
      'axles': axles,
      'model': model,
      'damageParts': damageParts,
      'priceDrop': priceDrop,
      'expertSignature': expertSignature,
      'pdfBytes': pdfBytes,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory DamageReport.fromMap(Map<String, dynamic> map) {
    return DamageReport(
      id: map['id'],
      caseNumber: map['caseNumber'] ?? '',
      date: map['date'] ?? '',
      attachment: map['attachment'] ?? '',
      reportText: map['reportText'] ?? '',
      opinion: map['opinion'] ?? '',
      vehicleType: map['vehicleType'] ?? '',
      system: map['system'] ?? '',
      tip: map['tip'] ?? '',
      policeNumber: map['policeNumber'] ?? '',
      engineNo: map['engineNo'] ?? '',
      chassisNo: map['chassisNo'] ?? '',
      color: map['color'] ?? '',
      axles: map['axles'] ?? '',
      model: map['model'] ?? '',
      damageParts: map['damageParts'] ?? '',
      priceDrop: map['priceDrop'] ?? '',
      expertSignature: map['expertSignature'] ?? '',
      pdfBytes: map['pdfBytes'] ?? '',
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }
}