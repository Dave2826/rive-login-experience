import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../services/session_controller.dart';

/// Pantalla de perfil conectada a Firebase Authentication.
///
/// Muestra:
/// - Correo electrónico de la cuenta.
/// - Fotografía de perfil o un avatar predeterminado.
/// - UID de Firebase (seleccionable y copiable).
/// - Fecha de creación de la cuenta.
///
/// El cierre de sesión limpia la sesión JWT ([SessionController]) y la de
/// Firebase, y regresa al login a través de [SessionGate] limpiando la pila de
/// navegación para que no sea posible volver al catálogo con "Atrás".
class ProfileScreen extends StatefulWidget {
  final SessionController session;

  const ProfileScreen({super.key, required this.session});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;

  String _formatDate(DateTime? date) {
    if (date == null) return 'No disponible';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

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

    if (confirmed != true || !mounted) return;

    setState(() => _signingOut = true);
    try {
      // Cierra la sesión JWT (SessionGate reacciona y muestra el login) y la
      // sesión de Firebase si existiera.
      await widget.session.signOut();
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      // Elimina el perfil (y cualquier ruta empujada) para dejar visible el
      // login que SessionGate ya renderiza en la raíz: no se puede volver al
      // catálogo con "Atrás".
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error al cerrar sesión. Inténtalo de nuevo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // Sin usuario no hay datos que mostrar: regresar al gate/login.
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final email = user.email ?? 'No disponible';
    final uid = user.uid;
    final createdAt = _formatDate(user.metadata.creationTime);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Perfil'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: _signingOut ? null : _confirmLogout,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(child: _buildAvatar(user.photoURL)),
            const SizedBox(height: 22),
            _buildInfoCard(
              icon: Icons.email_outlined,
              label: 'Correo',
              value: email,
            ),
            const SizedBox(height: 12),
            _buildUidCard(uid),
            const SizedBox(height: 12),
            _buildInfoCard(
              icon: Icons.calendar_today_outlined,
              label: 'Cuenta creada',
              value: createdAt,
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _signingOut ? null : _confirmLogout,
              icon: _signingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout),
              label: Text(_signingOut ? 'Cerrando sesión...' : 'Cerrar sesión'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar(String? photoUrl) {
    final url = photoUrl?.trim() ?? '';
    final hasPhoto = url.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.neonPink.withValues(alpha: 0.6),
          width: 2,
        ),
      ),
      child: CircleAvatar(
        radius: 52,
        backgroundColor: AppColors.surfaceHigh,
        backgroundImage: hasPhoto ? NetworkImage(url) : null,
        child: hasPhoto
            ? null
            : const Icon(Icons.person, size: 52, color: AppColors.lavender),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return _cardShell(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.neonCyan, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.lavender,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warmWhite,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUidCard(String uid) {
    return _cardShell(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.fingerprint, color: AppColors.neonCyan, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'UID de Firebase',
                  style: TextStyle(fontSize: 12, color: AppColors.lavender),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  uid,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.warmWhite,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copiar UID',
            icon: const Icon(Icons.copy, size: 18, color: AppColors.lavender),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: uid));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('UID copiado al portapapeles')),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _cardShell({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.nightBlue,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neonPink.withValues(alpha: 0.18)),
      ),
      child: child,
    );
  }
}
