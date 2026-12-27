import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../services/local_store.dart';
import '../theme.dart';
import '../widgets/flux.dart';

/// Wraps the app shell and asks for the PIN when one is configured.
///
/// A cold start always asks. Coming back from the background only asks again
/// if the app was left for more than [relockAfter], so picking a photo from
/// the gallery does not bounce the user back to the lock screen.
class AppLock extends StatefulWidget {
  final Widget child;
  final Duration relockAfter;

  const AppLock({
    super.key,
    required this.child,
    this.relockAfter = const Duration(seconds: 30),
  });

  @override
  State<AppLock> createState() => _AppLockState();
}

class _AppLockState extends State<AppLock> with WidgetsBindingObserver {
  bool? _locked;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshLock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftAt ??= DateTime.now();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      final leftAt = _leftAt;
      _leftAt = null;
      if (leftAt == null) return;
      if (DateTime.now().difference(leftAt) < widget.relockAfter) return;
      _refreshLock();
    }
  }

  Future<void> _refreshLock() async {
    final hasPin = await LocalStore.hasPin();
    if (!mounted) return;
    setState(() => _locked = hasPin);
  }

  @override
  Widget build(BuildContext context) {
    if (_locked == null) {
      return const Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (_locked == false) return widget.child;

    return LockScreen(onUnlocked: () => setState(() => _locked = false));
  }
}

/// PIN entry screen.
class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  const LockScreen({super.key, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  static const int _maxAttempts = 5;
  static const Duration _lockout = Duration(seconds: 30);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  String? _error;
  int _failed = 0;
  DateTime? _blockedUntil;
  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  int get _lockedSeconds {
    final until = _blockedUntil;
    if (until == null) return 0;
    final remaining = until.difference(DateTime.now()).inSeconds + 1;
    return remaining > 0 ? remaining : 0;
  }

  Future<void> _submit() async {
    if (_checking) return;
    if (_lockedSeconds > 0) return;

    final pin = _controller.text.trim();
    if (pin.length < 4) {
      setState(() => _error = S.t('Enter a PIN of 4 to 8 digits'));
      return;
    }

    setState(() {
      _checking = true;
      _error = null;
    });

    final ok = await LocalStore.verifyPin(pin);
    if (!mounted) return;

    if (ok) {
      HapticFeedback.lightImpact();
      widget.onUnlocked();
      return;
    }

    _failed++;
    _controller.clear();
    setState(() {
      _checking = false;
      if (_failed >= _maxAttempts) {
        _failed = 0;
        _blockedUntil = DateTime.now().add(_lockout);
        _error = S.t('Too many attempts');
        _startCountdown();
      } else {
        _error = S.t('Wrong PIN');
      }
    });
    _focusNode.requestFocus();
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockedSeconds == 0) {
        timer.cancel();
        setState(() => _error = null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _lockedSeconds > 0;

    return Scaffold(
      body: FluxBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: FluxCanvas(
                maxWidth: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppGradients.neon,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.45),
                            blurRadius: 30,
                            spreadRadius: -4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      S.t('Enter your PIN'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      S.t('Money Savers'),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textFaint,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      enabled: !blocked,
                      obscureText: true,
                      obscuringCharacter: '•',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 8,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 22,
                        letterSpacing: 10,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '••••',
                        hintStyle: const TextStyle(
                          color: AppColors.textFaint,
                          letterSpacing: 10,
                          fontSize: 20,
                        ),
                        errorText: _error,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    if (blocked) ...[
                      const SizedBox(height: 4),
                      Text(
                        S.retryIn(_lockedSeconds),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: NeonButton(
                        label: S.t('Unlock'),
                        icon: Icons.lock_open_rounded,
                        loading: _checking,
                        onPressed: blocked ? null : _submit,
                      ),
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
}
