/// Excepción lanzada cuando el backend responde `401` en un recurso
/// protegido, lo que indica que el token no es válido o ya expiró.
///
/// Es distinta de `AuthException`: un `401` al iniciar sesión es un error de
/// credenciales, mientras que este `401` invalida la sesión en curso.
class UnauthorizedException implements Exception {
  final String message;

  const UnauthorizedException([
    this.message = 'Sesión no autorizada o token inválido.',
  ]);

  @override
  String toString() => message;
}

/// Excepción lanzada ante errores HTTP generales del servicio.
///
/// Se utiliza para reportar errores del servidor que no caen en las
/// categorías de excepción más específicas (como UnauthorizedException).
class HttpException implements Exception {
  final String message;

  const HttpException([this.message = 'Error HTTP']);

  @override
  String toString() => message;
}