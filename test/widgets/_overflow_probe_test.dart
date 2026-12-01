import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_drive_animation/models/platillo.dart';
import 'package:login_drive_animation/services/product_service.dart';
import 'package:login_drive_animation/widgets/platillo_form.dart';

const String _url = '/images/default/tacos/tacos-pollo-salsa-verde.jpg';

http.Response _json(Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: const <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

Future<void> _probe(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() => tester.view.resetPhysicalSize());

  final errores = <String>[];
  final anterior = FlutterError.onError;
  FlutterError.onError = (details) {
    errores.add(details.toStringShort());
    anterior?.call(details);
  };
  addTearDown(() => FlutterError.onError = anterior);

  final client = MockClient((request) async {
    if (request.url.path == '/api/imagenes-predeterminadas') {
      return _json(<Object>[
        <String, Object?>{
          'id': 'tacos-pollo-salsa-verde',
          'nombre': 'Tacos de pollo con salsa verde y limon',
          'categoria': 'Tacos',
          'url': _url,
          'disponible': true,
        },
      ]);
    }
    return http.Response('', 404);
  });

  await tester.pumpWidget(MaterialApp(
    home: PlatilloForm(
      platillo: null,
      accion: 'crear',
      titulo: 'Nuevo platillo',
      token: 'token',
      onGuardar: (_) {},
      productService: ProductService(client: client),
    ),
  ));

  final chip = find.widgetWithText(ChoiceChip, 'Tacos de pollo con salsa verde y limon');
  await tester.ensureVisible(find.byIcon(Icons.camera_alt));
  await tester.tap(find.byIcon(Icons.camera_alt));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Imágenes predeterminadas'));
  await tester.tap(find.text('Imágenes predeterminadas'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pumpAndSettle();

  // ignore: avoid_print
  print('PROBE ${size.width}x${size.height} ERRORES=${errores.join(' | ')}');
  expect(errores, isEmpty);
}

void main() {
  for (final size in <Size>[
    const Size(320, 480),
    const Size(360, 640),
    const Size(375, 667),
    const Size(390, 844),
    const Size(411, 823),
    const Size(412, 915),
    const Size(480, 800),
    const Size(520, 900),
    const Size(600, 900),
    const Size(720, 900),
  ]) {
    testWidgets('probe ${size.width}x${size.height}', (tester) => _probe(tester, size));
  }
}
