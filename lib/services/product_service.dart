import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../models/platillo.dart';
import 'api_exceptions.dart';

class ProductService {
  final http.Client _client;

  ProductService({http.Client? client}) : _client = client ?? http.Client();

  /// Decodifica el cuerpo como UTF-8 y exige un objeto JSON.
  ///
  /// No se usa `response.body` porque, cuando el servidor no declara charset,
  /// el paquete `http` lo interpreta como latin-1 y corrompe acentos.
  Map<String, dynamic> _decodeJsonObject(http.Response response) {
    final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Respuesta inesperada del servidor.');
    }

    return decoded;
  }

  /// Obtiene la lista de imagenes predeterminadas desde el backend Spring Boot.
  ///
  /// Requiere el token JWT para la cabecera `Authorization: Bearer <token>`.
  /// Retorna una lista de mapas con los campos: id, nombre, categoria, url, disponible.
  /// Lanza [UnauthorizedException] si el token no es válido.
  /// Lanza [HttpException] en errores del servidor o formato inesperado.
  Future<List<Map<String, dynamic>>> getDefaultImages(String token) async {
    try {
      final response = await _client
          .get(
            ApiConfig.defaultImagesUri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));

        if (decoded is! List) {
          throw const FormatException(
            'No se pudo interpretar la respuesta de imagenes predeterminadas.',
          );
        }

        // Filtrar solo las que tienen disponible: true
        final List<Map<String, dynamic>> disponibles = [];
        for (final item in decoded) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException(
              'Formato inesperado en la respuesta de imagenes predeterminadas.',
            );
          }
          final disponible = item['disponible'] ?? false;
          if (disponible == true) {
            disponibles.add(item);
          }
        }

        return disponibles;
      } else if (response.statusCode == 401) {
        throw const UnauthorizedException();
      } else if (response.statusCode >= 500) {
        throw HttpException(
          'Error interno en el servidor al cargar las imagenes predeterminadas.',
        );
      } else {
        throw HttpException(
          'Error del servidor al obtener imagenes predeterminadas (${response.statusCode}).',
        );
      }
    } on SocketException {
      throw const SocketException('No fue posible conectar con el servidor.');
    } on TimeoutException {
      throw TimeoutException(
        'Tiempo de espera agotado al conectar con el servidor de imagenes predeterminadas.',
      );
    } on FormatException {
      throw const FormatException(
        'No se pudo interpretar la respuesta de imagenes predeterminadas.',
      );
    }
  }

  /// Extrae el mensaje de error del backend sin ocultar el codigo HTTP.
  String _errorMessage(http.Response response, String fallback) {
    try {
      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final dynamic message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } on FormatException {
      // El cuerpo no es JSON: se conserva el mensaje de respaldo.
    }

    return fallback;
  }

  /// Obtiene la lista de platillos desde el backend Spring Boot.
  ///
  /// Requiere el token JWT para la cabecera `Authorization: Bearer <token>`.
  Future<List<Platillo>> getProducts(String token) async {
    try {
      final response = await _client
          .get(
            ApiConfig.platillosUri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));

        if (decoded is! List) {
          throw const FormatException(
            'No se pudo interpretar la respuesta del catálogo.',
          );
        }

        final platillos = <Platillo>[];

        for (final item in decoded) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException(
              'No se pudo interpretar la respuesta del catálogo.',
            );
          }

          platillos.add(Platillo.fromJson(item));
        }

        return platillos;
      } else if (response.statusCode == 401) {
        throw const UnauthorizedException();
      } else if (response.statusCode >= 500) {
        throw const HttpException(
          'Error interno en el servidor al cargar los platillos.',
        );
      } else {
        throw HttpException(
          'Error del servidor al obtener platillos (${response.statusCode}).',
        );
      }
    } on SocketException {
      throw const SocketException('No fue posible conectar con el servidor.');
    } on TimeoutException {
      throw TimeoutException(
        'Tiempo de espera agotado al conectar con el servidor.',
      );
    } on FormatException {
      throw const FormatException(
        'No se pudo interpretar la respuesta del catálogo.',
      );
    }
  }

  /// Crea un nuevo platillo en el backend.
  /// - [platillo] Datos del platillo a crear.
  /// - [token] Token JWT de autenticación.
  /// Retorna el platillo creado con la ID asignada.
  /// Lanza [UnauthorizedException] si el token no es válido.
  /// Lanza [HttpException] en errores del servidor.
  Future<Platillo> createPlatillo(Platillo platillo, String token) async {
    final response = await _client
        .post(
          ApiConfig.platillosUri,
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(platillo.toJson()),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 201) {
      return Platillo.fromJson(_decodeJsonObject(response));
    } else if (response.statusCode == 401) {
      throw const UnauthorizedException();
    } else if (response.statusCode >= 500) {
      throw HttpException(_errorMessage(
        response,
        'Error interno del servidor al crear el platillo.',
      ));
    } else {
      throw HttpException(_errorMessage(
        response,
        'Error al crear el platillo (${response.statusCode}).',
      ));
    }
  }

  /// Actualiza un platillo existente en el backend.
  /// - [id] ID del platillo a actualizar.
  /// - [platillo] Nuevos datos del platillo.
  /// - [token] Token JWT de autenticación.
  /// Retorna el platillo actualizado.
  /// Lanza [UnauthorizedException] si el token no es válido.
  /// Lanza [HttpException] en errores del servidor.
  Future<Platillo> updatePlatillo(int id, Platillo platillo, String token) async {
    final uri =
        ApiConfig.platillosUri.replace(path: '${ApiConfig.platillosUri.path}/$id');
    final response = await _client
        .put(
          uri,
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(platillo.toJson()),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      return Platillo.fromJson(_decodeJsonObject(response));
    } else if (response.statusCode == 401) {
      throw const UnauthorizedException();
    } else if (response.statusCode == 404) {
      throw HttpException(_errorMessage(response, 'El platillo no existe.'));
    } else if (response.statusCode >= 500) {
      throw HttpException(_errorMessage(
        response,
        'Error interno del servidor al actualizar el platillo.',
      ));
    } else {
      throw HttpException(_errorMessage(
        response,
        'Error al actualizar el platillo (${response.statusCode}).',
      ));
    }
  }

  /// Elimina un platillo del backend.
  /// - [id] ID del platillo a eliminar.
  /// - [token] Token JWT de autenticación.
  /// Lanza [UnauthorizedException] si el token no es válido.
  /// Lanza [HttpException] en errores del servidor.
  Future<void> deletePlatillo(int id, String token) async {
    final uri =
        ApiConfig.platillosUri.replace(path: '${ApiConfig.platillosUri.path}/$id');
    final response = await _client
        .delete(
          uri,
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 204) return;
    if (response.statusCode == 401) throw const UnauthorizedException();
    if (response.statusCode == 404) return;
    if (response.statusCode >= 500) {
      throw HttpException(_errorMessage(
        response,
        'Error interno del servidor al eliminar el platillo.',
      ));
    }
    throw HttpException(_errorMessage(
      response,
      'Error al eliminar el platillo (${response.statusCode}).',
    ));
  }

  /// Devuelve el tipo MIME real del archivo segun su extension.
  ///
  /// `MultipartFile.fromPath` usa `application/octet-stream` por defecto, lo
  /// que impide validar el archivo por su tipo declarado. Enviar el MIME
  /// correcto permite rechazar formatos no soportados desde el cliente.
  MediaType _imageMediaType(String path) {
    final extension = path.split('.').last.toLowerCase();
    const mimeByExtension = <String, String>{
      'png': 'image/png',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'webp': 'image/webp',
      'gif': 'image/gif',
    };
    final mime = mimeByExtension[extension] ?? 'application/octet-stream';
    final separator = mime.indexOf('/');

    return MediaType(
      mime.substring(0, separator),
      mime.substring(separator + 1),
    );
  }

  /// Sube una imagen para un platillo existente.
  ///
  /// - [id] Identificador del platillo.
  /// - [token] Token JWT de autenticación.
  /// - [file] Archivo de imagen a subir (multipart/form-data, campo 'file').
  /// - [maxSize] Tamaño máximo permitido en bytes (default: 10 MB, igual que
  ///   el límite configurado en Spring Boot).
  ///
  /// Lanza [HttpException] en errores de validación o del servidor.
  /// Lanza [SocketException] o [TimeoutException] en problemas de red.
  /// Retorna el platillo actualizado con la nueva imageUrl.
  Future<Platillo> uploadImage(int id, String token, File file,
      {int maxSize = 10 * 1024 * 1024}) async {
    // Validación preliminar: archivo vacío
    if (!file.existsSync()) {
      throw HttpException('El archivo de imagen no existe.');
    }

    // Validación preliminar: tamaño vacío o nulo
    final fileSize = file.lengthSync();
    if (fileSize == 0) {
      throw HttpException('El archivo de imagen está vacío.');
    }

    // Validación preliminar: tamaño excedido
    if (fileSize > maxSize) {
      throw HttpException(
          'El archivo de imagen excede el límite de $maxSize bytes (${maxSize ~/ (1024 * 1024)} MB).');
    }

    final request = http.MultipartRequest(
      'POST',
      ApiConfig.platillosUri
          .replace(path: '${ApiConfig.platillosUri.path}/$id/imagen'),
    );

    // Se pide JSON explícitamente: sin Accept, Spring puede negociar XML.
    request.headers.addAll({
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    });

    // Agregar el archivo como campo 'file' en multipart
    final filename =
        file.uri.pathSegments.isNotEmpty ? file.uri.pathSegments.last : 'imagen';
    request.files.add(await http.MultipartFile.fromPath(
      'file',
      file.path,
      filename: filename,
      contentType: _imageMediaType(file.path),
    ));

    // Se usa el cliente inyectado (no `request.send()`, que crea uno nuevo)
    // para respetar la configuración del cliente y permitir pruebas.
    final streamed = await _client.send(request).timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 200) {
      // El backend actualiza imageUrl en el platillo
      return Platillo.fromJson(_decodeJsonObject(response));
    } else if (response.statusCode == 400) {
      // Solicitud inválida (archivo inválido, tipo no compatible, etc.)
      throw HttpException(_errorMessage(
        response,
        'Solicitud inválida al subir imagen.',
      ));
    } else if (response.statusCode == 401) {
      throw const UnauthorizedException();
    } else if (response.statusCode == 403) {
      // Permisos insuficientes - no se cierra sesión automáticamente
      throw HttpException(_errorMessage(
        response,
        'Permisos insuficientes para subir la imagen.',
      ));
    } else if (response.statusCode == 404) {
      // Platillo no encontrado
      throw HttpException(_errorMessage(response, 'El platillo no existe.'));
    } else if (response.statusCode == 413) {
      // Archivo demasiado grande (validación redundante con la frontend)
      throw HttpException(_errorMessage(
        response,
        'El archivo excede el límite permitido.',
      ));
    } else if (response.statusCode == 409) {
      // Conflicto, si el platillo no puede ser actualizado
      throw HttpException(_errorMessage(
        response,
        'No se puede subir la imagen: conflicto con el platillo.',
      ));
    } else if (response.statusCode >= 500) {
      // Error interno del servidor
      throw HttpException(_errorMessage(
        response,
        'Error interno del servidor al subir la imagen.',
      ));
    } else {
      throw HttpException(_errorMessage(
        response,
        'Error inesperado al subir la imagen (${response.statusCode}).',
      ));
    }
  }

  /// Elimina la imagen asociada a un platillo.
  ///
  /// - [id] Identificador del platillo.
  /// - [token] Token JWT de autenticación.
  ///
  /// Retorna [true] si la eliminación fue exitosa.
  /// Retorna [false] si el platillo no existe (404).
  /// Lanza [UnauthorizedException] si el token no es válido.
  /// Lanza [HttpException] en otros errores.
  Future<bool> deleteImage(int id, String token) async {
    final response = await _client
        .delete(
          ApiConfig.platillosUri
              .replace(path: '${ApiConfig.platillosUri.path}/$id/imagen'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 10));

    // El backend responde 204 No Content al eliminar la imagen.
    if (response.statusCode == 200 || response.statusCode == 204) return true;
    if (response.statusCode == 401) throw const UnauthorizedException();
    if (response.statusCode == 404) return false;
    if (response.statusCode == 409) {
      throw HttpException(_errorMessage(
        response,
        'No se puede eliminar la imagen: conflicto con el platillo.',
      ));
    }
    if (response.statusCode >= 500) {
      throw HttpException(_errorMessage(
        response,
        'Error interno del servidor al eliminar la imagen.',
      ));
    }
    throw HttpException(_errorMessage(
      response,
      'Error al eliminar la imagen (${response.statusCode}).',
    ));
  }
}
