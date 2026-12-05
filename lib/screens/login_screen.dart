// lib/screens/login_screen.dart  — v6 (design system, validation, autofill, Remember Me + Biometric)
// NOTE: The splash screen (_SplashRouter in main.dart) already performs the
// one-and-only auto-login attempt — including the biometric gate — before
// ever navigating here. This screen intentionally does NOT re-run
// tryAutoLogin() itself: doing so would bypass the biometric prompt the
// splash screen just gated behind.
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  // Fix 8: hardcoded to Axion Track server — not user-editable
  static const _serverUrl = 'https://track.axiontrack.com';
  final _emailCtrl  = TextEditingController();
  final _passCtrl   = TextEditingController();
  bool _obscure = true;
  bool _rememberMe = true;
  bool _biometricTried = false;

  late final AnimationController _shakeCtrl;
  late final Animation<double> _shake;
  String? _emailError;
  String? _passError;

  @override
  void initState() {
    super.initState();

    // Shake animation configs
    _shakeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _shake = Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(parent: _shakeCtrl, curve: Curves.elasticIn));

    // Prefill from whatever the splash screen already loaded.
    final state = context.read<AppState>();
    _rememberMe = state.rememberMe;
    if (state.savedEmail != null) _emailCtrl.text = state.savedEmail!;
  }

  @override
  void dispose() {
    _emailCtrl.dispose(); _passCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  Future<void> _handlePostLogin(AppState state) async {
    if (state.shouldPromptBiometricSetup) {
      state.dismissBiometricSetupPrompt();
      if (mounted) {
        final enable = await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: Colors.transparent,
          isDismissible: false,
          enableDrag: false,
          builder: (ctx) => Padding(
            padding: const EdgeInsets.all(16),
            child: GlassCard(
              level: GlassLevel.sheet,
              radius: AppRadius.sheet,
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.electricBlue.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.fingerprint_rounded, color: AppColors.electricBlue, size: AppIconSize.lg),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Enable Biometric Login?',
                          style: AppText.subheading(context)),
                        const SizedBox(height: 4),
                        Text('Unlock Axion Track securely with Face ID or fingerprint on next launch.',
                          style: AppText.secondary(context)),
                      ],
                    )),
                  ]),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.text3Of(context),
                        side: BorderSide(color: AppColors.dividerOf(context)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.small)),
                        minimumSize: const Size(0, AppControl.buttonHeightSm),
                      ),
                      child: const Text('Not Now', style: TextStyle(fontWeight: FontWeight.w600)),
                    )),
                    const SizedBox(width: 12),
                    Expanded(child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(ctx, true),
                      icon: const Icon(Icons.fingerprint_rounded, size: AppIconSize.md),
                      label: const Text('Enable Now'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.electricBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.small)),
                        minimumSize: const Size(0, AppControl.buttonHeightSm),
                      ),
                    )),
                  ]),
                ],
              ),
            ),
          ),
        );

        if (enable == true && mounted) {
          await state.setBiometricEnabled(true);
        }
      }
    }
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim();
    final emailErr = email.isEmpty
        ? 'Enter your email address'
        : (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email) ? null : 'Enter a valid email address');
    final passErr = _passCtrl.text.isEmpty ? 'Enter your password' : null;
    setState(() { _emailError = emailErr; _passError = passErr; });
    if (emailErr != null || passErr != null) {
      _shakeCtrl.forward(from: 0);
      return;
    }
    final state = context.read<AppState>();
    await state.login(
      serverUrl: _serverUrl,
      email:     _emailCtrl.text.trim(),
      password:  _passCtrl.text,
      remember:  _rememberMe,
    );
    if (mounted) {
      if (state.isLoggedIn) {
        // Let the OS password manager offer to save the credentials.
        TextInput.finishAutofillContext();
        await _handlePostLogin(state);
      } else {
        _shakeCtrl.forward(from: 0);
      }
    }
  }

  // Reached here because either there's a saved-but-locked session (the
  // splash screen's biometric prompt was cancelled/failed) or the person
  // manually signed out. Either way, a fresh biometric unlock can resume
  // the still-valid stored token without re-typing the password.
  Future<void> _unlockWithBiometrics() async {
    setState(() => _biometricTried = true);
    final state = context.read<AppState>();
    final ok = await state.authenticateWithBiometrics(reason: 'Unlock Axion Track');
    if (!ok) { setState(() => _biometricTried = false); return; }
    final loggedIn = await state.tryAutoLogin();
    if (!mounted) return;
    if (loggedIn) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      setState(() => _biometricTried = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    // Only offer the biometric shortcut when there's actually a stored
    // session it could unlock. TV has no fingerprint hardware, so it is
    // hidden there regardless of what the platform reports.
    final showBiometricOption =
        state.biometricEnabled && state.biometricAvailable && state.rememberMe && !state.tvMode;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        // Scrollable so it never overflows on small phones, landscape, TV or
        // with large system fonts.
        body: SafeArea(child: LayoutBuilder(builder: (context, c) {
          final isTv = TvPlatform.isTv;
          final compactHeight = c.maxHeight < 640;
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isTv ? 620 : 480),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.lg),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      // ── Brand ──
                      Semantics(
                        label: 'Axion Track',
                        image: true,
                        child: Image.asset('assets/branding/logo.png',
                            width: compactHeight ? 96 : 128, fit: BoxFit.contain,
                            excludeFromSemantics: true),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text('Axion Track', style: AppText.numberXl(context)),
                      const SizedBox(height: AppSpacing.xs),
                      Text('Sign in to your fleet account',
                          textAlign: TextAlign.center, style: AppText.secondary(context)),

                      if (showBiometricOption) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Unlock with biometrics',
                          icon: Icons.fingerprint_rounded,
                          kind: AppButtonKind.secondary,
                          loading: _biometricTried,
                          onPressed: _unlockWithBiometrics,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),

                      // ── Form ──
                      AnimatedBuilder(
                        animation: _shake,
                        builder: (_, child) {
                          final offset = sin(_shake.value * pi * 5) * 8;
                          return Transform.translate(offset: Offset(offset, 0), child: child);
                        },
                        child: GlassCard(
                          level: GlassLevel.sheet,
                          radius: AppRadius.cardLg,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: AutofillGroup(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              if (state.error != null)
                                Container(
                                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.criticalRed.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(AppRadius.small),
                                    border: Border.all(color: AppColors.criticalRed.withValues(alpha: 0.35)),
                                  ),
                                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    const Icon(Icons.error_outline_rounded, color: AppColors.criticalRed, size: AppIconSize.md),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(state.error!,
                                        style: TextStyle(fontSize: AppType.secondary, height: 1.35,
                                            color: AppColors.readable(context, AppColors.criticalRed),
                                            fontWeight: FontWeight.w600))),
                                  ]),
                                ),

                              _label(context, 'Email address'),
                              TvTextField(
                                controller: _emailCtrl,
                                label: 'Email address',
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username, AutofillHints.email],
                                onChanged: (_) { if (_emailError != null) setState(() => _emailError = null); },
                                style: TextStyle(fontSize: AppType.body, color: AppColors.text1Of(context)),
                                decoration: InputDecoration(
                                  hintText: 'name@company.com',
                                  prefixIcon: Icon(Icons.email_outlined, color: AppColors.text3Of(context), size: AppIconSize.md),
                                  errorText: _emailError,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),

                              _label(context, 'Password'),
                              TvTextField(
                                controller: _passCtrl,
                                label: 'Password',
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onSubmitted: (_) => _login(),
                                onChanged: (_) { if (_passError != null) setState(() => _passError = null); },
                                style: TextStyle(fontSize: AppType.body, color: AppColors.text1Of(context)),
                                decoration: InputDecoration(
                                  hintText: 'Password',
                                  prefixIcon: Icon(Icons.lock_outline_rounded, color: AppColors.text3Of(context), size: AppIconSize.md),
                                  errorText: _passError,
                                  suffixIcon: IconButton(
                                    tooltip: _obscure ? 'Show password' : 'Hide password',
                                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                        color: AppColors.text3Of(context), size: AppIconSize.md),
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),

                              Row(children: [
                                Flexible(
                                  child: Semantics(
                                    checked: _rememberMe,
                                    label: 'Remember me',
                                    button: true,
                                    excludeSemantics: true,
                                    child: TvFocusable(
                                      ringRadius: AppRadius.pill,
                                      onActivate: () => setState(() => _rememberMe = !_rememberMe),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(minHeight: kMinTapTarget),
                                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                                          AnimatedContainer(
                                            duration: AppMotion.fast,
                                            width: 22, height: 22,
                                            decoration: BoxDecoration(
                                              color: _rememberMe ? AppColors.electricBlue : Colors.transparent,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: _rememberMe ? AppColors.electricBlue : AppColors.text4Of(context),
                                                width: 1.5),
                                            ),
                                            child: _rememberMe
                                                ? const Icon(Icons.check_rounded, size: AppIconSize.sm, color: Colors.white)
                                                : null,
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(child: Text('Remember me',
                                              style: TextStyle(fontSize: AppType.secondary, color: AppColors.text2Of(context), fontWeight: FontWeight.w500))),
                                        ]),
                                      ),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  // No self-service reset exists on the backend, so
                                  // point the person at the real path.
                                  onPressed: () => showDialog(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Forgot your password?'),
                                      content: const Text(
                                        'Password resets are handled by your fleet '
                                        'administrator. Contact them to have your Axion '
                                        'Track account password reset.',
                                      ),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got it')),
                                      ],
                                    ),
                                  ),
                                  child: const Text('Forgot password?'),
                                ),
                              ]),
                              const SizedBox(height: AppSpacing.md),

                              AppButton(
                                label: 'Sign in',
                                loading: state.isLoading,
                                onPressed: _login,
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          );
        })),
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: AppText.caption(context).copyWith(fontWeight: FontWeight.w600, color: AppColors.text2Of(context)))));
}
