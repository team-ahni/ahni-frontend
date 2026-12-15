import 'dart:convert';

import 'package:ahni_mobile/features/graduation/domain/multi_major_overview.dart';
import 'package:ahni_mobile/features/graduation/data/graduation_api.dart';
import 'package:ahni_mobile/features/graduation/application/graduation_controller.dart';
import 'package:ahni_mobile/features/graduation/domain/graduation_overview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/onboarding_fakes.dart';

Map<String, Object?> multiPayload({String status = 'ADMISSION_REQUIRED'}) => {
  'applicable': true,
  'total': {'required': 126, 'completed': 30, 'remaining': 96, 'met': false},
  'overlapCourseCodes': <String>[],
  'reviewReasons': ['확인 필요'],
  'requirementsMet': false,
  'majors': [
    for (final type in ['PRIMARY', 'DOUBLE_MAJOR'])
      {
        'majorType': type,
        'department': {
          'entityId': type,
          'name': type == 'PRIMARY' ? '금융투자학과' : '소프트웨어융합공학과',
        },
        'entryYear': 2023,
        'admissionYear': null,
        'admissionTerm': null,
        'status': type == 'PRIMARY' ? 'APPLICABLE' : status,
        'departmentCredits': {
          'required': 39,
          'completed': 15,
          'remaining': 24,
          'met': false,
        },
        'generalCredits': null,
        'foundationCredits': null,
        'prerequisites': <Object?>[],
        'policyEvaluation': null,
        'coreGeneral': null,
        'reviewReasons': type == 'PRIMARY'
            ? <String>[]
            : ['합격 연도와 학기를 전공 정보에서 입력해 주세요.'],
        'met': false,
      },
  ],
};

class MultiApiFake implements GraduationApi, MultiMajorGraduationApi {
  @override
  Future<MultiMajorOverview?> getMultiMajorOverview(String token) async =>
      MultiMajorOverview.fromJson(multiPayload());
  @override
  Future<List<GraduationOverview>> getOverview(String token) async =>
      throw StateError(
        'Legacy missing-policy API must not hide multi-major results',
      );
}

void main() {
  test(
    'missing admission remains visible instead of a whole page 404',
    () async {
      final controller = GraduationController(
        auth: FakeAuthGateway(currentSession: testSession),
        api: MultiApiFake(),
      );
      await controller.load();
      expect(controller.status, GraduationStatus.ready);
      expect(controller.multiMajor!.majors.last.status, 'ADMISSION_REQUIRED');
      expect(controller.overview, isEmpty);
    },
  );
  test('unverified global completion is rejected', () {
    final payload = multiPayload()..['requirementsMet'] = true;
    expect(() => MultiMajorOverview.fromJson(payload), throwsFormatException);
  });
  test('new endpoint returns scoped typed result and old server missing endpoint is supported', () async {
    final api = HttpGraduationApi(
      baseUri: Uri.parse('https://example.test'),
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/graduation-multi-progress');
        expect(request.headers['authorization'], 'Bearer token');
        return http.Response(
          jsonEncode(multiPayload()),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    expect((await api.getMultiMajorOverview('token'))!.majors.length, 2);
    final old = HttpGraduationApi(
      baseUri: Uri.parse('https://example.test'),
      client: MockClient((_) async => http.Response('{}', 404)),
    );
    expect(await old.getMultiMajorOverview('token'), isNull);
  });
}
