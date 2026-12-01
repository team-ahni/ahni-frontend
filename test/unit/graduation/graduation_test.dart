import 'dart:async';
import 'dart:convert';

import 'package:ahni_mobile/features/graduation/application/graduation_controller.dart';
import 'package:ahni_mobile/features/graduation/data/graduation_api.dart';
import 'package:ahni_mobile/features/graduation/domain/graduation_overview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/graduation_fakes.dart';
import '../../support/onboarding_fakes.dart';

Map<String, Object?> policy() => {
  'entityId': 'policy',
  'admissionYear': 2024,
  'majorType': 'PRIMARY',
  'department': {'entityId': 'dept', 'name': '소프트웨어융합공학과'},
  'sourceTitle': '학과 안내',
  'sourceUrl': null,
  'requiredCourses': [
    {
      'entityId': 'assignment',
      'category': 'MAJOR_REQUIRED',
      'course': {'entityId': 'course', 'code': 'CSE101', 'name': '프로그래밍'},
    },
  ],
};
Map<String, Object?> progress() => {
  'requirementEntityId': 'policy',
  'admissionYear': 2024,
  'majorType': 'PRIMARY',
  'department': {'entityId': 'dept', 'name': '소프트웨어융합공학과'},
  'requirementsMet': false,
  'requiredCourses': [
    {
      'entityId': 'assignment',
      'category': 'MAJOR_REQUIRED',
      'course': {'entityId': 'course', 'code': 'CSE101', 'name': '프로그래밍'},
      'completed': false,
    },
  ],
  'credits': {
    for (final key in ['total', 'department', 'general'])
      key: {'required': 30, 'completed': 3, 'remaining': 27, 'met': false},
  },
};

Map<String, Object?> coreProgress({
  bool met = false,
  bool restricted = true,
}) => {
  'met': met,
  'designated': {
    'requiredCourseCount': 4,
    'completedCourseCount': met ? 4 : 2,
    'credits': {
      'required': 12,
      'completed': met ? 12 : 6,
      'remaining': met ? 0 : 6,
      'met': met,
    },
    'met': met,
  },
  'areas': {
    'allowedAreas': restricted ? [2, 3, 5, 6] : [1, 2, 3, 4, 5, 6],
    'completedAreas': [3, 5],
    'requiredAreaCount': 4,
    'credits': {'required': 12, 'completed': 6, 'remaining': 6, 'met': false},
    'met': false,
  },
};

Map<String, Object?> policyEvaluation({bool met = false}) => {
  'version': 'primary-2026-12-01',
  'met': met,
  'generalCategories': [
    for (final entry in {
      'FOCUS': 2,
      'BASIC': 11,
      'TRACK': 15,
      'CORE': 12,
    }.entries)
      {
        'category': entry.key,
        'required': entry.value,
        'completed': met ? entry.value : 0,
        'remaining': met ? 0 : entry.value,
        'met': met,
      },
  ],
  'requirements': [
    {
      'code': 'ENGLISH',
      'name': '의사소통 영어',
      'group': 'BASIC',
      'acceptedCodes': ['GEB1107', 'GEB1108', 'GEB1109'],
      'matchedCode': met ? 'GEB1108' : null,
      'completedCredit': met ? 3 : 0,
      'completed': met,
      'waived': false,
    },
    {
      'code': 'ITC1201',
      'name': '컴퓨터공학기초',
      'group': 'MAJOR',
      'acceptedCodes': ['ITC1201'],
      'matchedCode': null,
      'completedCredit': 0,
      'completed': true,
      'waived': true,
    },
  ],
  'reviewReasons': met ? <String>[] : ['휴학·복학·재입학 면제는 학적 이력 확인이 필요합니다.'],
};

void main() {
  test('reviewed progress overrides the historical incomplete flag only for complete supported evaluation', () {
    final p = policy()..['evaluationComplete'] = false;
    final result = progress()
      ..['policyEvaluation'] = policyEvaluation(met: true);
    result['evaluationComplete'] = true;
    result['requirementsMet'] = true;
    final model = GraduationOverview.fromJson(p, result);
    expect(model.evaluationComplete, isTrue);
    expect(model.requirementsMet, isTrue);
    expect(model.policyEvaluation!.requirements.first.matchedCode, 'GEB1108');
    result['policyEvaluation'] = policyEvaluation();
    expect(GraduationOverview.fromJson(p, result).requirementsMet, isFalse);
  });
  test('unsupported or inconsistent policy evaluation is rejected', () {
    for (final change in <void Function(Map<String, Object?>)>[
      (p) => p['version'] = 'unknown',
      (p) => p['met'] = true,
      (p) =>
          ((p['requirements']! as List<Object?>).first!
                  as Map<String, Object?>)['matchedCode'] =
              'GEB9999',
    ]) {
      final payload = policyEvaluation();
      change(payload);
      expect(
        () => GraduationOverview.fromJson(
          policy(),
          progress()..['policyEvaluation'] = payload,
        ),
        throwsFormatException,
      );
    }
  });

  test('parses core routes and preserves overall incomplete status', () {
    final result = progress()..['coreGeneral'] = coreProgress(met: true);
    result['evaluationComplete'] = false;
    final overview = GraduationOverview.fromJson(policy(), result);
    expect(overview.coreGeneral!.met, isTrue);
    expect(overview.coreGeneral!.areas.allowedAreas, [2, 3, 5, 6]);
    expect(overview.coreGeneral!.designated.completedCourseCount, 4);
    expect(overview.requirementsMet, isFalse);
    expect(
      GraduationOverview.fromJson(policy(), progress()).coreGeneral,
      isNull,
    );
  });
  test('invalid core responses are rejected at the boundary', () {
    for (final mutation in <void Function(Map<String, Object?>)>[
      (core) => core['met'] = true,
      (core) =>
          (core['areas']! as Map<String, Object?>)['completedAreas'] = [1, 2],
      (core) => (core['areas']! as Map<String, Object?>)['allowedAreas'] = [
        2,
        2,
        3,
        5,
      ],
    ]) {
      final core = coreProgress();
      mutation(core);
      expect(
        () => GraduationOverview.fromJson(
          policy(),
          progress()..['coreGeneral'] = core,
        ),
        throwsFormatException,
      );
    }
  });

  test(
    'foundation is separate and incomplete rules cannot report completion',
    () {
      final p = policy()..['evaluationComplete'] = false;
      final result = progress()..['requirementsMet'] = true;
      final credits = result['credits']! as Map<String, Object?>;
      credits['foundation'] = {
        'required': 15,
        'completed': 3,
        'remaining': 12,
        'met': false,
      };
      final overview = GraduationOverview.fromJson(p, result);
      expect(overview.foundation.required, 15);
      expect(overview.foundation.remaining, 12);
      expect(overview.evaluationComplete, isFalse);
      expect(overview.requirementsMet, isFalse);
      expect(overview.creditsMet, isFalse);
    },
  );

  test(
    'joins policies by identity and sends bearer to both endpoints',
    () async {
      final paths = <String>[];
      final api = HttpGraduationApi(
        baseUri: Uri.parse('http://localhost:8080'),
        client: MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer token');
          paths.add(request.url.path);
          return http.Response(
            jsonEncode([
              request.url.path.endsWith('progress') ? progress() : policy(),
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final result = await api.getOverview('token');
      expect(paths.toSet(), {
        '/api/v1/graduation-progress',
        '/api/v1/graduation-requirements',
      });
      expect(result.single.total.remaining, 27);
      expect(result.single.creditsMet, isFalse);
      expect(result.single.sourceTitle, '학과 안내');
      expect(result.single.requiredCourses.single.completed, isFalse);
      expect(result.single.requirementsMet, isFalse);
    },
  );
  test('mismatched major and invalid credits are rejected', () {
    expect(
      () => GraduationOverview.fromJson(
        policy(),
        progress()..['majorType'] = 'MINOR',
      ),
      throwsFormatException,
    );
    expect(
      () => CreditProgress.fromJson({
        'required': -1,
        'completed': 0,
        'remaining': 0,
        'met': false,
      }),
      throwsFormatException,
    );
  });
  test('missing policy is not reported as network failure', () async {
    final api = HttpGraduationApi(
      baseUri: Uri.parse('http://localhost'),
      client: MockClient(
        (_) async =>
            http.Response('{"code":"GRADUATION_REQUIREMENT_NOT_FOUND"}', 404),
      ),
    );
    await expectLater(
      api.getOverview('token'),
      throwsA(
        isA<GraduationApiFailure>().having(
          (e) => e.kind,
          'kind',
          GraduationFailureKind.policyMissing,
        ),
      ),
    );
  });
  test('malformed and unauthorized responses are typed failures', () async {
    for (final status in [200, 401]) {
      final api = HttpGraduationApi(
        baseUri: Uri.parse('http://localhost'),
        client: MockClient((_) async => http.Response('invalid', status)),
      );
      await expectLater(
        api.getOverview('token'),
        throwsA(
          isA<GraduationApiFailure>().having(
            (e) => e.kind,
            'kind',
            status == 401
                ? GraduationFailureKind.unauthorized
                : GraduationFailureKind.recoverable,
          ),
        ),
      );
    }
  });
  test(
    'reset discards an in-flight response from a previous student',
    () async {
      final pending = Completer<List<GraduationOverview>>();
      final controller = GraduationController(
        auth: FakeAuthGateway(currentSession: testSession),
        api: FakeGraduationApi()..handler = (_) => pending.future,
      );
      final load = controller.load();
      expect(controller.status, GraduationStatus.loading);
      controller.reset();
      pending.complete([GraduationOverview.fromJson(policy(), progress())]);
      await load;
      expect(controller.status, GraduationStatus.initial);
      expect(controller.overview, isEmpty);
      controller.dispose();
    },
  );
  test('retry reloads after a recoverable failure', () async {
    final api = FakeGraduationApi()
      ..handler = (_) async => throw const GraduationApiFailure(
        GraduationFailureKind.recoverable,
        '연결 오류',
      );
    final controller = GraduationController(
      auth: FakeAuthGateway(currentSession: testSession),
      api: api,
    );
    await controller.load();
    expect(controller.message, '연결 오류');
    api.handler = (_) async => [
      GraduationOverview.fromJson(policy(), progress()),
    ];
    await controller.load();
    expect(controller.status, GraduationStatus.ready);
    expect(controller.message, isNull);
    controller.dispose();
  });
}
