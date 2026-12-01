import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_drive_animation/config/api_config.dart';
import 'package:login_drive_animation/models/platillo.dart';
import 'package:login_drive_animation/services/api_exceptions.dart';
import 'package:login_drive_animation/services/product_service.dart';

const String _token = 'jwt-de-prueba';

const Map<String, String> _jsonHeaders = <String, String>{
  'content-type': 'application/json; charset=utf-8',
};

const List<Map<String, Object?>> _platillosJson = <Map<String, Object?>>[
  <String, Object?>{
    'id': 1,
    'nombre': 'Hamburguesa Clásica',
    'descripcion': 'Carne de res con queso, lechuga y tomate.',
    'precio': 180.0,
    'categoria': 'Hamburguesas',
    'disponible': true,
  },
  <String, Object?>{
    'id': 2,
    'nombre': 'Agua de horchata',
    'descripcion': null,
    'precio': 35,
    'categoria': null,
    'disponible': false,
  },
];

ProductService _serviceWith(MockClient client) =>
    ProductService(client: client);

void main() {
  group('ProductService.getProducts · solicitud', () {
    test('envía GET a /api/platillos con accept y bearer', () async {
      late http.Request captured;

      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(<Map<String, Object?>>[]),
          200,
          headers: _jsonHeaders,
        );
      });

      await _serviceWith(client).getProducts(_token);

      expect(captured.method, 'GET');
      expect(captured.url, ApiConfig.platillosUri);
      expect(captured.headers['accept'], 'application/json');
      expect(captured.headers['authorization'], 'Bearer $_token');
    });
  });

  group('ProductService.getProducts · respuestas exitosas', () {
    test('mapea una lista válida a Platillo', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(_platillosJson),
          200,
          headers: _jsonHeaders,
        ),
      );

      final platillos = await _serviceWith(client).getProducts(_token);

      expect(platillos, hasLength(2));
      expect(platillos.first, isA<Platillo>());
      expect(platillos.first.id, 1);
      expect(platillos.first.nombre, 'Hamburguesa Clásica');
      expect(platillos.first.precio, 180.0);
      expect(platillos.first.disponible, isTrue);
      expect(platillos.last.id, 2);
      expect(platillos.last.descripcion, isNull);
      expect(platillos.last.categoria, isNull);
      expect(platillos.last.precio, 35.0);
      expect(platillos.last.disponible, isFalse);
    });

    test(
      'devuelve una lista vacía cuando el backend no tiene platillos',
      () async {
        final client = MockClient(
          (_) async => http.Response('[]', 200, headers: _jsonHeaders),
        );

        final platillos = await _serviceWith(client).getProducts(_token);

        expect(platillos, isEmpty);
      },
    );

    test('decodifica correctamente caracteres acentuados en UTF-8', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<Map<String, Object?>>[
            <String, Object?>{
              'id': 9,
              'nombre': 'Piña colada',
              'descripcion': 'Bebida con piña, coco y limón.',
              'precio': 65.5,
              'categoria': 'Bebidas',
              'disponible': true,
            },
          ]),
          200,
          headers: _jsonHeaders,
        ),
      );

      final platillos = await _serviceWith(client).getProducts(_token);

      expect(platillos.single.nombre, 'Piña colada');
      expect(platillos.single.descripcion, 'Bebida con piña, coco y limón.');
      expect(platillos.single.categoria, 'Bebidas');
    });
  });

  group('ProductService.getProducts · respuestas inválidas', () {
    test('un objeto en lugar de lista lanza FormatException', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<String, Object?>{'error': 'no es una lista'}),
          200,
          headers: _jsonHeaders,
        ),
      );

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('catálogo'),
          ),
        ),
      );
    });

    test('una lista con un elemento no objeto lanza FormatException', () async {
      final client = MockClient(
        (_) async =>
            http.Response(jsonEncode(<Object?>[1]), 200, headers: _jsonHeaders),
      );

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('catálogo'),
          ),
        ),
      );
    });

    test('un JSON inválido lanza FormatException', () async {
      final client = MockClient(
        (_) async =>
            http.Response('<html>error</html>', 200, headers: _jsonHeaders),
      );

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('catálogo'),
          ),
        ),
      );
    });
  });

  group('ProductService.getProducts · errores HTTP', () {
    test('HTTP 401 señala token inválido', () async {
      final client = MockClient((_) async => http.Response('{}', 401));

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<UnauthorizedException>().having(
            (e) => e.message,
            'message',
            contains('no autorizada'),
          ),
        ),
      );
    });

    test('HTTP 500 señala error interno del servidor', () async {
      final client = MockClient((_) async => http.Response('{}', 500));

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            contains('Error interno'),
          ),
        ),
      );
    });

    test('HTTP 400 incluye el código en el mensaje', () async {
      final client = MockClient((_) async => http.Response('{}', 400));

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            contains('400'),
          ),
        ),
      );
    });
  });

  group('ProductService.getProducts · fallos de red', () {
    test('TimeoutException se propaga', () async {
      final client = MockClient(
        (_) async => throw TimeoutException('simulado'),
      );

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<TimeoutException>().having(
            (e) => e.message,
            'message',
            contains('Tiempo de espera'),
          ),
        ),
      );
    });

    test('SocketException se propaga como fallo de conexión', () async {
      final client = MockClient(
        (_) async => throw const SocketException('conexión rechazada'),
      );

      await expectLater(
        _serviceWith(client).getProducts(_token),
        throwsA(
          isA<SocketException>().having(
            (e) => e.message,
            'message',
            contains('No fue posible'),
          ),
        ),
      );
    });
  });

  group('ProductService.createPlatillo', () {
    test('envía POST JSON y decodifica la respuesta en UTF-8 sin charset',
        () async {
      late http.Request captured;

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 42,
              'nombre': 'Piña colada',
              'descripcion': 'Bebida con piña y limón.',
              'precio': 65.5,
              'categoria': 'Bebidas',
              'disponible': true,
            }),
          ),
          201,
          // Sin charset: el cliente debe decodificar siempre como UTF-8.
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      final creado = await _serviceWith(client).createPlatillo(
        const Platillo(
          id: 0,
          nombre: 'Piña colada',
          descripcion: 'Bebida con piña y limón.',
          precio: 65.5,
          categoria: 'Bebidas',
          disponible: true,
        ),
        _token,
      );

      expect(captured.method, 'POST');
      expect(captured.url, ApiConfig.platillosUri);
      expect(captured.headers['accept'], 'application/json');
      expect(captured.headers['content-type'], contains('application/json'));
      expect(captured.headers['authorization'], 'Bearer $_token');
      expect(captured.body, contains('Piña colada'));
      expect(creado.id, 42);
      expect(creado.nombre, 'Piña colada');
      expect(creado.descripcion, 'Bebida con piña y limón.');
    });

    test('envía la URL relativa de una imagen predeterminada en el JSON',
        () async {
      late http.Request captured;
      const imageUrl = '/images/default/tacos/tacos-al-pastor.jpg';

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 43,
              'nombre': 'Tacos al pastor',
              'precio': 95.0,
              'disponible': true,
              'imageUrl': imageUrl,
            }),
          ),
          201,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      final creado = await _serviceWith(client).createPlatillo(
        const Platillo(
          id: 0,
          nombre: 'Tacos al pastor',
          precio: 95.0,
          disponible: true,
          imageUrl: imageUrl,
        ),
        _token,
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['imageUrl'], imageUrl);
      expect(creado.imageUrl, imageUrl);
    });

    test('propaga el mensaje del backend cuando responde 400', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'message': 'El nombre del platillo es obligatorio',
            }),
          ),
          400,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        ),
      );

      await expectLater(
        _serviceWith(client).createPlatillo(
          const Platillo(
            id: 0,
            nombre: '',
            precio: 1,
            disponible: true,
          ),
          _token,
        ),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            'El nombre del platillo es obligatorio',
          ),
        ),
      );
    });
  });

  group('ProductService.updatePlatillo', () {
    test('envía PUT a /api/platillos/{id} y conserva la imagen', () async {
      late http.Request captured;

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 7,
              'nombre': 'Chile en nogada',
              'precio': 150,
              'disponible': true,
              'imageUrl': '/images/platillos/anterior.png',
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      final actualizado = await _serviceWith(client).updatePlatillo(
        7,
        const Platillo(
          id: 7,
          nombre: 'Chile en nogada',
          precio: 150,
          disponible: true,
        ),
        _token,
      );

      expect(captured.method, 'PUT');
      expect(captured.url.path, '/api/platillos/7');
      expect(captured.headers['authorization'], 'Bearer $_token');
      expect(actualizado.id, 7);
      expect(actualizado.nombre, 'Chile en nogada');
      expect(actualizado.imageUrl, '/images/platillos/anterior.png');
    });

    test('conserva la imagen existente cuando el usuario no la cambia',
        () async {
      late http.Request captured;
      const imageUrl = '/images/platillos/existente.png';

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 11,
              'nombre': 'Platillo existente',
              'precio': 100,
              'disponible': true,
              'imageUrl': imageUrl,
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      final actualizado = await _serviceWith(client).updatePlatillo(
        11,
        const Platillo(
          id: 11,
          nombre: 'Platillo existente',
          precio: 100,
          disponible: true,
          imageUrl: imageUrl,
        ),
        _token,
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['imageUrl'], imageUrl);
      expect(actualizado.imageUrl, imageUrl);
    });

    test('envía la imagen predeterminada seleccionada en el PUT', () async {
      late http.Request captured;
      const imageUrl = '/images/default/pizzas/pizza-margarita.jpg';

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 7,
              'nombre': 'Pizza margarita',
              'precio': 150,
              'disponible': true,
              'imageUrl': imageUrl,
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      final actualizado = await _serviceWith(client).updatePlatillo(
        7,
        const Platillo(
          id: 7,
          nombre: 'Pizza margarita',
          precio: 150,
          disponible: true,
          imageUrl: imageUrl,
        ),
        _token,
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['imageUrl'], imageUrl);
      expect(actualizado.imageUrl, imageUrl);
    });
  });

  group('ProductService.deleteImage', () {
    test('considera exitosa la respuesta 204 No Content', () async {
      late http.Request captured;

      final client = MockClient((request) async {
        captured = request;
        return http.Response('', 204);
      });

      final eliminada =
          await _serviceWith(client).deleteImage(3, _token);

      expect(eliminada, isTrue);
      expect(captured.method, 'DELETE');
      expect(captured.url.path, '/api/platillos/3/imagen');
      expect(captured.headers['authorization'], 'Bearer $_token');
    });

    test('devuelve false cuando el platillo no existe', () async {
      final client = MockClient((_) async => http.Response('', 404));

      expect(await _serviceWith(client).deleteImage(99, _token), isFalse);
    });

    test('señala token inválido con 401', () async {
      final client = MockClient((_) async => http.Response('', 401));

      await expectLater(
        _serviceWith(client).deleteImage(3, _token),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test('propaga el mensaje del backend en 500', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'message': 'No se pudo actualizar el platillo',
            }),
          ),
          500,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        ),
      );

      await expectLater(
        _serviceWith(client).deleteImage(3, _token),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            'No se pudo actualizar el platillo',
          ),
        ),
      );
    });
  });

  group('ProductService.uploadImage', () {
    late Directory tempDir;
    late File imageFile;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('ada_upload_test_');
      imageFile = File('${tempDir.path}${Platform.pathSeparator}foto.png')
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('envía multipart con el campo file y decodifica la respuesta',
        () async {
      late http.Request captured;

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 5,
              'nombre': 'Pozole',
              'precio': 120,
              'disponible': true,
              'imageUrl': '/images/platillos/nueva.png',
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      final actualizado = await _serviceWith(client)
          .uploadImage(5, _token, imageFile);

      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/platillos/5/imagen');
      expect(captured.headers['accept'], 'application/json');
      expect(captured.headers['authorization'], 'Bearer $_token');
      expect(captured.headers['content-type'], contains('multipart/form-data'));
      final bodyText = latin1.decode(captured.bodyBytes).toLowerCase();
      expect(bodyText, contains('name="file"'));
      expect(bodyText, contains('foto.png'));
      expect(bodyText, contains('content-type: image/png'));
      expect(actualizado.imageUrl, '/images/platillos/nueva.png');
    });

    test('envía image/jpeg cuando el archivo es .jpg', () async {
      late http.Request captured;
      final jpgFile =
          File('${tempDir.path}${Platform.pathSeparator}foto.jpg')
            ..writeAsBytesSync(<int>[0xFF, 0xD8, 0xFF, 0xE0]);

      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 5,
              'nombre': 'Pozole',
              'precio': 120,
              'disponible': true,
              'imageUrl': '/images/platillos/nueva.jpg',
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        );
      });

      await _serviceWith(client).uploadImage(5, _token, jpgFile);

      final bodyText = latin1.decode(captured.bodyBytes).toLowerCase();
      expect(bodyText, contains('content-type: image/jpeg'));
    });

    test('propaga el mensaje del backend en 413', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'message': 'La imagen excede el tamaño máximo permitido',
            }),
          ),
          413,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        ),
      );

      await expectLater(
        _serviceWith(client).uploadImage(5, _token, imageFile),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            'La imagen excede el tamaño máximo permitido',
          ),
        ),
      );
    });

    test('propaga el mensaje del backend en 500', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'message': 'No se pudo guardar la imagen en el servidor.',
            }),
          ),
          500,
          headers: const <String, String>{
            'content-type': 'application/json',
          },
        ),
      );

      await expectLater(
        _serviceWith(client).uploadImage(5, _token, imageFile),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            'No se pudo guardar la imagen en el servidor.',
          ),
        ),
      );
    });

    test('rechaza un archivo inexistente antes de llamar al servidor',
        () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('', 200);
      });

      await expectLater(
        _serviceWith(client).uploadImage(
          5,
          _token,
          File('${tempDir.path}${Platform.pathSeparator}no-existe.png'),
        ),
        throwsA(isA<HttpException>()),
      );
      expect(called, isFalse);
    });

    test('rechaza un archivo vacío antes de llamar al servidor', () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('', 200);
      });
      final emptyFile =
          File('${tempDir.path}${Platform.pathSeparator}vacia.png')
            ..writeAsBytesSync(<int>[]);

      await expectLater(
        _serviceWith(client).uploadImage(5, _token, emptyFile),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            contains('vacío'),
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('rechaza un archivo mayor al límite antes de llamar al servidor',
        () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('', 200);
      });

      await expectLater(
        _serviceWith(client).uploadImage(5, _token, imageFile, maxSize: 2),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            contains('límite'),
          ),
        ),
      );
      expect(called, isFalse);
    });
  });
}
