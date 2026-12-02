import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_drive_animation/screens/login_screen.dart';
import 'package:login_drive_animation/services/auth_service.dart';
import 'package:login_drive_animation/services/google_sign_in_service.dart';
import 'package:login_drive_animation/services/session_controller.dart';
import 'package:login_drive_animation/config/app_strings.dart';

import '../helpers/test_doubles.dart';

SessionController _session() => SessionController(FakeTokenStorage());

AuthService _authService(MockClient client) => AuthService(client: client);

Future<void> _pumpLogin(
  WidgetTester tester, {
  required SessionController session,
  required AuthService authService,
  Future<GoogleSignInResult> Function()? googleSignIn,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: LoginScreen(
        session: session,
        authService: authService,
        animation: const SizedBox.shrink(),
        googleSignIn: googleSignIn,
      ),
    ),
  );
  await tester.pump();
}

GoogleSignInResult _googleSuccess() => GoogleSignInResult(
  state: GoogleSignInState.success,
  idToken: 'id-token-de-prueba',
);

/// Avanza el reloj lo suficiente para drenar `_settleAnimation` (700 ms) y
/// el debounce de escritura del usuario (3 s).
Future<void> _drainLoginTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  testWidgets('muestra campos, botón y traducciones locales', (tester) async {
    final client = MockClient(
      (_) async => jsonResponse(<String, String>{'token': 'jwt'}),
    );

    await _pumpLogin(
      tester,
      session: _session(),
      authService: _authService(client),
    );

    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text(AppStrings.emailHint), findsOneWidget);
    expect(find.text(AppStrings.passwordFieldLabel), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, AppStrings.loginScreenTitle), findsOneWidget);
    expect(find.text(AppStrings.noAccountLabel), findsOneWidget);
    expect(find.text(AppStrings.registerButton), findsOneWidget);
  });

  testWidgets('muestra el aviso de sesión pendiente', (tester) async {
    final session = _session();

    await session.startSession(
      jwtExpiringAt(DateTime.now().add(const Duration(hours: 1))),
    );
    await session.expireSession(
      message: 'Sesión rechazada por el servidor.',
    );

    await _pumpLogin(
      tester,
      session: session,
      authService: _authService(
        MockClient((_) async => jsonResponse(<String, String>{'token': 'x'})),
      ),
    );

    expect(find.text('Sesión rechazada por el servidor.'), findsOneWidget);
    expect(session.consumeMessage(), isNull);
  });

  testWidgets('muestra el indicador de carga y deshabilita el botón', (
    tester,
  ) async {
    final pending = Completer<http.Response>();

    await _pumpLogin(
      tester,
      session: _session(),
      authService: _authService(MockClient((_) => pending.future)),
    );

    await tester.enterText(find.byType(TextField).at(0), 'admin');
    await tester.enterText(find.byType(TextField).at(1), '1234');
    await tester.tap(find.widgetWithText(ElevatedButton, AppStrings.loginScreenTitle));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    
    expect(
      find.descendant(
        of: find.byType(ElevatedButton),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );

    pending.complete(jsonResponse(<String, String>{'error': 'no'}, status: 401));
    await tester.pump();
    await tester.pump();
    await _drainLoginTimers(tester);
  });

  testWidgets('muestra credenciales inválidas con 401', (tester) async {
    final client = MockClient(
      (_) async => jsonResponse(<String, String>{'error': 'no'}, status: 401),
    );

    await _pumpLogin(
      tester,
      session: _session(),
      authService: _authService(client),
    );

    await tester.enterText(find.byType(TextField).at(0), 'admin');
    await tester.enterText(find.byType(TextField).at(1), '1234');
    await tester.tap(find.widgetWithText(ElevatedButton, AppStrings.loginScreenTitle));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text(AppStrings.loginErrorInvalid), findsOneWidget);

    await _drainLoginTimers(tester);
  });

  testWidgets('Google: muestra el 403 del backend, no el error de conexión', (
    tester,
  ) async {
    const serverMessage =
        'El correo no pertenece a un dominio permitido '
        '(@tecdesoftware.edu.mx, @gmail.com)';

    final client = MockClient(
      (_) async => jsonResponse(
        <String, String>{'message': serverMessage},
        status: 403,
      ),
    );

    await _pumpLogin(
      tester,
      session: _session(),
      authService: _authService(client),
      googleSignIn: () async => _googleSuccess(),
    );

    await tester.tap(find.text('Continuar con Google'));
    await tester.pump();
    await tester.pump();

    expect(find.text(serverMessage), findsOneWidget);
    expect(
      find.text(
        'No se pudo iniciar sesión en este momento. '
        'Verifica tu conexión e inténtalo de nuevo.',
      ),
      findsNothing,
    );

    await _drainLoginTimers(tester);
  });

  testWidgets('Google: muestra el 503 del backend, no el error de conexión', (
    tester,
  ) async {
    const serverMessage =
        'La autenticación con Firebase no está disponible en este momento.';

    final client = MockClient(
      (_) async => jsonResponse(
        <String, String>{'message': serverMessage},
        status: 503,
      ),
    );

    await _pumpLogin(
      tester,
      session: _session(),
      authService: _authService(client),
      googleSignIn: () async => _googleSuccess(),
    );

    await tester.tap(find.text('Continuar con Google'));
    await tester.pump();
    await tester.pump();

    expect(find.text(serverMessage), findsOneWidget);

    await _drainLoginTimers(tester);
  });

  testWidgets('Google: guarda el JWT y deja la sesión autenticada', (
    tester,
  ) async {
    const jwt = 'jwt-ada';
    final session = _session();
    final client = MockClient(
      (_) async => jsonResponse(<String, String>{'token': jwt}),
    );

    await _pumpLogin(
      tester,
      session: session,
      authService: _authService(client),
      googleSignIn: () async => _googleSuccess(),
    );

    await tester.tap(find.text('Continuar con Google'));
    await tester.pump();
    await tester.pump();

    expect(session.status, SessionStatus.authenticated);
    expect(session.token, jwt);

    await _drainLoginTimers(tester);
  });
}
