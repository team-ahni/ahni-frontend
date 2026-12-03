import 'package:ahni_mobile/features/graduation/presentation/graduation_page.dart';
import 'package:ahni_mobile/features/graduation/application/graduation_controller.dart';
import 'package:ahni_mobile/core/presentation/whitespace_wrapped_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/onboarding_fakes.dart';
import '../unit/graduation/multi_major_test.dart' show MultiApiFake;

void main() {
  testWidgets(
    'shows per-major partial progress and missing admission action at narrow width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = GraduationController(
        auth: FakeAuthGateway(currentSession: testSession),
        api: MultiApiFake(),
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
          (w) => w is WhitespaceWrappedText && w.data == '다중전공 이수·확인 항목',
        ),
        findsOneWidget,
      );
      final hint = find.byWidgetPredicate(
        (w) => w is WhitespaceWrappedText && w.data.contains('내 정보 → 전공 정보'),
      );
      await tester.scrollUntilVisible(hint.hitTestable(), 120);
      expect(hint, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
