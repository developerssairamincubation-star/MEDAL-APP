// test/registration_role_back_button_test.dart
// The "Citizen or Authority?" page reached from "Create an account" must offer a way back.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medal/modules/authority/screens/auth/registration_role_selection_screen.dart';

void main() {
  testWidgets('role selection has a back button that returns to the previous page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegistrationRoleSelectionScreen()),
                ),
                child: const Text('Create an account'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Citizen Account'), findsOneWidget);

    final back = find.byKey(const Key('role_selection_back_button'));
    expect(back, findsOneWidget);

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('role_selection_back_button')), findsNothing);
    expect(find.text('Create an account'), findsOneWidget);
  });
}
