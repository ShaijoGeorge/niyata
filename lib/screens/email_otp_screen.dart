import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../services/auth_service.dart';

/// Passwordless email OTP sign-in screen (email entry and code verification).
class EmailOtpScreen extends StatefulWidget {
  final AuthService authService;
  final ValueChanged<NiyataUser>? onAuthenticated;
  final Duration resendCooldown;

  const EmailOtpScreen({
    super.key,
    required this.authService,
    this.onAuthenticated,
    this.resendCooldown = const Duration(seconds: 60),
  });

  @override
  State<EmailOtpScreen> createState() => _EmailOtpScreenState();
}

class _EmailOtpScreenState extends State<EmailOtpScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  bool _codeSent = false;
  bool _isSubmitting = false;
  bool _hasCompletedAuth = false;
  String? _errorMessage;
  String? _statusMessage;
  String _submittedEmail = '';

  Timer? _cooldownTimer;
  int _resendSecondsRemaining = 0;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _cooldownTimer?.cancel();
    final totalSeconds = widget.resendCooldown.inSeconds;
    setState(() {
      _resendSecondsRemaining = totalSeconds;
    });
    if (totalSeconds <= 0) return;

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _resendSecondsRemaining = 0;
        });
      } else {
        setState(() {
          _resendSecondsRemaining -= 1;
        });
      }
    });
  }

  Future<void> _sendCode({bool isResend = false}) async {
    if (_isSubmitting || _hasCompletedAuth) return;
    final email = isResend ? _submittedEmail : _emailController.text.trim();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    final result = await widget.authService.sendEmailOtp(email);
    if (!mounted) return;

    if (result.isSuccess) {
      setState(() {
        _isSubmitting = false;
        _codeSent = true;
        _submittedEmail = email.toLowerCase();
        _statusMessage = isResend
            ? 'A new verification code was sent.'
            : 'Check your email for the verification code.';
      });
      _startResendCooldown();
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.message ?? 'Could not send verification code.';
      });
    }
  }

  Future<void> _verifyCode() async {
    if (_isSubmitting || _hasCompletedAuth) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    final result = await widget.authService.verifyEmailOtp(
      email: _submittedEmail,
      token: _codeController.text,
    );
    if (!mounted) return;

    if (result.isSuccess && result.user != null) {
      _hasCompletedAuth = true;
      setState(() {
        _isSubmitting = false;
      });
      if (widget.onAuthenticated != null) {
        widget.onAuthenticated!(result.user!);
      } else {
        Navigator.of(context).pop(result.user);
      }
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.message ?? 'Invalid verification code.';
      });
    }
  }

  void _changeEmail() {
    _cooldownTimer?.cancel();
    _codeController.clear();
    setState(() {
      _codeSent = false;
      _resendSecondsRemaining = 0;
      _errorMessage = null;
      _statusMessage = null;
    });
  }

  String _formatCooldown(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Continue with Email')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(spacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _codeSent ? 'VERIFICATION' : 'PASSWORDLESS SIGN IN',
                    style: typography.sectionLabel,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    _codeSent ? 'Enter verification code' : 'Sign in via email',
                    style: typography.screenTitle,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    _codeSent
                        ? 'We sent a 6-digit one-time code to $_submittedEmail.'
                        : 'We will email you a one-time verification code. No password required.',
                    style: typography.bodySecondary,
                  ),
                  SizedBox(height: spacing.xl),
                  if (!_codeSent)
                    NiyataTextField(
                      controller: _emailController,
                      enabled: !_isSubmitting,
                      label: 'Email address',
                      hintText: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendCode(),
                    )
                  else
                    NiyataOtpField(
                      controller: _codeController,
                      enabled: !_isSubmitting && !_hasCompletedAuth,
                      onChanged: (_) => setState(() {}),
                      onCompleted: (_) => _verifyCode(),
                    ),
                  if (_errorMessage != null) ...[
                    SizedBox(height: spacing.md),
                    NiyataCard(
                      tone: NiyataCardTone.surface1,
                      strongBorder: true,
                      padding: EdgeInsets.all(spacing.sm),
                      child: Row(
                        children: [
                          Icon(
                            NiyataIcons.error,
                            size: 16,
                            color: colors.inkPrimary,
                          ),
                          SizedBox(width: spacing.xs),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: typography.bodySecondary.copyWith(
                                color: colors.inkPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_statusMessage != null) ...[
                    SizedBox(height: spacing.md),
                    Text(_statusMessage!, style: typography.bodySecondary),
                  ],
                  SizedBox(height: spacing.lg),
                  NiyataButton(
                    label: _codeSent ? 'Verify code' : 'Send code',
                    isLoading: _isSubmitting,
                    expand: true,
                    borderRadius: radii.pillRadius,
                    onPressed:
                        (_isSubmitting ||
                            _hasCompletedAuth ||
                            (_codeSent &&
                                _codeController.text.trim().length < 6))
                        ? null
                        : (_codeSent ? _verifyCode : _sendCode),
                  ),
                  if (_codeSent) ...[
                    SizedBox(height: spacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        NiyataButton(
                          label: 'Change email',
                          variant: NiyataButtonVariant.ghost,
                          onPressed: _isSubmitting ? null : _changeEmail,
                        ),
                        if (_resendSecondsRemaining > 0)
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: spacing.md,
                            ),
                            child: Text(
                              'RESEND ${_formatCooldown(_resendSecondsRemaining)}',
                              style: typography.monoSmall.copyWith(
                                color: colors.inkMuted,
                              ),
                            ),
                          )
                        else
                          NiyataButton(
                            label: 'Resend code',
                            variant: NiyataButtonVariant.ghost,
                            onPressed: _isSubmitting
                                ? null
                                : () => _sendCode(isResend: true),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
