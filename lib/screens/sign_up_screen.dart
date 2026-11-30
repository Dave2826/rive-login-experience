import 'dart:async';

import 'package:flutter/material.dart';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

import '../config/app_strings.dart';
import '../config/app_theme.dart';
import '../widgets/neon_background.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;

  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  Timer? _debounce;

  void _runValidation(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() {});
    });
  }

  Future<void> _handleSignUp() async {
    setState(() {
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmPasswordError = null;
    });

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    String? nameError;
    String? emailError;
    String? passwordError;
    String? confirmPasswordError;

    if (name.isEmpty) {
      nameError = AppStrings.nameRequired;
    } else if (name.length < 2) {
      nameError = AppStrings.nameTooShort;
    }

    if (email.isEmpty) {
      emailError = AppStrings.emailRequired;
    } else if (!email.endsWith('@tecdesoftware.edu.mx')) {
      emailError = AppStrings.nonInstitutionalDomain;
    }

    if (password.isEmpty) {
      passwordError = AppStrings.passwordRequired;
    } else if (password.length < 8) {
      passwordError = AppStrings.minEightChars;
    } else if (!RegExp(r'[A-Z]').hasMatch(password)) {
      passwordError = AppStrings.minUppercase;
    } else if (!RegExp(r'[a-z]').hasMatch(password)) {
      passwordError = AppStrings.minLowercase;
    } else if (!RegExp(r'[0-9]').hasMatch(password)) {
      passwordError = AppStrings.minNumber;
    } else if (!RegExp(r'[@$!%*?&]').hasMatch(password)) {
      passwordError = AppStrings.minSymbol;
    }

    if (confirmPassword.isEmpty) {
      confirmPasswordError = AppStrings.confirmRequired;
    } else if (confirmPassword != password) {
      confirmPasswordError = AppStrings.passwordsDontMatch;
    }

    if (nameError != null ||
        emailError != null ||
        passwordError != null ||
        confirmPasswordError != null) {
      setState(() {
        _nameError = nameError;
        _emailError = emailError;
        _passwordError = passwordError;
        _confirmPasswordError = confirmPasswordError;
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      final credential = await firebase_auth.FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);

      // Actualizar DisplayName con el nombre proporcionado
      if (credential.user != null) {
        await credential.user!.updateDisplayName(name.trim());
      }

      bool verificationSent = false;

      try {
        await credential.user?.sendEmailVerification();
        verificationSent = true;
      } on firebase_auth.FirebaseAuthException {
        verificationSent = false;
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            verificationSent
                ? AppStrings.verificationSentMessage
                : AppStrings.verificationFailedMessage,
          ),
          backgroundColor: verificationSent ? Colors.green : Colors.orange,
          duration: const Duration(seconds: 6),
        ),
      );

      // Regresar a LoginScreen
      if (mounted) {
        Navigator.pop(context);
      }
    } on firebase_auth.FirebaseAuthException catch (e) {
      setState(() {
        if (e.code == 'email-already-in-use') {
          _emailError = AppStrings.emailAlreadyInUse;
        } else if (e.code == 'invalid-email') {
          _emailError = AppStrings.invalidEmail;
        } else if (e.code == 'weak-password') {
          _passwordError = AppStrings.weakPassword;
        } else {
          _emailError = '${AppStrings.createAccountError} ${e.message}';
        }
      });
    } catch (_) {
      setState(() {
        _emailError = AppStrings.unexpectedError;
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Debounce para validaciones en tiempo real
  Timer? _debounce2;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _debounce?.cancel();
    _debounce2?.cancel();
    super.dispose();
  }

  OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.neonCyan),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppStrings.signUpTitle,
          style: const TextStyle(
            color: AppColors.warmWhite,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: AppColors.deepBlue,
        foregroundColor: AppColors.warmWhite,
        elevation: 0,
      ),
      body: NeonBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),

                // Título principal
                Text(
                  AppStrings.signUpTitle,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: AppColors.neonPink,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 4),

                // Subtítulo
                Text(
                  AppStrings.signUpSubtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.lavender,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                // Campo Nombre
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: AppStrings.nameLabel,
                    hintText: AppStrings.nameHint,
                    border: _inputBorder(AppColors.outline),
                    errorStyle: const TextStyle(color: AppColors.error),
                    focusedBorder: _inputBorder(AppColors.neonPink, width: 1.6),
                  ),
                  onChanged: (_) => _runValidation(_nameController.text),
                ),

                if (_nameError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _nameError!,
                      style: const TextStyle(color: AppColors.error, fontSize: 12),
                    ),
                  ),

                const SizedBox(height: 16),

                // Campo Correo
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: AppStrings.institutionalEmailLabel,
                    hintText: AppStrings.institutionalEmailHint,
                    border: _inputBorder(AppColors.outline),
                    focusedBorder: _inputBorder(AppColors.neonPink, width: 1.6),
                    errorStyle: const TextStyle(color: AppColors.error),
                  ),
                ),

                if (_emailError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _emailError!,
                      style: const TextStyle(color: AppColors.error, fontSize: 12),
                    ),
                  ),

                const SizedBox(height: 16),

                // Campo Contraseña
                TextField(
                  controller: _passwordController,
                  obscureText: !_showPassword,
                  decoration: InputDecoration(
                    labelText: AppStrings.passwordLabel,
                    border: _inputBorder(AppColors.outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showPassword ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _showPassword = !_showPassword;
                        });
                      },
                    ),
                    focusedBorder: _inputBorder(AppColors.neonPink, width: 1.6),
                    errorStyle: const TextStyle(color: AppColors.error),
                  ),
                  onChanged: (_) => _runValidation(_passwordController.text),
                ),

                if (_passwordError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _passwordError!,
                      style: const TextStyle(color: AppColors.error, fontSize: 12),
                    ),
                  ),

                const SizedBox(height: 8),

                // Mostrar requisitos de contraseña
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(AppStrings.minEightChars,
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    Text(AppStrings.minUppercase,
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    Text(AppStrings.minLowercase,
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    Text(AppStrings.minNumber,
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    Text(AppStrings.minSymbol,
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),

                const SizedBox(height: 16),

                // Campo Confirmar contraseña
                TextField(
                  controller: _confirmPasswordController,
                  obscureText: !_showConfirmPassword,
                  decoration: InputDecoration(
                    labelText: AppStrings.confirmPasswordLabel,
                    border: _inputBorder(AppColors.outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showConfirmPassword ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _showConfirmPassword = !_showConfirmPassword;
                        });
                      },
                    ),
                    focusedBorder: _inputBorder(AppColors.neonPink, width: 1.6),
                    errorStyle: const TextStyle(color: AppColors.error),
                  ),
                  onChanged: (_) => _runValidation(_confirmPasswordController.text),
                ),

                if (_confirmPasswordError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _confirmPasswordError!,
                      style: const TextStyle(color: AppColors.error, fontSize: 12),
                    ),
                  ),

                const SizedBox(height: 24),

                // Botón Crear cuenta
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleSignUp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.neonPink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text(AppStrings.signUpButton),
                  ),
                ),

                const SizedBox(height: 16),

                // Enlace para iniciar sesión
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    const Text(
                      AppStrings.alreadyHaveAccountLabel,
                      style: TextStyle(color: AppColors.lavender),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Text(
                        AppStrings.loginLink,
                        style: TextStyle(
                          color: AppColors.neonPink,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}