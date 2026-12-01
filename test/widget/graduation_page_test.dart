import 'package:ahni_mobile/features/graduation/application/graduation_controller.dart';
import 'package:ahni_mobile/features/graduation/domain/graduation_overview.dart';
import 'package:ahni_mobile/features/graduation/presentation/graduation_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ahni_mobile/core/presentation/whitespace_wrapped_text.dart';

import '../support/graduation_fakes.dart';
import '../support/onboarding_fakes.dart';
import '../unit/graduation/graduation_test.dart'
    show policy, progress, coreProgress, policyEvaluation;

void main() {
  testWidgets(
    'shows English choices, category minima, substitutions and policy exclusions',
    (tester) async {
      final result = progress()
        ..['policyEvaluation'] = policyEvaluation(met: true);
      result['evaluationComplete'] = true;
      final controller = GraduationController(
        auth: FakeAuthGateway(currentSession: testSession),
        api: FakeGraduationApi()
          ..results = [GraduationOverview.fromJson(policy(), result)],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GraduationPage(
            controller: controller,
            onAuthenticationRequired: () {},
            bottomNavigationBar: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = find.byWidgetPredicate(
        (w) => w is WhitespaceWrappedText && w.data == '영어·교양·대체 이수',
      );
      await tester.scrollUntilVisible(header, 120);
      expect(header, findsOneWidget);
      final choices = find.byWidgetPredicate(
        (w) =>
            w is WhitespaceWrappedText &&
            w.data.contains('GEB1107 · GEB1108 · GEB1109'),
      );
      await tester.scrollUntilVisible(choices, 120);
      expect(choices, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('과목별 인정·필수 제외 내역').hitTestable(),
        120,
      );
      await tester.tap(find.text('과목별 인정·필수 제외 내역'));
      await tester.pumpAndSettle();
      final waived = find.byWidgetPredicate(
        (w) => w is WhitespaceWrappedText && w.data.contains('문서상 필수 제외'),
      );
      expect(waived, findsOneWidget);
      await tester.ensureVisible(waived);
      await tester.pumpAndSettle();
      expect(waived, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final met in [false, true]) {
    testWidgets('shows core route status $met with restricted GED areas', (
      tester,
    ) async {
      final result = progress()..['coreGeneral'] = coreProgress(met: met);
      result['evaluationComplete'] = false;
      final controller = GraduationController(
        auth: FakeAuthGateway(currentSession: testSession),
        api: FakeGraduationApi()
          ..results = [GraduationOverview.fromJson(policy(), result)],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GraduationPage(
            controller: controller,
            onAuthenticationRequired: () {},
            bottomNavigationBar: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final heading = find.byWidgetPredicate(
        (w) =>
            w is WhitespaceWrappedText &&
            w.data == '핵심교양 · ${met ? '충족' : '이수 필요'}',
      );
      await tester.scrollUntilVisible(heading, 120);
      expect(heading, findsOneWidget);
      final areas = find.byWidgetPredicate(
        (w) =>
            w is WhitespaceWrappedText &&
            w.data.contains('GED2·GED3·GED5·GED6'),
      );
      await tester.scrollUntilVisible(areas, 100);
      expect(areas, findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is WhitespaceWrappedText && w.data.contains('모두 충족했어요'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shows separate foundation and a pending evaluation notice', (
    tester,
  ) async {
    final p = policy()..['evaluationComplete'] = false;
    final result = progress();
    (result['credits']! as Map<String, Object?>)['foundation'] = {
      'required': 15,
      'completed': 0,
      'remaining': 15,
      'met': false,
    };
    final controller = GraduationController(
      auth: FakeAuthGateway(currentSession: testSession),
      api: FakeGraduationApi()
        ..results = [GraduationOverview.fromJson(p, result)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GraduationPage(
          controller: controller,
          onAuthenticationRequired: () {},
          bottomNavigationBar: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w is WhitespaceWrappedText && w.data.contains('일부 조건은 별도 확인'),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byWidgetPredicate(
        (w) => w is WhitespaceWrappedText && w.data == '전공기초 학점 (별도)',
      ),
      120,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is WhitespaceWrappedText && w.data == '전공기초 학점 (별도)',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'completion and category filters show only matching required courses',
    (tester) async {
      final controller = GraduationController(
        auth: FakeAuthGateway(currentSession: testSession),
        api: FakeGraduationApi()
          ..results = [GraduationOverview.fromJson(policy(), progress())],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GraduationPage(
            controller: controller,
            onAuthenticationRequired: () {},
            bottomNavigationBar: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('미이수').hitTestable(), 150);
      await tester.tap(find.text('미이수'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '미이수'))
            .selected,
        isTrue,
      );
      expect(
        find.byWidgetPredicate(
          (widget) => widget is WhitespaceWrappedText && widget.data == '프로그래밍',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('이수'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) => widget is WhitespaceWrappedText && widget.data == '프로그래밍',
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is WhitespaceWrappedText &&
              widget.data.startsWith('선택한 조건'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('전체'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('분류 전체'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('교양 필수').last);
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) => widget is WhitespaceWrappedText && widget.data == '프로그래밍',
        ),
        findsNothing,
      );
    },
  );
  testWidgets('shows progress and sources at narrow width with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = GraduationController(
      auth: FakeAuthGateway(currentSession: testSession),
      api: FakeGraduationApi()
        ..results = [
          GraduationOverview.fromJson(
            policy(),
            progress()..['coreGeneral'] = coreProgress(),
          ),
        ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: GraduationPage(
            controller: controller,
            onAuthenticationRequired: () {},
            bottomNavigationBar: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 / 30학점'), findsNWidgets(3));
    final source = find.byWidgetPredicate(
      (widget) =>
          widget is WhitespaceWrappedText && widget.data == '기준 출처: 학과 안내',
    );
    await tester.scrollUntilVisible(source, 150);
    expect(source, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('missing policies allow retry without hiding navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GraduationPage(
          controller: buildTestGraduationController(),
          onAuthenticationRequired: () {},
          bottomNavigationBar: const Text('탭 이동'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is WhitespaceWrappedText && widget.data.startsWith('아직 등록된'),
      ),
      findsOneWidget,
    );
    expect(find.text('탭 이동'), findsOneWidget);
    // 기준이 없는 건 실패가 아니라 빈 상태라 '다시 확인'으로 묻는다.
    await tester.tap(find.text('다시 확인'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
