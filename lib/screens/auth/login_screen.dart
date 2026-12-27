import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../main.dart';
import '../../theme/gadek_theme.dart';
import '../main_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;

  // 3-attempt lockout state
  int _failedAttempts = 0;
  int _lockoutSeconds = 0;
  Timer? _lockoutTimer;

  bool get _isLockedOut => _lockoutSeconds > 0;

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _startLockout() {
    setState(() {
      _lockoutSeconds = 60;
      _isError = true;
      _statusMessage = 'Too many failed attempts. Try again in 60 seconds.';
    });
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_lockoutSeconds > 1) {
          _lockoutSeconds--;
          _statusMessage =
              'Too many failed attempts. Try again in $_lockoutSeconds seconds.';
        } else {
          _lockoutSeconds = 0;
          _failedAttempts = 0;
          _statusMessage = null;
          timer.cancel();
        }
      });
    });
  }

  void _recordFailedAttempt(String errorMessage) {
    setState(() => _failedAttempts++);
    if (_failedAttempts >= 3) {
      _startLockout();
    } else {
      final remaining = 3 - _failedAttempts;
      setState(() {
        _isError = true;
        _statusMessage =
            '$errorMessage ($remaining attempt${remaining == 1 ? '' : 's'} left)';
      });
    }
  }

  String? _validateStrongPassword(String? value) {
    final password = value ?? '';
    if (_isLogin) {
      return password.length < 6 ? 'Minimum 6 characters' : null;
    }
    if (password.length < 8) {
      return 'Minimum 8 characters required';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Include at least 1 uppercase letter (A-Z)';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Include at least 1 lowercase letter (a-z)';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Include at least 1 number (0-9)';
    }
    if (!RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(password)) {
      return 'Include at least 1 special character (!@#\$...)';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isLogin && _isLockedOut) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final username = _usernameController.text.trim();

    try {
      if (_isLogin) {
        // 1. Authenticate with Supabase Auth
        final res = await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );

        final user = res.user;
        if (user == null) {
          throw const AuthException('Invalid login credentials.');
        }

        // 2. Gateway Check: Is this account verified by Admin?
        final profile = await supabase
            .from('profiles')
            .select('is_verified, role, username')
            .eq('id', user.id)
            .maybeSingle();

        final isVerified = profile?['is_verified'] == true;

        if (!isVerified) {
          await supabase.auth.signOut();
          setState(() {
            _isError = true;
            _statusMessage = 'Operational Node Hold: Account exists but is awaiting administrative confirmation.';
          });
          return;
        }

        // Reset failed attempts on successful login
        _failedAttempts = 0;
        if (!mounted) return;
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => const MainShell()));
      } else {
        // Register new Staff account (unverified by default)
        final res = await supabase.auth.signUp(
          email: email,
          password: password,
        );

        final user = res.user;
        if (user != null) {
          await supabase.from('profiles').insert({
            'id': user.id,
            'username': username.isEmpty ? email.split('@').first : username,
            'role': 'Staff',
            'is_verified': false,
          });
        }

        await supabase.auth.signOut();
        setState(() {
          _isError = false;
          _isLogin = true;
          _statusMessage = 'Registration received! Please request a system administrator to verify your credentials before signing in.';
        });
      }
    } on AuthException catch (e) {
      if (_isLogin) {
        _recordFailedAttempt(e.message);
      } else {
        setState(() {
          _isError = true;
          _statusMessage = e.message;
        });
      }
    } catch (e) {
      setState(() {
        _isError = true;
        _statusMessage = 'Connection error: $e';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GadekTheme.forestDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Image
          Image.asset('assets/images/gadek_bg.jpeg', fit: BoxFit.cover),
          // Dark overlay so the white login card pops cleanly
          Container(color: GadekTheme.forestDark.withValues(alpha: 0.65)),
          // Foreground Login Card
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Card(
                  elevation: 10,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Brand Header
                          Image.asset(
                            'assets/images/logo.png',
                            height: 70,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Mobile POS & Inventory System',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Status Alert Banner
                          if (_statusMessage != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: _isError
                                    ? Colors.amber.shade50
                                    : Colors.blue.shade50,
                                border: Border.all(
                                  color: _isError
                                      ? Colors.amber.shade300
                                      : Colors.blue.shade300,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _statusMessage!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _isError
                                      ? Colors.amber.shade900
                                      : Colors.blue.shade900,
                                ),
                              ),
                            ),

                          // Login / Register Tabs
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() {
                                    _isLogin = true;
                                    if (!_isLockedOut) _statusMessage = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: _isLogin
                                              ? GadekTheme.mossGreen
                                              : Colors.grey.shade200,
                                          width: 2.5,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'Sign In',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: _isLogin
                                            ? GadekTheme.mossGreen
                                            : Colors.grey.shade400,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() {
                                    _isLogin = false;
                                    if (!_isLockedOut) _statusMessage = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: !_isLogin
                                              ? GadekTheme.mossGreen
                                              : Colors.grey.shade200,
                                          width: 2.5,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'Add Account',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: !_isLogin
                                            ? GadekTheme.mossGreen
                                            : Colors.grey.shade400,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Username (Register only)
                          if (!_isLogin) ...[
                            TextFormField(
                              controller: _usernameController,
                              decoration: const InputDecoration(
                                labelText: 'Username',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter a username'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Email
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (v) => (v == null || !v.contains('@'))
                                ? 'Enter a valid email'
                                : null,
                          ),
                          const SizedBox(height: 14),

                          // Password
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              helperText: !_isLogin
                                  ? '8+ chars: A-Z, a-z, 0-9, and symbol'
                                  : null,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            validator: _validateStrongPassword,
                          ),
                          const SizedBox(height: 22),

                          // Submit Button
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed:
                                  (_isLoading || (_isLogin && _isLockedOut))
                                  ? null
                                  : _submit,
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isLogin
                                          ? (_isLockedOut
                                                ? 'LOCKED (${_lockoutSeconds}s)'
                                                : 'VERIFY & SIGN IN')
                                          : 'REGISTER STAFF ACCOUNT',
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
