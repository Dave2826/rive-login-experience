import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../models/platillo.dart';
import '../services/api_exceptions.dart';
import '../services/product_service.dart';
import '../services/session_controller.dart';
import '../utils/image_url.dart';
import '../widgets/platillo_form.dart';

class ProductsScreen extends StatefulWidget {
  final SessionController session;

  /// Servicio inyectable para pruebas; en producción se usa [ProductService].
  final ProductService? productService;

  const ProductsScreen({
    super.key,
    required this.session,
    this.productService,
  });

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late final ProductService productService;
  late Future<List<Platillo>> productsFuture;
  late final String _token;

  final TextEditingController _searchController = TextEditingController();

  String _searchText = '';

  /// Categorías elegidas en el panel "Filtros". Varias pueden estar activas.
  final Set<String> _selectedCategories = <String>{};
  bool _showAvailableOnly = false;
  bool _showUnavailableOnly = false;

  @override
  void initState() {
    super.initState();
    productService = widget.productService ?? ProductService();
    _token = widget.session.token ?? '';
    productsFuture = _fetchProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Único punto donde un 401 del catálogo invalida la sesión.
  Future<List<Platillo>> _fetchProducts() async {
    try {
      return await productService.getProducts(_token);
    } on UnauthorizedException {
      await widget.session.expireSession();
      rethrow;
    }
  }

  /// Recarga el catálogo sin lanzar una petición nueva en cada rebuild.
  Future<void> _loadProducts() async {
    setState(() {
      productsFuture = _fetchProducts();
    });
    try {
      await productsFuture;
    } catch (_) {
      // FutureBuilder renderiza el error; no se toca la sesión aquí.
    }
  }

  /// Cierre de sesión existente: SessionController + FirebaseAuth.
  /// No se hace navegación manual; SessionGate reacciona al cambio de estado.
  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres cerrar la sesión actual?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    await widget.session.signOut();

    // Cierra también la sesión de Firebase, si existiera.
    await FirebaseAuth.instance.signOut();
  }

  String _getErrorMessage(dynamic error) {
    if (error == null) {
      return 'No se pudieron cargar los platillos.\n'
          'Verifica tu conexión e inténtalo de nuevo.';
    }
    final str = error.toString();
    if (str.contains('401') || str.contains('Sesión no autorizada')) {
      return 'Sesión no autorizada o token inválido.\nVuelve a iniciar sesión.';
    }
    if (str.contains('500') || str.contains('Error interno')) {
      return 'Error interno del servidor al cargar el menú.\nInténtalo más tarde.';
    }
    if (str.contains('SocketException') || str.contains('conectar')) {
      return 'No fue posible conectar con el servidor.\n'
          'Verifica tu conexión e inténtalo de nuevo.';
    }
    if (str.contains('TimeoutException') || str.contains('agotado')) {
      return 'Tiempo de espera agotado al conectar con el servidor.\n'
          'Inténtalo más tarde.';
    }
    if (str.contains('FormatException') || str.contains('interpretar')) {
      return 'No se pudo interpretar la respuesta del catálogo.';
    }
    return 'No se pudieron cargar los platillos.\n'
        'Verifica tu conexión e inténtalo de nuevo.';
  }

  /// Abre el formulario existente. El propio [PlatilloForm] cierra el diálogo
  /// y llama a [onGuardar]; aquí solo se recarga el catálogo.
  void _showFormulario(BuildContext context, Platillo? platillo) {
    showDialog<void>(
      context: context,
      builder: (context) => PlatilloForm(
        platillo: platillo,
        accion: platillo == null ? 'crear' : 'editar',
        titulo: platillo == null ? 'Nuevo platillo' : 'Editar platillo',
        token: _token,
        onGuardar: (_) {
          if (mounted) {
            setState(() {
              productsFuture = _fetchProducts();
            });
          }
        },
      ),
    );
  }

  Future<bool?> _confirmDelete(String nombrePlatillo) async {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar platillo'),
        content: Text('¿Está seguro de eliminar el platillo "$nombrePlatillo"?'),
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
  }

  /// Eliminación usando el servicio existente y recarga estándar.
  Future<void> _deletePlatillo(Platillo platillo) async {
    final confirmed = await _confirmDelete(platillo.nombre);
    if (confirmed != true || !mounted) return;

    try {
      await productService.deletePlatillo(platillo.id, _token);
      await _loadProducts();
    } on UnauthorizedException {
      await widget.session.expireSession();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar el platillo: $e')),
      );
    }
  }

  Future<void> _handleAction(String value, Platillo platillo) async {
    switch (value) {
      case 'editar':
        _showFormulario(context, platillo);
        break;
      case 'eliminar':
        await _deletePlatillo(platillo);
        break;
    }
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchText = '';
      _selectedCategories.clear();
      _showAvailableOnly = false;
      _showUnavailableOnly = false;
    });
  }

  /// "Todas" restablece categorías y disponibilidad, pero conserva la búsqueda
  /// para no introducir un cambio de comportamiento no solicitado.
  void _resetCatalogControls() {
    setState(() {
      _selectedCategories.clear();
      _showAvailableOnly = false;
      _showUnavailableOnly = false;
    });
  }

  bool _hasActiveFilters() {
    return _searchText.trim().isNotEmpty ||
        _selectedCategories.isNotEmpty ||
        _showAvailableOnly ||
        _showUnavailableOnly;
  }

  /// Filtrado local: no modifica la lista original ni el servicio.
  bool _matchesFilters(Platillo platillo) {
    final query = _searchText.trim().toLowerCase();
    if (query.isNotEmpty) {
      final inNombre = platillo.nombre.toLowerCase().contains(query);
      final inDescripcion =
          platillo.descripcion?.toLowerCase().contains(query) ?? false;
      if (!inNombre && !inDescripcion) return false;
    }

    if (_selectedCategories.isNotEmpty) {
      final categoria = platillo.categoria?.trim() ?? '';
      if (!_selectedCategories.contains(categoria)) return false;
    }

    // Disponible y Agotado son excluyentes entre sí en la interfaz.
    if (_showAvailableOnly && !platillo.disponible) return false;
    if (_showUnavailableOnly && platillo.disponible) return false;

    return true;
  }

  /// Categorías reales del catálogo cargado, no de un cache vacío.
  List<String> _categoriesFrom(List<Platillo> platillos) {
    final categories = <String>{
      for (final platillo in platillos)
        if (platillo.categoria != null && platillo.categoria!.trim().isNotEmpty)
          platillo.categoria!.trim(),
    };
    final result = categories.toList()..sort();
    return result;
  }

  Widget _buildCompactChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? AppColors.warmWhite : AppColors.lavender,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      onSelected: onSelected,
    );
  }

  /// Panel compacto de categorías con selección múltiple.
  Future<void> _showCategoryFiltersSheet(List<Platillo> platillos) async {
    final categories = _categoriesFrom(platillos);
    final draft = <String>{..._selectedCategories};

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: StatefulBuilder(
                builder: (context, setSheetState) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Filtrar por categoría',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warmWhite,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.45,
                        ),
                        child: SingleChildScrollView(
                          child: categories.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Text(
                                    'No hay categorías disponibles.',
                                    style: TextStyle(
                                      color: AppColors.lavender,
                                      fontSize: 13,
                                    ),
                                  ),
                                )
                              : Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    for (final category in categories)
                                      FilterChip(
                                        label: Text(category),
                                        selected: draft.contains(category),
                                        showCheckmark: false,
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 2,
                                        ),
                                        onSelected: (selected) {
                                          setSheetState(() {
                                            if (selected) {
                                              draft.add(category);
                                            } else {
                                              draft.remove(category);
                                            }
                                          });
                                        },
                                      ),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: () => setSheetState(draft.clear),
                            child: const Text('Limpiar'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              if (mounted) {
                                setState(() {
                                  _selectedCategories
                                    ..clear()
                                    ..addAll(draft);
                                });
                              }
                              Navigator.of(sheetContext).pop();
                            },
                            icon: const Icon(Icons.check),
                            label: const Text('Aplicar filtros'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(List<Platillo> platillos) {
    return Container(
      color: AppColors.deepBlue,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _searchText = value);
            },
            decoration: InputDecoration(
              labelText: 'Buscar platillo',
              hintText: 'Nombre o descripción',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchText.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchText = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 0,
            children: [
              _buildCompactChip(
                label: 'Todas',
                selected: _selectedCategories.isEmpty &&
                    !_showAvailableOnly &&
                    !_showUnavailableOnly,
                onSelected: (_) => _resetCatalogControls(),
              ),
              _buildCompactChip(
                label: _selectedCategories.isEmpty
                    ? 'Filtros'
                    : 'Filtros (${_selectedCategories.length})',
                selected: _selectedCategories.isNotEmpty,
                onSelected: (_) => _showCategoryFiltersSheet(platillos),
              ),
              _buildCompactChip(
                label: 'Disponible',
                selected: _showAvailableOnly,
                onSelected: (selected) {
                  setState(() {
                    _showAvailableOnly = selected;
                    if (selected) _showUnavailableOnly = false;
                  });
                },
              ),
              _buildCompactChip(
                label: 'Agotado',
                selected: _showUnavailableOnly,
                onSelected: (selected) {
                  setState(() {
                    _showUnavailableOnly = selected;
                    if (selected) _showAvailableOnly = false;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _buildErrorState(Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 56, color: AppColors.lavender),
            const SizedBox(height: 16),
            Text(
              _getErrorMessage(error),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: AppColors.warmWhite),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadProducts,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({required bool hasPlatillos}) {
    final title = hasPlatillos
        ? 'No hay platillos con estos filtros'
        : 'No hay platillos disponibles';
    final subtitle = hasPlatillos
        ? 'Intente quitar algunos filtros o buscar otro platillo.'
        : 'El catálogo está vacío. Presione el botón + para crear uno nuevo.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.filter_list, size: 56, color: AppColors.lavender),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.warmWhite,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.lavender),
            ),
            if (_hasActiveFilters())
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Limpiar filtros'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlatilloImage(Platillo platillo) {
    final rawUrl = platillo.imageUrl?.trim() ?? '';
    final hasImage = rawUrl.isNotEmpty;

    Widget placeholder = Container(
      color: AppColors.surfaceHigh,
      child: const Icon(Icons.restaurant_menu, size: 30, color: AppColors.lavender),
    );

    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.neonPink.withValues(alpha: 0.25),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.network(
              resolveImageUrl(rawUrl),
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                        : null,
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                debugPrint(
                  'ADA_IMAGE_ERROR id=${platillo.id} raw="$rawUrl" '
                  'resolved="${resolveImageUrl(rawUrl)}" '
                  'error=$error stack=$stackTrace',
                );
                return placeholder;
              },
            )
          : placeholder,
    );
  }

  Widget _buildPlatilloCard(Platillo platillo) {
    final categoria = platillo.categoria?.trim() ?? '';
    final descripcion = platillo.descripcion?.trim() ?? '';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      color: AppColors.nightBlue,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.neonPink.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPlatilloImage(platillo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    platillo.nombre.isNotEmpty ? platillo.nombre : 'Sin nombre',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.warmWhite,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (descripcion.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      descripcion,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.lavender,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      if (categoria.isNotEmpty) ...[
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.magenta.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.neonPink.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              categoria,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warmWhite,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          platillo.disponible ? 'Disponible' : 'Agotado',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: platillo.disponible
                                ? AppColors.success
                                : AppColors.error,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '\$${platillo.precio.toStringAsFixed(2)} MXN',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.neonCyan,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Acciones del platillo',
                        icon: const Icon(
                          Icons.more_vert,
                          size: 18,
                          color: AppColors.lavender,
                        ),
                        padding: EdgeInsets.zero,
                        onSelected: (value) => _handleAction(value, platillo),
                        itemBuilder: (context) => const [
                          PopupMenuItem<String>(
                            value: 'editar',
                            child: Text('Editar'),
                          ),
                          PopupMenuItem<String>(
                            value: 'eliminar',
                            child: Text('Eliminar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Menú de Platillos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            tooltip: 'Perfil y configuración',
            onPressed: () => _showProfileBottomSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: _confirmLogout,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showFormulario(context, null),
        tooltip: 'Nuevo platillo',
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Platillo>>(
        future: productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Column(
              children: [
                _buildFilterBar(const <Platillo>[]),
                Expanded(child: _buildLoadingState()),
              ],
            );
          }

          if (snapshot.hasError) {
            return Column(
              children: [
                _buildFilterBar(const <Platillo>[]),
                Expanded(child: _buildErrorState(snapshot.error)),
              ],
            );
          }

          final platillos = snapshot.data ?? const <Platillo>[];
          final filtered = platillos.where(_matchesFilters).toList();

          return Column(
            children: [
              _buildFilterBar(platillos),
              Expanded(
                child: filtered.isEmpty
                    ? _buildEmptyState(hasPlatillos: platillos.isNotEmpty)
                    : RefreshIndicator(
                        onRefresh: _loadProducts,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            return _buildPlatilloCard(filtered[index]);
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showProfileBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Aplicación',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.warmWhite,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'login_drive_animation',
                style: TextStyle(fontSize: 16, color: AppColors.lavender),
              ),
              const SizedBox(height: 4),
              const Text(
                'Versión 0.1.0',
                style: TextStyle(fontSize: 14, color: AppColors.lavender),
              ),
              const Divider(height: 32),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.error),
                title: const Text('Cerrar sesión'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  _confirmLogout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
