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

  const PlatilloForm({
    super.key,
    required this.platillo,
    required this.accion,
    required this.titulo,
    required this.token,
    required this.onGuardar,
  });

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
      builder: (BuildContext context) => SafeArea(
        child: Wrap(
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
          ],
        ),
      ),
    );

    // Si el usuario cancela (bottom sheet cerrado sin selección), no hacer nada
    if (action != 'camera' && action != 'gallery') return;

    // Llamar al picker con el origen seleccionado
    await _pickImage(action == 'camera' ? ImageSource.camera : ImageSource.gallery);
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
      final service = ProductService();
      await service.deleteImage(widget.platillo!.id, widget.token);
      setState(() {
        _imagenPersistida = null;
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
      final service = ProductService();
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

      final service = ProductService();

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
    if (_imagenPersistida != null && _imagenPersistida!.isNotEmpty) {
      return _buildImageNetwork(_imagenPersistida!);
    }
    return _buildEmptyImageWidget();
  }

  Widget _buildImageLocal() {
    return Stack(
      clipBehavior: Clip.none,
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
    );
  }

  Widget _buildImageNetwork(String url) {
    return Image.network(
      resolveImageUrl(url), width: 100, height: 100, fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const CircularProgressIndicator(strokeWidth: 2);
        },
      errorBuilder: (c, e, s) => _buildEmptyImageWidget(),
    );
  }

  Widget _buildEmptyImageWidget() {
    return Stack(
      clipBehavior: Clip.none,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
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

              if (widget.platillo != null) ...[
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
              ],
            ],
        ),
      ),
    ),
  );
}
}
