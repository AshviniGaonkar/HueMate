import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'home.dart';

class LoginRegisterPage extends StatefulWidget {
  const LoginRegisterPage({super.key});

  @override
  State<LoginRegisterPage> createState() => _LoginRegisterPageState();
}

class _LoginRegisterPageState extends State<LoginRegisterPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final LocalAuthentication auth = LocalAuthentication();
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _enableBiometric = false;
  String _errorMessage = '';

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();

    if (email.isEmpty || password.isEmpty || (!_isLogin && name.isEmpty)) {
      setState(() => _errorMessage = 'Please fill all required fields.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final authInstance = FirebaseAuth.instance;

      if (_isLogin) {
        await authInstance.signInWithEmailAndPassword(
            email: email, password: password);
      } else {
        final userCred = await authInstance.createUserWithEmailAndPassword(
            email: email, password: password);

        await userCred.user?.updateDisplayName(name);

        if (_enableBiometric) {
          final isAvailable = await auth.canCheckBiometrics;
          if (isAvailable) {
            final didAuthenticate = await auth.authenticate(
              localizedReason: 'Enable fingerprint login',
              options: const AuthenticationOptions(biometricOnly: true),
            );

            if (didAuthenticate) {
              await secureStorage.write(key: 'email', value: email);
              await secureStorage.write(key: 'password', value: password);

              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('biometric_enabled', true);
            } else {
              setState(() => _errorMessage = 'Fingerprint setup skipped.');
            }
          } else {
            setState(() => _errorMessage = 'Biometric not available.');
          }
        }
      }

      if (context.mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ImageAnalyzer()),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = e.message ?? 'Authentication error');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _authenticateWithFingerprint() async {
    final prefs = await SharedPreferences.getInstance();
    final biometricEnabled = prefs.getBool('biometric_enabled') ?? false;

    if (!biometricEnabled) {
      setState(() => _errorMessage = 'Fingerprint login not set up.');
      return;
    }

    final isAvailable = await auth.canCheckBiometrics;
    if (!isAvailable) {
      setState(() => _errorMessage = 'Biometric authentication not available.');
      return;
    }

    final authenticated = await auth.authenticate(
      localizedReason: 'Login with fingerprint',
      options: const AuthenticationOptions(biometricOnly: true),
    );

    if (authenticated) {
      final email = await secureStorage.read(key: 'email');
      final password = await secureStorage.read(key: 'password');

      if (email != null && password != null) {
        try {
          await FirebaseAuth.instance
              .signInWithEmailAndPassword(email: email, password: password);

          if (context.mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const ImageAnalyzer()),
            );
          }
        } catch (e) {
          setState(() => _errorMessage = 'Login failed. Try again manually.');
        }
      } else {
        setState(() => _errorMessage = 'Stored credentials not found.');
      }
    } else {
      setState(() => _errorMessage = 'Fingerprint authentication failed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = Colors.deepPurple;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/vastraai.png', height: 120),
              const SizedBox(height: 10),
              Text(
                'Discover the Look You’ll Love',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                _isLogin ? 'Welcome Back' : 'Create Your Account',
                style: const TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 30),

              if (!_isLogin)
                Column(
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 15),
                  ],
                ),

              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 15),

              TextField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 15),

              if (!_isLogin)
                Row(
                  children: [
                    Checkbox(
                      value: _enableBiometric,
                      onChanged: (val) {
                        setState(() {
                          _enableBiometric = val ?? false;
                        });
                      },
                    ),
                    const Text('Enable fingerprint login'),
                  ],
                ),

              if (_errorMessage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_errorMessage, style: const TextStyle(color: Colors.red)),
                ),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: themeColor,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: _submit,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                    _isLogin ? 'Login' : 'Register',
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ),

              if (_isLogin)
                TextButton.icon(
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Login with Fingerprint'),
                  onPressed: _authenticateWithFingerprint,
                  style: TextButton.styleFrom(foregroundColor: themeColor),
                ),

              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isLogin = !_isLogin;
                    _errorMessage = '';
                    _enableBiometric = false;
                  });
                },
                child: Text(
                  _isLogin
                      ? "Don't have an account? Register"
                      : "Already have an account? Login",
                  style: TextStyle(color: themeColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
