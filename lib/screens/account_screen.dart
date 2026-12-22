import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system/design_system.dart';
import '../services/auth_service.dart';
import '../services/plus_entitlement_service.dart';
import 'email_otp_screen.dart';
import 'settings/legal_screen.dart';

/// Optional account and sign-in screen mirroring the NIYATA Plus inverted
/// hardware-tier card, dark spec sheet, and pinned bottom action bar.
///
/// Ordinary clock and focus timer usage never requires signing in.
class AccountScreen extends StatefulWidget {
  final AuthService? authService;
  final PlusEntitlementService? entitlementService;
  final bool? isPlusActive;

  const AccountScreen({
    super.key,
    this.authService,
    this.entitlementService,
    this.isPlusActive,
  });

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const Color _heroBg = Color(0xFFF0F0EE);
  static const Color _heroInk = Color(0xFF000000);
  static const Color _heroInkMuted = Color(0xB3000000);
  static const Color _heroHairline = Color(0x1F000000);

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
    widget.entitlementService?.addListener(_onEntitlementChanged);
  }

  @override
  void dispose() {
    widget.entitlementService?.removeListener(_onEntitlementChanged);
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

  void _onEntitlementChanged() {
    if (!mounted) return;
    setState(() {});
  }

  bool get _isPlusActive =>
      widget.entitlementService?.isPlusActive ?? widget.isPlusActive ?? false;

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
        icon: NiyataIcons.signOut,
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

  Future<void> _launchDeletionSupportEmail(String accountEmail) async {
    await HapticFeedback.lightImpact();
    final uri = Uri(
      scheme: 'mailto',
      path: LegalConstants.supportEmail,
      queryParameters: {
        'subject': 'Niyata Account Deletion Request',
        'body':
            'Please delete my Niyata account associated with: $accountEmail\n\n(Do not include passwords or payment card details.)',
      },
    );

    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(
        const ClipboardData(text: LegalConstants.supportEmail),
      );
      if (!mounted) return;
      final colors = NiyataColors.of(context);
      final typography = NiyataTypography.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: colors.bgSurface2,
            content: Text(
              'Support email copied: ${LegalConstants.supportEmail}',
              style: typography.bodySecondary.copyWith(
                color: colors.inkPrimary,
              ),
            ),
          ),
        );
    }
  }

  Future<void> _showDeleteAccountInfo() async {
    final email = _authService.currentUser?.email ?? 'your account email';
    await NiyataDialog.show<void>(
      context: context,
      builder: (dialogContext) => NiyataDialog(
        icon: NiyataIcons.delete,
        title: 'Account deletion',
        message:
            'Deleting your account removes your profile and unlinks active installations for $email. '
            'Verified transaction records are retained separately to protect purchase ownership and recovery.\n\n'
            'In-app self-service deletion is not yet available. Email ${LegalConstants.supportEmail} with your account email ($email) to request removal (never share passwords or card details).',
        actions: [
          NiyataButton(
            label: 'Close',
            variant: NiyataButtonVariant.ghost,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          Semantics(
            button: true,
            label: 'Email support at ${LegalConstants.supportEmail}',
            child: NiyataButton(
              label: 'Email Support',
              icon: NiyataIcons.email,
              variant: NiyataButtonVariant.primary,
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _launchDeletionSupportEmail(email);
              },
            ),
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

  Widget _buildHeroCard(BuildContext context, NiyataUser? user) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final isPlus = _isPlusActive;

    final statusLabel = user == null
        ? 'LOCAL · GUEST'
        : (isPlus ? 'PLUS · ACTIVE' : 'FREE · LINKED');

    final displayName = user?.displayName?.trim();
    final hasName = displayName != null && displayName.isNotEmpty;
    final headline = user == null
        ? 'Link Your Account'
        : (hasName
              ? displayName
              : (user.email?.split('@').first ?? 'Signed in'));
    final subtitle = user == null
        ? 'Optional account for Niyata Plus verification and recovery.'
        : (user.email ?? user.id);

    return NiyataCard(
      tone: NiyataCardTone.inverted,
      borderRadius: radii.dialog,
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _heroInk,
                  borderRadius: radii.small,
                ),
                child: Text(
                  'NIYATA ACCOUNT',
                  style: typography.monoBadge.copyWith(color: _heroBg),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: radii.small,
                  border: Border.all(color: _heroHairline),
                ),
                child: Text(
                  statusLabel,
                  style: typography.monoBadge.copyWith(color: _heroInk),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _heroInk, width: 1.0),
                ),
                child: user == null
                    ? const Icon(NiyataIcons.user, size: 22, color: _heroInk)
                    : Text(
                        _initialsFor(user),
                        style: typography.monoMedium.copyWith(
                          color: _heroInk,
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
                      headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.displayLarge.copyWith(
                        fontSize: 22,
                        color: _heroInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: typography.bodySecondary.copyWith(
                        color: _heroInkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Container(height: 1, color: _heroHairline),
          SizedBox(height: spacing.sm),
          Text(
            user == null
                ? 'Clock and focus timer always work offline without signing in.'
                : 'Identity linked for entitlement verification and recovery.',
            style: typography.caption.copyWith(color: _heroInkMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackBanner(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    if (_errorMessage != null) {
      return Padding(
        padding: EdgeInsets.only(top: spacing.md),
        child: NiyataCard(
          strongBorder: true,
          padding: EdgeInsets.all(spacing.sm),
          child: Row(
            children: [
              Icon(NiyataIcons.error, size: 16, color: colors.inkPrimary),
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
      );
    }

    if (_infoMessage != null) {
      return Padding(
        padding: EdgeInsets.only(top: spacing.md),
        child: NiyataCard(
          tone: NiyataCardTone.surface1,
          padding: EdgeInsets.all(spacing.sm),
          child: Row(
            children: [
              Icon(NiyataIcons.checkCircle, size: 16, color: colors.inkPrimary),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(_infoMessage!, style: typography.bodySecondary),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildSpecRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    String? trailingValue,
    bool showCheck = false,
  }) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.bgSurface2,
              borderRadius: BorderRadius.circular(8),
              border: NiyataStrokes.subtle(colors),
            ),
            child: Icon(icon, size: 17, color: colors.inkPrimary),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: typography.cardTitle),
                const SizedBox(height: 2),
                Text(subtitle, style: typography.caption),
              ],
            ),
          ),
          if (trailingValue != null) ...[
            SizedBox(width: spacing.xs),
            Text(
              trailingValue,
              style: typography.monoSmall.copyWith(color: colors.inkSecondary),
            ),
          ] else if (showCheck) ...[
            SizedBox(width: spacing.xs),
            Icon(NiyataIcons.check, size: 16, color: colors.accentSolid),
          ],
        ],
      ),
    );
  }

  Widget _buildSignedOutBody(BuildContext context) {
    final spacing = NiyataSpacing.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeroCard(context, null),
        SizedBox(height: spacing.xl),
        const SectionHeader(
          title: 'Account Capabilities',
          trailing: NiyataBadge(
            label: 'OPTIONAL',
            tone: NiyataBadgeTone.subtle,
          ),
        ),
        NiyataGroup(
          children: [
            _buildSpecRow(
              context,
              icon: NiyataIcons.bookmark,
              title: 'Device-Local Configurations',
              subtitle:
                  'Appearance profiles & focus presets stay on this device (cloud sync not yet supported)',
              trailingValue: 'LOCAL',
            ),
            _buildSpecRow(
              context,
              icon: NiyataIcons.premium,
              title: 'Niyata Plus Recovery',
              subtitle: 'Verify and restore purchases across devices',
              showCheck: true,
            ),
            _buildSpecRow(
              context,
              icon: NiyataIcons.shield,
              title: 'Instant Identity Backup',
              subtitle: 'Passwordless email OTP or Google sign-in',
              showCheck: true,
            ),
          ],
        ),
        _buildFeedbackBanner(context),
      ],
    );
  }

  Widget _buildSignedInBody(BuildContext context, NiyataUser user) {
    final spacing = NiyataSpacing.of(context);
    final isLoading = _authService.isLoading;
    final isPlus = _isPlusActive;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeroCard(context, user),
        SizedBox(height: spacing.xl),
        const SectionHeader(title: 'Account & Entitlement'),
        NiyataGroup(
          children: [
            NiyataListTile(
              icon: NiyataIcons.premium,
              title: 'Plan & Entitlement',
              subtitle: isPlus
                  ? 'Plus features unlocked on this account'
                  : 'Free clock and timer always available',
              trailingValue: isPlus ? 'PLUS' : 'FREE',
            ),
            const NiyataListTile(
              icon: NiyataIcons.bookmark,
              title: 'Saved Profiles & Presets',
              subtitle:
                  'Stored locally on this device (cloud sync not yet supported)',
              trailingValue: 'LOCAL',
            ),
            const NiyataListTile(
              icon: NiyataIcons.restore,
              title: 'Restore Purchases',
              subtitle: 'Entitlement verification linked to account',
              trailingValue: 'LINKED',
            ),
          ],
        ),
        SizedBox(height: spacing.xl),
        const SectionHeader(title: 'Account Management'),
        NiyataGroup(
          children: [
            NiyataListTile(
              icon: NiyataIcons.delete,
              title: 'Request account deletion',
              subtitle: 'Remove profile and unlink installations',
              showChevron: true,
              onTap: isLoading ? null : _showDeleteAccountInfo,
            ),
          ],
        ),
        _buildFeedbackBanner(context),
      ],
    );
  }

  Widget _buildBottomActionBar(BuildContext context, NiyataUser? user) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final isLoading = _authService.isLoading;

    return Container(
      padding: EdgeInsets.fromLTRB(
        spacing.lg,
        spacing.sm,
        spacing.lg,
        spacing.md,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface1,
        border: Border(top: NiyataStrokes.subtleSide(colors)),
      ),
      child: SafeArea(
        top: false,
        child: user == null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NiyataButton(
                    label: 'Continue with Google',
                    leading: const GoogleGIcon(size: 18),
                    isLoading: isLoading,
                    expand: true,
                    borderRadius: radii.pillRadius,
                    onPressed: isLoading ? null : _continueWithGoogle,
                  ),
                  SizedBox(height: spacing.xs),
                  NiyataButton(
                    label: 'Continue with Email',
                    icon: NiyataIcons.email,
                    variant: NiyataButtonVariant.secondary,
                    expand: true,
                    borderRadius: radii.pillRadius,
                    onPressed: isLoading ? null : _continueWithEmail,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    'No ads. Anonymous usage metrics can be turned off in Privacy & Account. Signing in does not alter local clock settings.',
                    textAlign: TextAlign.center,
                    style: typography.caption.copyWith(
                      fontSize: 11,
                      color: colors.inkMuted,
                    ),
                  ),
                ],
              )
            : NiyataButton(
                label: 'Sign out',
                icon: NiyataIcons.signOut,
                variant: NiyataButtonVariant.destructive,
                expand: true,
                borderRadius: radii.pillRadius,
                onPressed: isLoading ? null : _confirmSignOut,
              ),
      ),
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
      bottomNavigationBar: _buildBottomActionBar(context, user),
      body: SafeArea(
        child: ListView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.all(spacing.lg),
          children: [
            if (user == null)
              _buildSignedOutBody(context)
            else
              _buildSignedInBody(context, user),
          ],
        ),
      ),
    );
  }
}
