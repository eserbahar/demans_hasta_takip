import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config/app_colors.dart';
import 'config/auth_errors.dart';
import 'screens/account_status_gate.dart';
import 'screens/password_reset_screen.dart';
import 'screens/sign_up_screen.dart';

const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://YOUR_PROJECT_REF.supabase.co',
);

const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'YOUR_PUBLISHABLE_KEY',
);

const privacyPolicyUrl = 'https://eserbahar.github.io/demans_hasta_takip/privacy.html';

final supabase = Supabase.instance.client;
String supabaseConnectionStatus = 'Kontrol ediliyor...';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  runApp(const Demans1App());
}

class Demans1App extends StatelessWidget {
  const Demans1App({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = GoogleFonts.figtreeTextTheme();
    final displayFont = GoogleFonts.frauncesTextTheme();

    return MaterialApp(
      title: 'Demans Takip',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          surface: Colors.white,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.bodyText,
          elevation: 0,
          titleTextStyle: textTheme.titleLarge?.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: AppColors.bodyText,
          ),
        ),
        textTheme: textTheme.copyWith(
          titleLarge: displayFont.titleLarge,
          titleMedium: displayFont.titleMedium,
          headlineSmall: displayFont.headlineSmall,
          headlineMedium: displayFont.headlineMedium,
        ),
        // White instead of the tinted default, so fields stand out in dialogs.
        dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (supabase.auth.currentSession == null) {
          return const LoginScreen();
        }
        return AccountStatusGate(key: ValueKey(supabase.auth.currentUser?.id));
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _emailError = email.isEmpty ? 'E-posta adresinizi girin.' : null;
      _passwordError = password.isEmpty ? 'Şifrenizi girin.' : null;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = authErrorMessage(error));
      if (error is AuthException && error.code == 'email_not_confirmed') {
        _openSignUp(pendingEmail: email);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openPasswordReset() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PasswordResetScreen(initialEmail: _emailController.text.trim()),
      ),
    );
  }

  void _openSignUp({String? pendingEmail}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SignUpScreen(pendingEmail: pendingEmail)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.health_and_safety, size: 48, color: AppColors.primary),
                  const SizedBox(height: 12),
                  const Text(
                    'Demans Takip',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) {
                      if (_emailError != null) setState(() => _emailError = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'E-posta',
                      errorText: _emailError,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    onSubmitted: (_) => _signIn(),
                    onChanged: (_) {
                      if (_passwordError != null) setState(() => _passwordError = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      errorText: _passwordError,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _signIn,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Giriş Yap'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _isLoading ? null : _openPasswordReset,
                    child: const Text('Şifremi unuttum'),
                  ),
                  TextButton(
                    onPressed: _isLoading ? null : _openSignUp,
                    child: const Text('Hesabınız yok mu? Hesap oluşturun'),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse(privacyPolicyUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Gizlilik Politikası'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
