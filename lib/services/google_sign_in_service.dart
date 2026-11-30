import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

// --- Nivel superior: Estados del servicio Google Sign-In ---
// Dart no permite declarar enums dentro de clases; deben estar al nivel superior.

enum GoogleSignInState {
  idle,
  inProgress,
  success,
  cancelled,
  error,
}

/// Resultado del flujo de Google Sign-In.
class GoogleSignInResult {
  /// Estado final del flujo.
  final GoogleSignInState state;
  /// Firebase ID Token obtenido (null si fallo o canceló).
  final String? idToken;
  /// Correo electrónico del usuario (null si no está disponible).
  final String? email;
  /// Nombre para mostrar del usuario (null si no está disponible).
  final String? displayName;
  /// Mensaje de error (null si éxito).
  final String? message;

  GoogleSignInResult({
    required this.state,
    this.idToken,
    this.email,
    this.displayName,
    this.message,
  });
}

/// Servicio aislado para Google Sign-In con Firebase Authentication.
/// Utiliza el paquete oficial google_sign_in y Firebase Authentication.
/// No tiene dependencias de SessionController, SessionGate, AuthService ni del flujo
/// tradicional de login. Su único propósito es obtener el Firebase ID Token
/// del usuario tras una autenticación exitosa con Google.
class GoogleSignInService {
  /// Referencia al servicio Google Sign-In.
  final _googleSignIn = GoogleSignIn();

  /// Referencia singleton a Firebase Auth.
  final _auth = FirebaseAuth.instance;

  /// Estado actual del servicio.
  GoogleSignInState _state = GoogleSignInState.idle;
  GoogleSignInState get state => _state;

  /// Controlador de stream para notificar cambios de estado.
  final _stateController = StreamController<GoogleSignInState>.broadcast();
  Stream<GoogleSignInState> get stateStream => _stateController.stream;

  /// Inicia el flujo de Google Sign-In.
  /// Retorna el resultado con el Firebase ID Token, email y displayName.
  Future<GoogleSignInResult> signIn() async {
    // No es necesario BuildContext aquí ya que el servicio es puro/aislado.
    // El contexto se pasaría desde la UI si se requiere mostrar diálogos,
    // pero el servicio en sí no requiere context para su lógica básica.
    _state = GoogleSignInState.inProgress;
    _stateController.sink.add(_state);

    try {
      // Iniciar el flujo de Google Sign-In usando el paquete oficial.
      // Este método abre el selector nativo de cuentas (Android/iOS) o popup (Web).
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // El usuario canceló la selección de cuenta.
        _state = GoogleSignInState.cancelled;
        _stateController.sink.add(_state);
        return GoogleSignInResult(
          state: GoogleSignInState.cancelled,
          idToken: null,
        );
      }

      // Obtener la autenticación de Google (accessToken e idToken de Google).
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // --- PUNTO CLAVE: Construir AuthCredential usando GoogleAuthProvider.credential(...)
      // Este es el patrón oficial para crear las credenciales a partir de los tokens de Google.
      // Ambos tokens (accessToken e idToken de Google) se incluyen para el credential completo.
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Autenticar con Firebase usando las credenciales de Google.
      final userCredential =
          await _auth.signInWithCredential(credential);

      // Usuario autenticado exitosamente en Firebase.
      _state = GoogleSignInState.success;
      _stateController.sink.add(_state);

      // Obtener el Firebase ID Token del usuario autenticado.
      // Esto es asíncrono; aquí lo obtenemos dentro del método para retornarlo directamente.
      final String? firebaseIdToken =
          userCredential.user != null
              ? await userCredential.user!.getIdToken()
              : null;

      return GoogleSignInResult(
        state: GoogleSignInState.success,
        idToken: firebaseIdToken,
        email: userCredential.user?.email,
        displayName: userCredential.user?.displayName,
      );
    } on FirebaseAuthException catch (e) {
      // Error de Firebase Authentication.
      _state = GoogleSignInState.error;
      _stateController.sink.add(_state);

      // Mapear errores de Firebase a nuestros estados
      String message;
      if (e.code == 'operation_not_allowed') {
        message = 'Google Sign-In no está habilitado en Firebase Console. '
            'Por habilite el proveedor Google en la consola de Firebase.';
      } else if (e.code == 'pending_operation') {
        message = 'Hay una operación de Google Sign-In pendiente. '
            'Por complete la operación actual antes de iniciar una nueva.';
      } else if (e.code == 'network_error') {
        message = 'Error de red. Por verifique su conexión e intente de nuevo.';
      } else {
        message = 'Error de autenticación con Google: ${e.message}';
      }

      return GoogleSignInResult(
        state: GoogleSignInState.error,
        idToken: null,
        message: message,
      );
    } catch (e) {
      // Error inesperado.
      _state = GoogleSignInState.error;
      _stateController.sink.add(_state);

      return GoogleSignInResult(
        state: GoogleSignInState.error,
        idToken: null,
        message: 'Error inesperado durante Google Sign-In: $e',
      );
    }
  }

  /// Cierra el stream y libera recursos.
  void dispose() {
    _stateController.close();
  }
}