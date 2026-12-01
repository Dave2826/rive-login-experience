import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/platillo.dart';
import '../services/product_service.dart';
import '../services/api_exceptions.dart';
import '../utils/image_url.dart';
import '../config/app_strings.dart';

class PlatilloForm extends StatefulWidget {
  final Platillo? platillo;
  final String accion;
  final String titulo;
  final String token;
  final void Function(Platillo?) onGuardar;

  final ProductService apiService;

  PlatilloForm({
    super.key,
    required this.platillo,
    required this.accion,
    required this.titulo,
    required this.token,
    required this.onGuardar,
    ProductService? productService,
  }) : apiService = productService ?? ProductService();

  @override
  State<PlatilloForm> createState() => _PlatilloFormState();
}

class _PlatilloFormState extends State<PlatilloForm> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _descripcionController = TextEditingController();
  final _precioController = TextEditingController();
  final _categoriaController = TextEditingController();
  bool _disponible = true;
  bool _cargando = false;
  String? _error;

  // Gestión de imágenes
  String? _imagenPersistida;
  XFile? _imagenLocalSeleccionada;
  bool _cargandoImagen = false;
  String? _errorImagen;
  String? _platilloIdCreado;
  bool _falloUpload = false;

  // Galería de imagenes predeterminadas
  bool _cargandoImagenesPredeterminadas = false;
  List<Map<String, dynamic>> _imagenesPredeterminadas = [];
  Map<String, dynamic>? _imagenPredeterminadaSeleccionada;

  @override
  void initState() {
    super.initState();
    _imagenPersistida = widget.platillo?.imageUrl;

    if (widget.platillo != null) {
      _nombreController.text = widget.platillo!.nombre;
      _descripcionController.text = widget.platillo!.descripcion ?? '';
      _precioController.text = widget.platillo!.precio.toStringAsFixed(2);
      _categoriaController.text = widget.platillo!.categoria ?? '';
      _disponible = widget.platillo!.disponible;
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _descripcionController.dispose();
    _precioController.dispose();
    _categoriaController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        // Mantiene el archivo dentro del límite de 10 MB del backend y evita
        // subir fotos de camara sin comprimir.
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked != null) {
        setState(() {
          _imagenLocalSeleccionada = picked;
          _imagenPredeterminadaSeleccionada = null;
          _errorImagen = null;
          _falloUpload = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorImagen = 'No se pudo seleccionar la imagen: $e';
      });
    }
  }

  /// Muestra un bottom sheet para seleccionar el origen de la imagen.
  /// Solo se ejecuta si el usuario no cancela.
  Future<void> _seleccionarOrigenImagen() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        final bottomInset = MediaQuery.of(context).viewInsets.bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.camera_alt, color: Colors.blue),
                    title: const Text('Tomar foto'),
                    onTap: () => Navigator.of(context).pop('camera'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.image, color: Colors.green),
                    title: const Text('Elegir de galería'),
                    onTap: () => Navigator.of(context).pop('gallery'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.palette, color: Colors.purple),
                    title: const Text('Imágenes predeterminadas'),
                    onTap: () => Navigator.of(context).pop('predeterminadas'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    // Si el usuario cancela (bottom sheet cerrado sin selección), no hacer nada
    if (action != 'camera' && action != 'gallery' && action != 'predeterminadas') return;

    if (action == 'predeterminadas') {
      await _mostrarCatalogoImagenesPredeterminadas();
    } else {
      // Llamar al picker con el origen seleccionado
      await _pickImage(action == 'camera' ? ImageSource.camera : ImageSource.gallery);
    }
  }

  /// Muestra el catálogo de imagenes predeterminadas desde el backend,
  /// organizadas por categoria. Permite al usuario seleccionar una y la
  /// establece como {@code _imagenPersistida}.
  Future<void> _mostrarCatalogoImagenesPredeterminadas() async {
    setState(() {
      _cargandoImagenesPredeterminadas = true;
      _imagenesPredeterminadas = [];
      _imagenPredeterminadaSeleccionada = null;
    });

    try {
      final service = widget.apiService;
      final List<Map<String, dynamic>> catalogo =
          await service.getDefaultImages(widget.token);

      // Solo se marca como seleccionada la imagen que ya está persistida en
      // el platillo. No se elige automáticamente la primera del catálogo:
      // eso sustituiría silenciosamente la imagen real del platillo.
      Map<String, dynamic>? seleccionada;
      for (final imagen in catalogo) {
        if (imagen['url'] == _imagenPersistida) {
          seleccionada = imagen;
          break;
        }
      }

      setState(() {
        _imagenesPredeterminadas = catalogo;
        _cargandoImagenesPredeterminadas = false;
        _imagenPredeterminadaSeleccionada = seleccionada;
      });
    } on UnauthorizedException {
      setState(() {
        _cargandoImagenesPredeterminadas = false;
        _errorImagen = 'Sesión no autorizada. Vuelve a iniciar sesión.';
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudieron cargar las imagenes: sesión expirada')),
      );
    } on HttpException catch (e) {
      setState(() {
        _cargandoImagenesPredeterminadas = false;
        _errorImagen = e.message;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar las imagenes: ${e.toString()}'),
      ));
    } catch (e) {
      setState(() {
        _cargandoImagenesPredeterminadas = false;
        _errorImagen = 'Error inesperado: ${e.toString()}';
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}'),
      ));
    }
  }

  /// Fija la imagen predeterminada como la referencia que se enviará al
  /// backend en el JSON del platillo (no como un archivo multipart).
  void _seleccionarImagenPredeterminada(Map<String, dynamic> imagen) {
    final url = imagen['url'] as String?;
    if (url == null || url.isEmpty) return;

    setState(() {
      _imagenPredeterminadaSeleccionada = imagen;
      _imagenPersistida = url;
      _imagenLocalSeleccionada = null;
      _cargandoImagenesPredeterminadas = false;
      _errorImagen = null;
      _error = null;
      _falloUpload = false;
    });
  }

  void _deseleccionarImagenPredeterminada() {
    setState(() {
      _imagenPredeterminadaSeleccionada = null;
      _imagenPersistida = null;
      _imagenLocalSeleccionada = null;
      _cargandoImagenesPredeterminadas = false;
      _errorImagen = null;
      _falloUpload = false;
    });
  }

  void _cancelarSeleccionImagen() {
    setState(() {
      _imagenLocalSeleccionada = null;
      _errorImagen = null;
      _falloUpload = false;
    });
  }

  Future<void> _eliminarImagenPersistida() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar imagen'),
        content: const Text('¿Está seguro de quitar la imagen de este platillo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _cargandoImagen = true);

    try {
      final service = widget.apiService;
      await service.deleteImage(widget.platillo!.id, widget.token);
      setState(() {
        _imagenPersistida = null;
        _imagenPredeterminadaSeleccionada = null;
        _imagenLocalSeleccionada = null;
        _cargandoImagen = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Imagen eliminada correctamente')),
      );
    } on UnauthorizedException {
      setState(() {
        _errorImagen = 'Sesión no autorizada.';
        _cargandoImagen = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo eliminar: sesión expirada')),
      );
    } catch (e) {
      setState(() {
        _errorImagen = 'Error al eliminar: ${e.toString()}';
        _cargandoImagen = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  /// Marca la imagen como pendiente conservando el platillo ya creado.
  void _marcarFalloUpload(String detalle) {
    if (!mounted) return;
    final id = _platilloIdCreado ?? widget.platillo?.id.toString() ?? '';
    setState(() {
      _falloUpload = true;
      _cargandoImagen = false;
      _cargando = false;
      _errorImagen = id.isEmpty
          ? 'El platillo ya está guardado, pero la imagen no se pudo subir: $detalle'
          : 'El platillo #$id ya está guardado, pero la imagen no se pudo subir: $detalle';
    });
    // El platillo ya existe: refrescar el catálogo aunque la imagen falle.
    widget.onGuardar(null);
  }

  Future<void> _subirImagen() async {
    final int? idPlatillo =
        widget.platillo?.id ?? int.tryParse(_platilloIdCreado ?? '');
    if (idPlatillo == null || _imagenLocalSeleccionada == null) return;

    setState(() {
      _cargandoImagen = true;
      _errorImagen = null;
      _falloUpload = false;
    });

    try {
      final service = widget.apiService;
      final file = File(_imagenLocalSeleccionada!.path);
      final platilloConImagen = await service.uploadImage(
        idPlatillo,
        widget.token,
        file,
      );

      if (!mounted) return;
      setState(() {
        _imagenPersistida = platilloConImagen.imageUrl;
        _imagenLocalSeleccionada = null;
        _cargandoImagen = false;
        _falloUpload = false;
        _errorImagen = null;
      });

      widget.onGuardar(platilloConImagen);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Imagen subida exitosamente')),
      );
      Navigator.of(context).pop();
    } on UnauthorizedException {
      if (!mounted) return;
      setState(() {
        _cargandoImagen = false;
        _errorImagen = 'Sesión no autorizada. Vuelve a iniciar sesión.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo subir la imagen: sesión expirada'),
        ),
      );
    } on HttpException catch (e) {
      _marcarFalloUpload(e.message);
    } on SocketException {
      _marcarFalloUpload('No fue posible conectar con el servidor.');
    } on TimeoutException {
      _marcarFalloUpload('Tiempo de espera agotado al subir la imagen.');
    } catch (e) {
      _marcarFalloUpload(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _cargandoImagen = false;
          _cargando = false;
        });
      }
    }
  }

  Future<void> _reintentarUpload() async {
    if (_imagenLocalSeleccionada == null) return;
    await _subirImagen();
  }

  Future<void> _guardar() async {
    if (_cargando || _cargandoImagen) return;
    if (!_formKey.currentState!.validate()) return;

    // Si el platillo ya se creó y solo falta la imagen, reintentar únicamente
    // la subida. Así un fallo de imagen nunca crea un platillo duplicado.
    if (widget.accion == 'crear' && _platilloIdCreado != null) {
      await _subirImagen();
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final Platillo nuevoPlatillo = Platillo(
        id: widget.platillo?.id ?? 0,
        nombre: _nombreController.text.trim(),
        descripcion: _descripcionController.text.trim().isNotEmpty
            ? _descripcionController.text.trim()
            : null,
        precio: double.tryParse(_precioController.text.trim()) ?? 0.0,
        categoria: _categoriaController.text.trim().isNotEmpty
            ? _categoriaController.text.trim()
            : null,
        disponible: _disponible,
        imageUrl: _imagenPersistida,
      );

      final service = widget.apiService;

      if (widget.accion == 'crear') {
        final platilloCreado =
            await service.createPlatillo(nuevoPlatillo, widget.token);

        _platilloIdCreado = platilloCreado.id.toString();
        _imagenPersistida = platilloCreado.imageUrl;

        if (_imagenLocalSeleccionada != null) {
          await _subirImagen();
        } else {
          if (!mounted) return;
          setState(() => _cargando = false);
          widget.onGuardar(platilloCreado);
          Navigator.of(context).pop();
        }
      } else {
        final platilloActualizado = await service.updatePlatillo(
          nuevoPlatillo.id,
          nuevoPlatillo,
          widget.token,
        );

        if (_imagenLocalSeleccionada != null) {
          await _subirImagen();
        } else {
          if (!mounted) return;
          setState(() => _cargando = false);
          widget.onGuardar(platilloActualizado);
          Navigator.of(context).pop();
        }
      }
    } on UnauthorizedException {
      if (!mounted) return;
      setState(() {
        _error = 'Sesión no autorizada. Vuelve a iniciar sesión.';
        _cargando = false;
      });
    } on HttpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _cargando = false;
      });
    } on SocketException {
      if (!mounted) return;
      setState(() {
        _error = 'No fue posible conectar con el servidor.';
        _cargando = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _error = 'Tiempo de espera agotado al guardar el platillo.';
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error inesperado: ${e.toString()}';
        _cargando = false;
      });
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Widget _buildPreviewImage(BuildContext context) {
    if (_imagenLocalSeleccionada != null) {
      return _buildImageLocal();
    }
    if (_imagenPredeterminadaSeleccionada != null && _imagenPredeterminadaSeleccionada!.isNotEmpty) {
      return _buildImagePredeterminada(_imagenPredeterminadaSeleccionada!);
    }
    if (_imagenPersistida != null && _imagenPersistida!.isNotEmpty) {
      return _buildImageNetwork(_imagenPersistida!);
    }
    return _buildEmptyImageWidget();
  }

  Widget _buildImagePredeterminada(Map<String, dynamic> imagen) {
    final url = imagen['url'] as String;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Image.network(
            resolveImageUrl(url), width: 100, height: 100, fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const CircularProgressIndicator(strokeWidth: 2);
            },
            errorBuilder: (c, e, s) => _buildEmptyImageWidget(),
          ),
          Positioned(
            top: -4, right: -4,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _deseleccionarImagenPredeterminada,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 20, color: Colors.black),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageLocal() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Image.file(File(_imagenLocalSeleccionada!.path),
              width: 100, height: 100, fit: BoxFit.cover),
          Positioned(
            top: -4, right: -4,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _cancelarSeleccionImagen,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 20, color: Colors.black),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageNetwork(String url) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        resolveImageUrl(url), width: 100, height: 100, fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const CircularProgressIndicator(strokeWidth: 2);
          },
        errorBuilder: (c, e, s) => _buildEmptyImageWidget(),
      ),
    );
  }

  Widget _buildEmptyImageWidget() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Container(
            width: 100, height: 100,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.image, size: 40, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Sin imagen', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -4, right: -4,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _seleccionarOrigenImagen,
                child: const Padding(
                  padding: EdgeInsets.all(5),
                  child: Icon(Icons.camera_alt, size: 20, color: Colors.blue),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPredeterminadaChip({
    required String categoria,
    required String nombre,
    required String url,
    required double width,
  }) {
    final yaSeleccionada = _imagenPredeterminadaSeleccionada?['url'] == url;
    return SizedBox(
      width: width,
      child: ChoiceChip(
        labelPadding: EdgeInsets.zero,
        padding: const EdgeInsets.all(8),
        label: SizedBox(
          width: width - 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.network(
                resolveImageUrl(url), width: 60, height: 60, fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const CircularProgressIndicator(strokeWidth: 2);
                },
                errorBuilder: (c, e, s) =>
                    const Icon(Icons.image, size: 40, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              Text(
                nombre.isEmpty ? categoria : nombre,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
        selected: yaSeleccionada,
        onSelected: (selected) {
          if (selected) {
            _seleccionarImagenPredeterminada(<String, dynamic>{
              'categoria': categoria,
              'nombre': nombre,
              'url': url,
            });
          }
        },
        selectedColor: Colors.purple.shade100,
        checkmarkColor: Colors.purple,
      ),
    );
  }

  /// Cuadrícula vertical agrupada por categoría.
  ///
  /// No crea un scroll propio: el formulario ya tiene un `SingleChildScrollView`
  /// y el catálogo debe formar parte de ese mismo flujo de desplazamiento.
  Widget _buildCatalogoImagenesPredeterminadas(double maxWidth) {
    const spacing = 12.0;
    final columnCount = maxWidth >= 520 ? 3 : 2;
    final itemWidth = (maxWidth - spacing * (columnCount - 1)) / columnCount;

    final agrupadas = <String, List<Map<String, dynamic>>>{};
    for (final imagen in _imagenesPredeterminadas) {
      final categoria = imagen['categoria'] as String? ?? 'Otros';
      agrupadas
          .putIfAbsent(categoria, () => <Map<String, dynamic>>[])
          .add(imagen);
    }

    final secciones = <Widget>[];
    for (final entry in agrupadas.entries) {
      secciones.add(
        Padding(
          padding: EdgeInsets.only(top: secciones.isEmpty ? 4 : 16),
          child: Text(
            entry.key,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      );
      secciones.add(const SizedBox(height: 8));
      secciones.add(
        Wrap(
          spacing: spacing,
          runSpacing: 8,
          children: entry.value.map((imagen) {
            final url = imagen['url'] as String;
            final categoria = imagen['categoria'] as String? ?? entry.key;
            final nombre = imagen['nombre'] as String? ?? '';
            return _buildPredeterminadaChip(
              categoria: categoria,
              nombre: nombre,
              url: url,
              width: itemWidth,
            );
          }).toList(),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: secciones,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              const SizedBox(height: 16),
              _buildPreviewImage(context),
              const SizedBox(height: 24),

              TextFormField(
                controller: _nombreController,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (v) => v?.trim().isEmpty == true ? 'Requerido' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descripcionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: AppStrings.subtituloDescripcion,
                ),
                validator: (v) => v?.trim().isEmpty == true ? 'Requerido' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _precioController,
                decoration: const InputDecoration(labelText: 'Precio'),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final vv = double.tryParse(v?.trim() ?? '0');
                  return vv != null && vv > 0 ? null : 'Mayor a 0';
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _categoriaController,
                decoration: const InputDecoration(labelText: 'Categoría'),
                validator: (v) => v?.trim().isEmpty == true ? 'Requerido' : null,
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: true,
                    label: Text('Disponible'),
                    icon: Icon(Icons.check_circle),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text('No disponible'),
                    icon: Icon(Icons.cancel),
                  ),
                ],
                selected: {_disponible},
                onSelectionChanged: (v) => setState(() => _disponible = v.first),
              ),
              const SizedBox(height: 24),

              if (_cargando)
                const CircularProgressIndicator()
              else if (_error != null)
                Container(color: Colors.red.shade100,
                    child: Row(children: [Icon(Icons.error, color: Colors.red), Expanded(child: Text(_error!))]))
              else if (_cargandoImagen)
                const CircularProgressIndicator()
              else if (_falloUpload)
                Container(color: Colors.orange.shade100,
                    child: Row(children: [Icon(Icons.warning, color: Colors.orange), Expanded(child: Text(_errorImagen ?? ''))]))
              else if (_errorImagen != null)
                Container(color: Colors.orange.shade100,
                    child: Row(children: [Icon(Icons.error, color: Colors.orange), Expanded(child: Text(_errorImagen!))])),

              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: _cargando || _cargandoImagen
                    ? null
                    : (_falloUpload ? _reintentarUpload : _guardar),
                child: _cargando
                    ? const CircularProgressIndicator(strokeWidth: 2, color: Colors.white)
                    : _falloUpload
                        ? const Text('Reintentar subida de imagen')
                        : const Text('Guardar'),
              ),
              const SizedBox(height: 16),

              if (widget.platillo != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_imagenPersistida != null && _imagenPersistida!.isNotEmpty)
                      TextButton(
                        onPressed: _cargandoImagen ? null : _eliminarImagenPersistida,
                        child: const Text('Eliminar imagen'),
                      ),
                    const SizedBox(width: 8),
                    _imagenLocalSeleccionada != null
                        ? TextButton(
                            onPressed: _cargandoImagen ? null : _cancelarSeleccionImagen,
                            child: const Text('Reemplazar imagen'),
                          )
                        : TextButton(
                            onPressed: _cargandoImagen ? null : _seleccionarOrigenImagen,
                            child: const Text('Cambiar imagen'),
                          ),
                  ],
                ),
              if (_cargandoImagenesPredeterminadas)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_imagenesPredeterminadas.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _buildCatalogoImagenesPredeterminadas(constraints.maxWidth),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
