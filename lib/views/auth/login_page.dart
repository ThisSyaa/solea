import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../core/app_theme.dart';
import 'register_page.dart';
import '../../core/auth_feedback_dialog.dart';
import '../../core/google_sign_in_button.dart';
import '../../core/themed_logo.dart';
import '../../core/breakpoints.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;

  static const String _shoeImage =
      'https://images.unsplash.com/photo-1542291026-7eec264c27ff'
      '?auto=format&fit=crop&w=1200&q=85';

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateIdentifier(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email atau username tidak boleh kosong';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password tidak boleh kosong';
    }

    if (value.length < 6) {
      return 'Password minimal 6 karakter';
    }

    return null;
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final error = await AuthController.loginWithFirebase(
      email: _identifierController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (error != null) {
      final needsVerification = error.startsWith('EMAIL_BELUM_DIVERIFIKASI:');

      final message = needsVerification
          ? error.replaceFirst('EMAIL_BELUM_DIVERIFIKASI:', '').trim()
          : error;

      await showAuthFeedbackDialog(
        context: context,
        type: needsVerification
            ? AuthFeedbackType.info
            : AuthFeedbackType.error,
        title: needsVerification ? 'Verifikasi email dulu' : 'Login gagal',
        message: message,
        primaryLabel: needsVerification ? 'Cek emailmu' : 'Coba lagi',
      );

      return;
    }
  }

  Future<void> _showForgotPassword() async {
    final email = _identifierController.text.trim();

    if (email.isEmpty) {
      await showAuthFeedbackDialog(
        context: context,
        type: AuthFeedbackType.info,
        title: 'Masukkan email dulu',
        message:
            'Isi email akun SOLEA pada kolom Email, '
            'lalu pilih Forgot password lagi.',
        primaryLabel: 'Oke',
      );
      return;
    }

    final error = await AuthController.sendFirebasePasswordResetEmail(email);

    if (!mounted) return;

    await showAuthFeedbackDialog(
      context: context,
      type: error == null ? AuthFeedbackType.success : AuthFeedbackType.error,
      title: error == null
          ? 'Periksa email kamu'
          : 'Email reset belum terkirim',
      message:
          error ??
          'Jika alamat tersebut terdaftar, ikuti tautan '
              'reset password yang dikirim melalui email.',
      primaryLabel: 'Mengerti',
    );
  }

  void _openRegister() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const RegisterPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pick(const Color(0xFFF7F6F2), const Color(0xFF111412)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= Bp.medium;

            if (isDesktop) {
              return Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: _ShoeVisual(
                      imageUrl: _shoeImage,
                      eyebrow: 'NEW COLLECTION',
                      title: 'Step into\nsomething new.',
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: _LoginForm(
                      formKey: _formKey,
                      identifierController: _identifierController,
                      passwordController: _passwordController,
                      isLoading: _isLoading,
                      obscurePassword: _obscurePassword,
                      rememberMe: _rememberMe,
                      onTogglePassword: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      onRememberChanged: (value) {
                        setState(() {
                          _rememberMe = value;
                        });
                      },
                      onForgotPassword: _showForgotPassword,
                      onLogin: _handleLogin,
                      onRegister: _openRegister,
                      validateIdentifier: _validateIdentifier,
                      validatePassword: _validatePassword,
                    ),
                  ),
                ],
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
              child: Column(
                children: [
                  const _MobileLogo(),
                  const SizedBox(height: 18),
                  _MobileShoeImage(imageUrl: _shoeImage),
                  const SizedBox(height: 26),
                  _LoginForm(
                    showLogo: false,
                    formKey: _formKey,
                    identifierController: _identifierController,
                    passwordController: _passwordController,
                    isLoading: _isLoading,
                    obscurePassword: _obscurePassword,
                    rememberMe: _rememberMe,
                    onTogglePassword: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                    onRememberChanged: (value) {
                      setState(() {
                        _rememberMe = value;
                      });
                    },
                    onForgotPassword: _showForgotPassword,
                    onLogin: _handleLogin,
                    onRegister: _openRegister,
                    validateIdentifier: _validateIdentifier,
                    validatePassword: _validatePassword,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ============================================================
// DESKTOP VISUAL PANEL
// ============================================================

class _ShoeVisual extends StatelessWidget {
  final String imageUrl;
  final String eyebrow;
  final String title;

  const _ShoeVisual({
    required this.imageUrl,
    required this.eyebrow,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(18),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.pick(const Color(0xFFE9E5DD), const Color(0xFF2B312E)),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) {
              return Center(
                child: Icon(
                  Icons.shopping_bag_outlined,
                  size: 80,
                  color: context.pick(const Color(0xFF77736B), const Color(0xFF9CA3A0)),
                ),
              );
            },
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.08),
                  Colors.black.withValues(alpha: 0.55),
                ],
              ),
            ),
          ),
          Positioned(
            top: 20,
            left: 0,
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/solea_logo.png',
                    width: 300,
                    height: 100,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 36,
            right: 36,
            bottom: 38,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 2.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    height: 1.03,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// LOGIN FORM
// ============================================================

class _LoginForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController identifierController;
  final TextEditingController passwordController;
  final bool isLoading;
  final bool obscurePassword;
  final bool rememberMe;
  final bool showLogo;

  final VoidCallback onTogglePassword;
  final ValueChanged<bool> onRememberChanged;
  final VoidCallback onForgotPassword;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  final String? Function(String?) validateIdentifier;
  final String? Function(String?) validatePassword;

  const _LoginForm({
    this.showLogo = true,
    required this.formKey,
    required this.identifierController,
    required this.passwordController,
    required this.isLoading,
    required this.obscurePassword,
    required this.rememberMe,
    required this.onTogglePassword,
    required this.onRememberChanged,
    required this.onForgotPassword,
    required this.onLogin,
    required this.onRegister,
    required this.validateIdentifier,
    required this.validatePassword,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showLogo) ...[
                  const _DesktopMiniLogo(),
                  const SizedBox(height: 20),
                ],
                Text(
                  'Welcome back',
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.2,
                    color: context.pick(const Color(0xFF111111), const Color(0xFFECEFED)),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  'Sign in to continue shopping your favorite sneakers.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: context.pick(const Color(0xFF77736B), const Color(0xFF9CA3A0)),
                  ),
                ),
                const SizedBox(height: 38),
                const _CleanLabel('Email'),
                const SizedBox(height: 9),
                _CleanTextField(
                  controller: identifierController,
                  hintText: 'Masukkan email',
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  validator: validateIdentifier,
                ),
                const SizedBox(height: 23),
                const _CleanLabel('Password'),
                const SizedBox(height: 9),
                _CleanTextField(
                  controller: passwordController,
                  hintText: 'Enter your password',
                  obscureText: obscurePassword,
                  textInputAction: TextInputAction.done,
                  validator: validatePassword,
                  onSubmitted: (_) {
                    if (!isLoading) onLogin();
                  },
                  suffix: IconButton(
                    onPressed: onTogglePassword,
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                    color: context.pick(const Color(0xFF77736B), const Color(0xFF9CA3A0)),
                  ),
                ),
                const SizedBox(height: 11),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: rememberMe,
                            onChanged: (value) {
                              onRememberChanged(value ?? false);
                            },
                            side: BorderSide(color: context.pick(const Color(0xFFBDB8AE), const Color(0xFF4B524F))),
                            activeColor: context.strongInk,
                            checkColor: context.onStrongInk,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Remember me',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.pick(const Color(0xFF66625C), const Color(0xFF9CA3A0)),
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: onForgotPassword,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        foregroundColor: context.strongInk,
                      ),
                      child: const Text(
                        'Forgot password?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : onLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.black,
                      disabledForegroundColor: Colors.white70,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 21,
                            height: 21,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'SIGN IN',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.3,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(child: Divider(color: context.pick(const Color(0xFFE0DDD6), const Color(0xFF2B312E)))),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 15),
                      child: Text(
                        'OR',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.pick(const Color(0xFFA19C93), const Color(0xFF828886)),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: context.pick(const Color(0xFFE0DDD6), const Color(0xFF2B312E)))),
                  ],
                ),
                const SizedBox(height: 22),
                const GoogleSignInButton(),
                const SizedBox(height: 25),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Don't have an account?",
                      style: TextStyle(fontSize: 13, color: context.pick(const Color(0xFF77736B), const Color(0xFF9CA3A0))),
                    ),
                    TextButton(
                      onPressed: isLoading ? null : onRegister,
                      style: TextButton.styleFrom(
                        foregroundColor: context.strongInk,
                        padding: const EdgeInsets.only(left: 5),
                      ),
                      child: const Text(
                        'Sign up',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: context.pick(const Color(0xFFEFEEE9), const Color(0xFF2B312E)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Gunakan email dan password akun SOLEA yang sudah diverifikasi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: context.pick(const Color(0xFF77736B), const Color(0xFF9CA3A0))),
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

// ============================================================
// COMMON WIDGETS
// ============================================================

class _MobileLogo extends StatelessWidget {
  const _MobileLogo();

  @override
  Widget build(BuildContext context) {
    return const _Logo();
  }
}

class _DesktopMiniLogo extends StatelessWidget {
  const _DesktopMiniLogo();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 1),
      child: _Logo(),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return const ThemedLogo(height: 35);
  }
}

class _MobileShoeImage extends StatelessWidget {
  final String imageUrl;

  const _MobileShoeImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 215,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.pick(const Color(0xFFE8E4DC), const Color(0xFF2B312E)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) {
          return Center(
            child: Icon(
              Icons.shopping_bag_outlined,
              size: 70,
              color: context.pick(const Color(0xFF77736B), const Color(0xFF9CA3A0)),
            ),
          );
        },
      ),
    );
  }
}

class _CleanLabel extends StatelessWidget {
  final String text;

  const _CleanLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: context.pick(const Color(0xFF1C1C1C), const Color(0xFFECEFED)),
      ),
    );
  }
}

class _CleanTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final Widget? suffix;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;

  const _CleanTextField({
    required this.controller,
    required this.hintText,
    this.obscureText = false,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      onFieldSubmitted: onSubmitted,
      style: TextStyle(fontSize: 14, color: context.strongInk),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(fontSize: 14, color: context.pick(const Color(0xFFA09B92), const Color(0xFF828886))),
        suffixIcon: suffix,
        filled: true,
        fillColor: context.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.pick(const Color(0xFFD8D4CC), const Color(0xFF2B312E))),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.pick(const Color(0xFFD8D4CC), const Color(0xFF2B312E))),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.strongInk, width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.danger, width: 1.2),
        ),
      ),
    );
  }
}