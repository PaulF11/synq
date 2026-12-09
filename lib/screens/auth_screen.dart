import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/synq_state.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final loginEmail = TextEditingController();
  final loginPassword = TextEditingController();
  final registerName = TextEditingController();
  final registerEmail = TextEditingController();
  final registerPassword = TextEditingController();
  final registerProgram = TextEditingController();
  final registerUsername = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    tabs.dispose();
    loginEmail.dispose();
    loginPassword.dispose();
    registerName.dispose();
    registerEmail.dispose();
    registerPassword.dispose();
    registerProgram.dispose();
    registerUsername.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'SYNQ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF5448C8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TabBar(
                      controller: tabs,
                      tabs: const [Tab(text: 'Login'), Tab(text: 'Register')],
                    ),
                    SizedBox(
                      height: 390,
                      child: TabBarView(
                        controller: tabs,
                        children: [_loginForm(), _registerForm()],
                      ),
                    ),
                    if (state.authError != null)
                      Text(
                        state.authError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    if (!kReleaseMode)
                      TextButton(
                        onPressed: () {
                          state.signIn();
                        },
                        child: const Text('Continue in demo mode'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _loginForm() {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          TextField(
            controller: loginEmail,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: loginPassword,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ? null : _login,
            child: Text(busy ? 'Signing in…' : 'Login'),
          ),
          TextButton(
            onPressed: busy ? null : _forgotPassword,
            child: const Text('Forgot password'),
          ),
        ],
      ),
    );
  }

  Widget _registerForm() {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          TextField(controller: registerName, decoration: const InputDecoration(labelText: 'Full name')),
          TextField(controller: registerUsername, decoration: const InputDecoration(labelText: 'Username (optional)')),
          TextField(controller: registerEmail, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: registerPassword, obscureText: true, decoration: const InputDecoration(labelText: 'Password (8+ characters)')),
          TextField(controller: registerProgram, decoration: const InputDecoration(labelText: 'Program (optional)')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : _register,
            child: Text(busy ? 'Creating account…' : 'Create account'),
          ),
        ],
      ),
    );
  }

  Future<void> _login() async {
    setState(() => busy = true);
    await context.read<SynqState>().login(loginEmail.text, loginPassword.text);
    if (mounted) setState(() => busy = false);
  }

  Future<void> _register() async {
    setState(() => busy = true);
    await context.read<SynqState>().register(
      fullName: registerName.text,
      email: registerEmail.text,
      password: registerPassword.text,
      program: registerProgram.text,
      username: registerUsername.text,
    );
    if (mounted) setState(() => busy = false);
  }

  Future<void> _forgotPassword() async {
    if (loginEmail.text.trim().isEmpty) {
      context.read<SynqState>().authError = 'Enter your email first.';
      setState(() {});
      return;
    }
    setState(() => busy = true);
    final result = await context.read<SynqState>().forgotPassword(loginEmail.text.trim());
    if (mounted) setState(() => busy = false);
    if (!mounted || result == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Password reset'),
        content: Text(result),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }
}
