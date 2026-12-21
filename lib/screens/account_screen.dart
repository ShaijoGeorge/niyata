import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../services/auth_service.dart';
import 'email_otp_screen.dart';

/// Optional account and sign-in screen for managing Niyata identity.
///
/// Ordinary clock and focus timer usage never requires signing in.
class AccountScreen extends StatefulWidget {
  final AuthService? authService;
  final bool? isPlusActive;

  const AccountScreen({super.key, this.authService, this.isPlusActive});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final AuthService _authService;
  late final bool _ownsAuthService;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _ownsAuthService = widget.authService == null;
    _authService = widget.authService ?? AuthService();
    _authService.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _authService.removeListener(_onAuthChanged);
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _continueWithGoogle() async {
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });

    final result = await _authService.signInWithGoogle();
    if (!mounted) return;

    if (result.isSuccess) {
      setState(() {
        _infoMessage = 'Signed in.';
      });
    } else if (!result.isCancelled) {
      setState(() {
        _errorMessage = result.message ?? 'Unable to sign in with Google.';
      });
    }
  }

  Future<void> _continueWithEmail() async {
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });

    final user = await Navigator.of(context).push<NiyataUser?>(
      MaterialPageRoute(
        builder: (_) => EmailOtpScreen(authService: _authService),
      ),
    );
    if (!mounted || user == null) return;

    setState(() {
      _infoMessage = 'Signed in.';
    });
  }

  Future<void> _confirmSignOut() async {
    final shouldSignOut = await NiyataDialog.show<bool>(
      context: context,
      builder: (dialogContext) => NiyataDialog(
        icon: Icons.logout,
        title: 'Sign out?',
        message:
            'You can keep using Niyata clock and timer features without an account.',
        actions: [
          NiyataButton(
            label: 'Cancel',
            variant: NiyataButtonVariant.ghost,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          NiyataButton(
            label: 'Sign out',
            variant: NiyataButtonVariant.primary,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (shouldSignOut != true || !mounted) return;

    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
    await _authService.signOut();
  }

  Future<void> _showDeleteAccountInfo() async {
    final email = _authService.currentUser?.email ?? 'your account email';
    await NiyataDialog.show<void>(
      context: context,
      builder: (dialogContext) => NiyataDialog(
        icon: Icons.delete_outline,
        title: 'Account deletion',
        message:
            'Account deletion removes your profile and unlinks active installations associated with $email.\n\n'
            'To protect purchase ownership and recovery, verified transaction records are handled separately and are not silently discarded.\n\n'
            'Self-service deletion is not yet enabled on the server. Contact support with your account email to request removal.',
        actions: [
          NiyataButton(
            label: 'Close',
            variant: NiyataButtonVariant.primary,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
  }

  String _initialsFor(NiyataUser user) {
    final source = (user.displayName?.trim().isNotEmpty ?? false)
        ? user.displayName!.trim()
        : (user.email ?? user.id).trim();
    if (source.isEmpty) return 'N';
    final parts = source.split(RegExp(r'[\s@._-]+')).where((p) => p.isNotEmpty);
    final list = parts.toList();
    if (list.length >= 2) {
      return '${list[0][0]}${list[1][0]}'.toUpperCase();
    }
    return source[0].toUpperCase();
  }

  Widget _buildSignedOutView(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final isLoading = _authService.isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.bgSurface1,
              border: NiyataStrokes.strong(colors),
            ),
            child: Icon(
              Icons.person_outline,
              size: 28,
              color: colors.inkPrimary,
            ),
          ),
        ),
        SizedBox(height: spacing.lg),
        Text(
          'Optional Niyata Account',
          textAlign: TextAlign.center,
          style: typography.screenTitle,
        ),
        SizedBox(height: spacing.xs),
        Text(
          'Sign in only if you want to manage or restore account-linked Plus access. The clock and focus timer always work without signing in.',
          textAlign: TextAlign.center,
          style: typography.bodySecondary,
        ),
        SizedBox(height: spacing.xl),
        NiyataButton(
          label: 'Continue with Google',
          icon: Icons.login,
          isLoading: isLoading,
          expand: true,
          borderRadius: radii.pillRadius,
          onPressed: isLoading ? null : _continueWithGoogle,
        ),
        SizedBox(height: spacing.sm),
        NiyataButton(
          label: 'Continue with Email',
          icon: Icons.mail_outline,
          variant: NiyataButtonVariant.secondary,
          expand: true,
          borderRadius: radii.pillRadius,
          onPressed: isLoading ? null : _continueWithEmail,
        ),
        if (_errorMessage != null) ...[
          SizedBox(height: spacing.md),
          NiyataCard(
            strongBorder: true,
            padding: EdgeInsets.all(spacing.sm),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: typography.bodySecondary.copyWith(
                color: colors.inkPrimary,
              ),
            ),
          ),
        ],
        if (_infoMessage != null) ...[
          SizedBox(height: spacing.md),
          Text(
            _infoMessage!,
            textAlign: TextAlign.center,
            style: typography.bodySecondary,
          ),
        ],
      ],
    );
  }

  Widget _buildSignedInView(BuildContext context, NiyataUser user) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final isLoading = _authService.isLoading;
    final displayName = user.displayName?.trim();
    final hasName = displayName != null && displayName.isNotEmpty;
    final isPlus = widget.isPlusActive ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        NiyataCard(
          tone: NiyataCardTone.surface1,
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.bgSurface2,
                  border: Border.all(
                    color: colors.accentSolid,
                    width: NiyataStrokes.hairline,
                  ),
                ),
                child: Text(
                  _initialsFor(user),
                  style: typography.monoMedium.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasName ? displayName : 'Signed in',
                      style: typography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email ?? user.id,
                      style: typography.bodySecondary,
                    ),
                  ],
                ),
              ),
              NiyataBadge(
                label: isPlus ? 'NIYATA PLUS' : 'FREE',
                tone: isPlus ? NiyataBadgeTone.solid : NiyataBadgeTone.outlined,
              ),
            ],
          ),
        ),
        SizedBox(height: spacing.lg),
        const SectionHeader(title: 'Identity & Recovery'),
        NiyataGroup(
          children: [
            NiyataListTile(
              icon: Icons.verified_user_outlined,
              title: 'Account Sync',
              subtitle: 'Used for identity and Plus access recovery',
              trailingValue: 'ACTIVE',
            ),
            NiyataListTile(
              icon: Icons.delete_outline,
              title: 'Request account deletion',
              showChevron: true,
              onTap: isLoading ? null : _showDeleteAccountInfo,
            ),
          ],
        ),
        if (_infoMessage != null) ...[
          SizedBox(height: spacing.md),
          Text(_infoMessage!, style: typography.bodySecondary),
        ],
        if (_errorMessage != null) ...[
          SizedBox(height: spacing.md),
          NiyataCard(
            strongBorder: true,
            padding: EdgeInsets.all(spacing.sm),
            child: Text(
              _errorMessage!,
              style: typography.bodySecondary.copyWith(
                color: colors.inkPrimary,
              ),
            ),
          ),
        ],
        SizedBox(height: spacing.xl),
        NiyataButton(
          label: 'Sign out',
          icon: Icons.logout,
          variant: NiyataButtonVariant.destructive,
          expand: true,
          onPressed: isLoading ? null : _confirmSignOut,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);
    final user = _authService.currentUser;

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(spacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: user == null
                  ? _buildSignedOutView(context)
                  : _buildSignedInView(context, user),
            ),
          ),
        ),
      ),
    );
  }
}
