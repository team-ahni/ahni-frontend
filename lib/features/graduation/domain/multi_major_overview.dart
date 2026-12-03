import 'graduation_overview.dart';

class MultiMajorOverview {
  const MultiMajorOverview({
    required this.applicable,
    required this.total,
    required this.majors,
    required this.overlapCodes,
    required this.reviewReasons,
    required this.requirementsMet,
  });
  factory MultiMajorOverview.fromJson(Map<String, Object?> json) {
    final majors = (json['majors']! as List<Object?>)
        .map((v) => MultiMajorAssessment.fromJson(v! as Map<String, Object?>))
        .toList();
    final reasons = (json['reviewReasons']! as List<Object?>).cast<String>();
    final overlap = (json['overlapCourseCodes']! as List<Object?>)
        .cast<String>();
    final met = json['requirementsMet']! as bool;
    final total = CreditProgress.fromJson(
      json['total']! as Map<String, Object?>,
    );
    final applicable = json['applicable']! as bool;
    if (majors.map((m) => m.type).toSet().length != majors.length ||
        (applicable &&
            (majors.length < 2 ||
                majors.where((m) => m.type == 'PRIMARY').length != 1)) ||
        (!applicable && majors.isNotEmpty) ||
        (met &&
            (!applicable ||
                !total.met ||
                reasons.isNotEmpty ||
                overlap.isNotEmpty ||
                !majors.every((m) => m.met)))) {
      throw const FormatException('Invalid multi-major result');
    }
    return MultiMajorOverview(
      applicable: applicable,
      total: total,
      majors: List.unmodifiable(majors),
      overlapCodes: List.unmodifiable(overlap),
      reviewReasons: List.unmodifiable(reasons),
      requirementsMet: met,
    );
  }
  final bool applicable;
  final CreditProgress total;
  final List<MultiMajorAssessment> majors;
  final List<String> overlapCodes;
  final List<String> reviewReasons;
  final bool requirementsMet;
}

class MultiMajorAssessment {
  const MultiMajorAssessment({
    required this.type,
    required this.departmentName,
    required this.entryYear,
    required this.admissionYear,
    required this.admissionTerm,
    required this.status,
    required this.department,
    required this.general,
    required this.foundation,
    required this.prerequisites,
    required this.core,
    required this.reviewReasons,
    required this.met,
  });
  factory MultiMajorAssessment.fromJson(Map<String, Object?> json) {
    final type = json['majorType']! as String,
        status = json['status']! as String;
    final rows = (json['prerequisites']! as List<Object?>)
        .map(
          (v) => PolicyCourseRequirement.fromJson(v! as Map<String, Object?>),
        )
        .toList();
    final reasons = (json['reviewReasons']! as List<Object?>).cast<String>();
    final met = json['met']! as bool;
    final department = _credit(json['departmentCredits']);
    final general = _credit(json['generalCredits']);
    final foundation = _credit(json['foundationCredits']);
    final year = json['admissionYear'] as int?,
        term = json['admissionTerm'] as String?;
    if ((year == null) != (term == null) ||
        (term != null && !{'FIRST', 'SECOND'}.contains(term))) {
      throw const FormatException('Invalid multi-major admission');
    }
    if (!{'PRIMARY', 'DOUBLE_MAJOR', 'MINOR'}.contains(type) ||
        !{
          'APPLICABLE',
          'ADMISSION_REQUIRED',
          'POLICY_UNAVAILABLE',
          'REVIEW_REQUIRED',
        }.contains(status) ||
        (met &&
            (status != 'APPLICABLE' ||
                reasons.isNotEmpty ||
                rows.isEmpty ||
                department == null ||
                !department.met ||
                (general != null && !general.met) ||
                (foundation != null && !foundation.met) ||
                !rows.every((r) => r.completed)))) {
      throw const FormatException('Invalid major assessment');
    }
    return MultiMajorAssessment(
      type: type,
      departmentName:
          (json['department']! as Map<String, Object?>)['name']! as String,
      entryYear: json['entryYear']! as int,
      admissionYear: year,
      admissionTerm: term,
      status: status,
      department: department,
      general: general,
      foundation: foundation,
      prerequisites: List.unmodifiable(rows),
      core: json['coreGeneral'] == null
          ? null
          : CoreGeneralProgress.fromJson(
              json['coreGeneral']! as Map<String, Object?>,
            ),
      reviewReasons: List.unmodifiable(reasons),
      met: met,
    );
  }
  static CreditProgress? _credit(Object? value) => value == null
      ? null
      : CreditProgress.fromJson(value as Map<String, Object?>);
  final String type, departmentName, status;
  final int entryYear;
  final int? admissionYear;
  final String? admissionTerm;
  final CreditProgress? department, general, foundation;
  final List<PolicyCourseRequirement> prerequisites;
  final CoreGeneralProgress? core;
  final List<String> reviewReasons;
  final bool met;
  String get label => switch (type) {
    'PRIMARY' => '주전공',
    'DOUBLE_MAJOR' => '복수전공',
    _ => '부전공',
  };
}
