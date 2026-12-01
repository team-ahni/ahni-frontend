class CreditProgress {
  const CreditProgress({
    required this.required,
    required this.completed,
    required this.remaining,
    required this.met,
  });
  factory CreditProgress.fromJson(Map<String, Object?> json) => CreditProgress(
    required: _number(json['required']),
    completed: _number(json['completed']),
    remaining: _number(json['remaining']),
    met: json['met']! as bool,
  );
  final double required;
  final double completed;
  final double remaining;
  final bool met;
  static double _number(Object? value) {
    if (value is! num || !value.isFinite || value < 0) {
      throw const FormatException('Invalid credit progress');
    }
    return value.toDouble();
  }
}

class GraduationOverview {
  const GraduationOverview({
    required this.entityId,
    required this.departmentName,
    required this.majorType,
    required this.admissionYear,
    required this.sourceTitle,
    required this.sourceUrl,
    required this.total,
    required this.department,
    required this.general,
    required this.requiredCourses,
    required this.requirementsMet,
    this.foundation = const CreditProgress(
      required: 0,
      completed: 0,
      remaining: 0,
      met: true,
    ),
    this.evaluationComplete = true,
    this.coreGeneral,
    this.policyEvaluation,
  });
  factory GraduationOverview.fromJson(
    Map<String, Object?> requirement,
    Map<String, Object?> progress,
  ) {
    final owner = requirement['department']! as Map<String, Object?>;
    final progressOwner = progress['department']! as Map<String, Object?>;
    if (requirement['entityId'] != progress['requirementEntityId'] ||
        owner['entityId'] != progressOwner['entityId'] ||
        requirement['admissionYear'] != progress['admissionYear'] ||
        requirement['majorType'] != progress['majorType']) {
      throw const FormatException('Mismatched graduation policy');
    }
    final type = requirement['majorType']! as String;
    if (!{'PRIMARY', 'DOUBLE_MAJOR', 'MINOR'}.contains(type)) {
      throw const FormatException('Unknown major type');
    }
    final credits = progress['credits']! as Map<String, Object?>;
    final assignments = requirement['requiredCourses']! as List<Object?>;
    final completions = progress['requiredCourses']! as List<Object?>;
    final byId = <String, Map<String, Object?>>{};
    for (final entry in completions) {
      final row = entry! as Map<String, Object?>;
      final id = row['entityId']! as String;
      if (byId.containsKey(id)) {
        throw const FormatException('Duplicate required course');
      }
      byId[id] = row;
    }
    if (assignments.length != completions.length) {
      throw const FormatException('Incomplete required courses');
    }
    final courses = assignments
        .map((entry) {
          final row = entry! as Map<String, Object?>;
          final matched = byId.remove(row['entityId']);
          if (matched == null || matched['category'] != row['category']) {
            throw const FormatException('Mismatched required course');
          }
          final course = row['course']! as Map<String, Object?>;
          final progressCourse = matched['course']! as Map<String, Object?>;
          if (course['entityId'] != progressCourse['entityId']) {
            throw const FormatException('Mismatched course identity');
          }
          return RequiredCourseCompletion.fromJson(matched);
        })
        .toList(growable: false);
    final coreGeneral = progress['coreGeneral'] == null
        ? null
        : CoreGeneralProgress.fromJson(
            progress['coreGeneral']! as Map<String, Object?>,
          );
    final evaluation = progress['policyEvaluation'] == null
        ? null
        : GraduationPolicyEvaluation.fromJson(
            progress['policyEvaluation']! as Map<String, Object?>,
          );
    final evaluationComplete = evaluation == null
        ? requirement['evaluationComplete'] != false &&
              progress['evaluationComplete'] != false
        : progress['evaluationComplete'] == true &&
              evaluation.met &&
              evaluation.reviewReasons.isEmpty;
    return GraduationOverview(
      policyEvaluation: evaluation,
      coreGeneral: coreGeneral,
      entityId: requirement['entityId']! as String,
      departmentName: owner['name']! as String,
      majorType: type,
      admissionYear: requirement['admissionYear']! as int,
      sourceTitle: requirement['sourceTitle']! as String,
      sourceUrl: requirement['sourceUrl'] as String?,
      requiredCourses: List.unmodifiable(courses),
      requirementsMet:
          (progress['requirementsMet']! as bool) &&
          (coreGeneral == null || coreGeneral.met) &&
          evaluationComplete &&
          (evaluation == null || evaluation.met),
      evaluationComplete: evaluationComplete,
      foundation: credits['foundation'] == null
          ? const CreditProgress(
              required: 0,
              completed: 0,
              remaining: 0,
              met: true,
            )
          : CreditProgress.fromJson(
              credits['foundation']! as Map<String, Object?>,
            ),
      total: CreditProgress.fromJson(credits['total']! as Map<String, Object?>),
      department: CreditProgress.fromJson(
        credits['department']! as Map<String, Object?>,
      ),
      general: CreditProgress.fromJson(
        credits['general']! as Map<String, Object?>,
      ),
    );
  }
  final String entityId;
  final String departmentName;
  final String majorType;
  final int admissionYear;
  final String sourceTitle;
  final String? sourceUrl;
  final CreditProgress total;
  final CreditProgress department;
  final CreditProgress general;
  final List<RequiredCourseCompletion> requiredCourses;
  final bool requirementsMet;
  final CreditProgress foundation;
  final bool evaluationComplete;
  final CoreGeneralProgress? coreGeneral;
  final GraduationPolicyEvaluation? policyEvaluation;
  bool get creditsMet =>
      total.met && department.met && foundation.met && general.met;
  String get majorLabel => switch (majorType) {
    'PRIMARY' => '주전공',
    'DOUBLE_MAJOR' => '복수전공',
    _ => '부전공',
  };
}

class RequiredCourseCompletion {
  const RequiredCourseCompletion({
    required this.entityId,
    required this.category,
    required this.courseName,
    required this.courseCode,
    required this.completed,
    this.waived = false,
    this.matchedCourseCode,
  });
  factory RequiredCourseCompletion.fromJson(Map<String, Object?> json) {
    final category = json['category']! as String;
    if (!{
      'MAJOR_FOUNDATION',
      'MAJOR_REQUIRED',
      'GENERAL_REQUIRED',
    }.contains(category)) {
      throw const FormatException('Unknown required course category');
    }
    final course = json['course']! as Map<String, Object?>;
    return RequiredCourseCompletion(
      entityId: json['entityId']! as String,
      category: category,
      courseName: course['name']! as String,
      courseCode: course['code']! as String,
      completed: json['completed']! as bool,
      waived: json['waived'] == true,
      matchedCourseCode: json['matchedCourseCode'] as String?,
    );
  }
  final String entityId;
  final String category;
  final String courseName;
  final String courseCode;
  final bool completed;
  final bool waived;
  final String? matchedCourseCode;
  String get categoryLabel => switch (category) {
    'MAJOR_FOUNDATION' => '전공 기초',
    'MAJOR_REQUIRED' => '전공 필수',
    _ => '교양 필수',
  };
}

class CoreGeneralProgress {
  const CoreGeneralProgress({
    required this.met,
    required this.designated,
    required this.areas,
  });
  factory CoreGeneralProgress.fromJson(Map<String, Object?> json) {
    final designated = CoreDesignatedProgress.fromJson(
      json['designated']! as Map<String, Object?>,
    );
    final areas = CoreAreaProgress.fromJson(
      json['areas']! as Map<String, Object?>,
    );
    final met = json['met']! as bool;
    if (met != (designated.met || areas.met)) {
      throw const FormatException('Inconsistent core completion');
    }
    return CoreGeneralProgress(met: met, designated: designated, areas: areas);
  }
  final bool met;
  final CoreDesignatedProgress designated;
  final CoreAreaProgress areas;
}

class CoreDesignatedProgress {
  const CoreDesignatedProgress({
    required this.completedCourseCount,
    required this.credits,
    required this.met,
  });
  factory CoreDesignatedProgress.fromJson(Map<String, Object?> json) {
    final count = json['completedCourseCount']! as int;
    final credit = CreditProgress.fromJson(
      json['credits']! as Map<String, Object?>,
    );
    final met = json['met']! as bool;
    if (json['requiredCourseCount'] != 4 ||
        count < 0 ||
        count > 6 ||
        met != (count >= 4 && credit.met)) {
      throw const FormatException('Invalid designated core progress');
    }
    return CoreDesignatedProgress(
      completedCourseCount: count,
      credits: credit,
      met: met,
    );
  }
  final int completedCourseCount;
  final CreditProgress credits;
  final bool met;
}

class CoreAreaProgress {
  const CoreAreaProgress({
    required this.allowedAreas,
    required this.completedAreas,
    required this.credits,
    required this.met,
  });
  factory CoreAreaProgress.fromJson(Map<String, Object?> json) {
    final allowed = (json['allowedAreas']! as List<Object?>).cast<int>();
    final completed = (json['completedAreas']! as List<Object?>).cast<int>();
    final credit = CreditProgress.fromJson(
      json['credits']! as Map<String, Object?>,
    );
    final met = json['met']! as bool;
    if (allowed.length < 4 ||
        allowed.any((area) => area < 1 || area > 6) ||
        allowed.toSet().length != allowed.length ||
        completed.toSet().length != completed.length ||
        completed.any((area) => !allowed.contains(area)) ||
        json['requiredAreaCount'] != 4 ||
        met != (completed.length >= 4 && credit.met)) {
      throw const FormatException('Invalid GED core progress');
    }
    return CoreAreaProgress(
      allowedAreas: List.unmodifiable(allowed),
      completedAreas: List.unmodifiable(completed),
      credits: credit,
      met: met,
    );
  }
  final List<int> allowedAreas;
  final List<int> completedAreas;
  final CreditProgress credits;
  final bool met;
}

class GraduationPolicyEvaluation {
  const GraduationPolicyEvaluation({
    required this.met,
    required this.generalCategories,
    required this.requirements,
    required this.reviewReasons,
  });
  factory GraduationPolicyEvaluation.fromJson(Map<String, Object?> json) {
    if (json['version'] != 'primary-2026-12-01') {
      throw const FormatException('Unsupported graduation rule version');
    }
    final categories = <String, CreditProgress>{};
    for (final value in json['generalCategories']! as List<Object?>) {
      final row = value! as Map<String, Object?>;
      final key = row['category']! as String;
      if (!{'FOCUS', 'BASIC', 'TRACK', 'CORE'}.contains(key) ||
          categories.containsKey(key)) {
        throw const FormatException('Invalid general category');
      }
      categories[key] = CreditProgress.fromJson(row);
    }
    final requirements = (json['requirements']! as List<Object?>)
        .map(
          (row) =>
              PolicyCourseRequirement.fromJson(row! as Map<String, Object?>),
        )
        .toList();
    final met = json['met']! as bool;
    final reasons = (json['reviewReasons']! as List<Object?>).cast<String>();
    if (categories.length != 4 ||
        requirements.isEmpty ||
        requirements.map((r) => r.code).toSet().length != requirements.length ||
        met !=
            (categories.values.every((c) => c.met) &&
                requirements.every((r) => r.completed)) ||
        (met && reasons.isNotEmpty)) {
      throw const FormatException('Inconsistent policy evaluation');
    }
    return GraduationPolicyEvaluation(
      met: met,
      generalCategories: Map.unmodifiable(categories),
      requirements: List.unmodifiable(requirements),
      reviewReasons: List.unmodifiable(reasons),
    );
  }
  final bool met;
  final Map<String, CreditProgress> generalCategories;
  final List<PolicyCourseRequirement> requirements;
  final List<String> reviewReasons;
}

class PolicyCourseRequirement {
  const PolicyCourseRequirement({
    required this.code,
    required this.name,
    required this.group,
    required this.acceptedCodes,
    required this.matchedCode,
    required this.completed,
    required this.waived,
  });
  factory PolicyCourseRequirement.fromJson(Map<String, Object?> json) {
    final codes = (json['acceptedCodes']! as List<Object?>).cast<String>();
    final matched = json['matchedCode'] as String?;
    final group = json['group']! as String;
    final waived = json['waived']! as bool;
    final completed = json['completed']! as bool;
    if (codes.isEmpty ||
        codes.toSet().length != codes.length ||
        (matched != null && !codes.contains(matched)) ||
        !{'MAJOR', 'FOUNDATION', 'FOCUS', 'BASIC', 'TRACK'}.contains(group) ||
        (waived && !completed)) {
      throw const FormatException('Invalid policy requirement');
    }
    return PolicyCourseRequirement(
      code: json['code']! as String,
      name: json['name']! as String,
      group: group,
      acceptedCodes: List.unmodifiable(codes),
      matchedCode: matched,
      completed: completed,
      waived: waived,
    );
  }
  final String code;
  final String name;
  final String group;
  final List<String> acceptedCodes;
  final String? matchedCode;
  final bool completed;
  final bool waived;
}
