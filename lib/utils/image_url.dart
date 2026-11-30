import '../config/api_config.dart';

/// Resuelve la URL con la que se debe cargar una imagen de platillo.
///
/// El backend persiste rutas relativas (por ejemplo
/// `/images/platillos/123_foto.png`). `Image.network` requiere una URL
/// absoluta con host, por lo que se antepone la URL base de la API cuando la
/// ruta recibida es relativa. Las URLs absolutas se devuelven sin cambios.
String resolveImageUrl(String rawUrl) {
  final url = rawUrl.trim();
  if (url.isEmpty) return url;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;

  final base = ApiConfig.baseUrl.endsWith('/')
      ? ApiConfig.baseUrl.substring(0, ApiConfig.baseUrl.length - 1)
      : ApiConfig.baseUrl;

  return url.startsWith('/') ? '$base$url' : '$base/$url';
}
