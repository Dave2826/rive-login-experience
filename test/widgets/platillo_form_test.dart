import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_drive_animation/models/platillo.dart';
import 'package:login_drive_animation/services/product_service.dart';
import 'package:login_drive_animation/widgets/platillo_form.dart';

const String _token = 'jwt-de-prueba';
const String _urlHamburguesa =
    '/images/default/hamburguesas/hamburguesa-clasica.jpg';
const String _urlPizza = '/images/default/pizzas/pizza-margarita.jpg';
const String _urlTacosAsada = '/images/default/tacos/tacos-asada.jpg';
const String _urlTacosPastor = '/images/default/tacos/tacos-al-pastor.jpg';

const List<Map<String, Object?>> _catalogo = <Map<String, Object?>>[
  <String, Object?>{
    'id': 'hamburguesa-clasica',
    'nombre': 'Hamburguesa clasica',
    'categoria': 'Hamburguesas',
    'url': _urlHamburguesa,
    'disponible': true,
  },
  <String, Object?>{
    'id': 'pizza-margarita',
    'nombre': 'Pizza margarita',
    'categoria': 'Pizzas',
    'url': _urlPizza,
    'disponible': true,
  },
  <String, Object?>{
    'id': 'tacos-asada',
    'nombre': 'Tacos asada',
    'categoria': 'Tacos',
    'url': _urlTacosAsada,
    'disponible': true,
  },
  <String, Object?>{
    'id': 'tacos-al-pastor',
    'nombre': 'Tacos al pastor',
    'categoria': 'Tacos',
    'url': _urlTacosPastor,
    'disponible': true,
  },
];

http.Response _jsonResponse(Object body, int status) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: const <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

Widget _form({
  required ProductService service,
  required Platillo? platillo,
  required String accion,
}) =>
    MaterialApp(
      home: PlatilloForm(
        platillo: platillo,
        accion: accion,
        titulo: accion == 'crear' ? 'Nuevo platillo' : 'Editar platillo',
        token: _token,
        onGuardar: (_) {},
        productService: service,
      ),
    );

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('PlatilloForm · biblioteca visual', () {
    testWidgets('muestra el catálogo completo y guarda la imagen elegida',
        (tester) async {
      late http.Request capturada;

      final client = MockClient((request) async {
        if (request.url.path == '/api/imagenes-predeterminadas') {
          return _jsonResponse(_catalogo, 200);
        }
        if (request.method == 'POST' && request.url.path == '/api/platillos') {
          capturada = request;
          return _jsonResponse(<String, Object?>{
            'id': 1,
            'nombre': 'Prueba',
            'precio': 100,
            'disponible': true,
            'imageUrl': _urlTacosPastor,
          }, 201);
        }
        return http.Response('', 404);
      });

      await tester.pumpWidget(_form(
        service: ProductService(client: client),
        platillo: null,
        accion: 'crear',
      ));

      await _tapVisible(tester, find.byIcon(Icons.camera_alt));
      await _tapVisible(tester, find.text('Imágenes predeterminadas'));

      expect(find.text('Hamburguesas'), findsOneWidget);
      expect(find.text('Pizzas'), findsOneWidget);
      expect(find.text('Tacos'), findsOneWidget);
      expect(find.text('Hamburguesa clasica'), findsOneWidget);
      expect(find.text('Pizza margarita'), findsOneWidget);
      expect(find.text('Tacos asada'), findsOneWidget);
      expect(find.text('Tacos al pastor'), findsOneWidget);

      await _tapVisible(
          tester, find.widgetWithText(ChoiceChip, 'Tacos al pastor'));

      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), 'Prueba');
      await tester.enterText(campos.at(1), 'Descripción de prueba');
      await tester.enterText(campos.at(2), '100');
      await tester.enterText(campos.at(3), 'Tacos');

      await _tapVisible(tester, find.text('Guardar'));

      expect(capturada.method, 'POST');
      final body = jsonDecode(capturada.body) as Map<String, dynamic>;
      expect(body['imageUrl'], _urlTacosPastor);
    });

    testWidgets('editar sin cambiar la imagen conserva su URL actual',
        (tester) async {
      const imageUrl = '/images/platillos/existente.png';
      late http.Request capturada;

      final client = MockClient((request) async {
        if (request.method == 'PUT' &&
            request.url.path == '/api/platillos/11') {
          capturada = request;
          return _jsonResponse(<String, Object?>{
            'id': 11,
            'nombre': 'Platillo existente',
            'descripcion': 'Descripcion existente',
            'precio': 100,
            'categoria': 'Pruebas',
            'disponible': true,
            'imageUrl': imageUrl,
          }, 200);
        }
        return http.Response('', 404);
      });

      await tester.pumpWidget(_form(
        service: ProductService(client: client),
        platillo: const Platillo(
          id: 11,
          nombre: 'Platillo existente',
          descripcion: 'Descripcion existente',
          precio: 100,
          categoria: 'Pruebas',
          disponible: true,
          imageUrl: imageUrl,
        ),
        accion: 'editar',
      ));

      await _tapVisible(tester, find.text('Guardar'));

      expect(capturada.method, 'PUT');
      final body = jsonDecode(capturada.body) as Map<String, dynamic>;
      expect(body['imageUrl'], imageUrl);
    });

    testWidgets('seleccionar otra imagen solo afecta al platillo editado',
        (tester) async {
      const imageUrl = '/images/platillos/existente.png';
      late http.Request capturada;

      final client = MockClient((request) async {
        if (request.url.path == '/api/imagenes-predeterminadas') {
          return _jsonResponse(_catalogo, 200);
        }
        if (request.method == 'PUT' &&
            request.url.path == '/api/platillos/11') {
          capturada = request;
          return _jsonResponse(<String, Object?>{
            'id': 11,
            'nombre': 'Platillo existente',
            'descripcion': 'Descripcion existente',
            'precio': 100,
            'categoria': 'Pruebas',
            'disponible': true,
            'imageUrl': _urlPizza,
          }, 200);
        }
        return http.Response('', 404);
      });

      await tester.pumpWidget(_form(
        service: ProductService(client: client),
        platillo: const Platillo(
          id: 11,
          nombre: 'Platillo existente',
          descripcion: 'Descripcion existente',
          precio: 100,
          categoria: 'Pruebas',
          disponible: true,
          imageUrl: imageUrl,
        ),
        accion: 'editar',
      ));

      await _tapVisible(tester, find.text('Cambiar imagen'));
      await _tapVisible(tester, find.text('Imágenes predeterminadas'));
      await _tapVisible(
          tester, find.widgetWithText(ChoiceChip, 'Pizza margarita'));

      await _tapVisible(tester, find.text('Guardar'));

      final body = jsonDecode(capturada.body) as Map<String, dynamic>;
      expect(capturada.url.path, '/api/platillos/11');
      expect(body['imageUrl'], _urlPizza);
    });
  });
}
