import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../services/auth_service.dart';
import '../services/billing_service.dart';
import '../services/feature_access_service.dart';
import '../services/plus_entitlement_service.dart';
import '../services/razorpay_billing_service.dart';
import '../widgets/plus_lock_prompt.dart';
import 'account_screen.dart';

/// Dedicated overview screen for NIYATA Plus features and entitlement status.
///
/// Viewing this screen never requires authentication, and signing in never
/// automatically grants Plus access.
class PlusOverviewScreen extends StatefulWidget {
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;
  final BillingService? billingService;

  const PlusOverviewScreen({
    super.key,
    this.authService,
    this.featureAccessService,
    this.billingService,
  });

  @override
  State<PlusOverviewScreen> createState() => _PlusOverviewScreenState();
}

class _PlusOverviewScreenState extends State<PlusOverviewScreen> {
  late final AuthService _authService;
  late final bool _ownsAuthService;
  late final FeatureAccessService _featureAccessService;
  late final bool _ownsFeatureAccessService;
  PlusEntitlementService? _ownedEntitlementService;
  late final BillingService _billingService;
  late final bool _ownsBillingService;

  bool _isPurchasing = false;
  String? _selectedPlanCode;
  BillingLifecyclePhase? _lifecyclePhase;
  BillingResult? _billingResult;

  PlusEntitlementService get _entitlementService =>
      _featureAccessService.entitlementService;

  @override
  void initState() {
    super.initState();
    _ownsAuthService = widget.authService == null;
    _authService = widget.authService ?? AuthService();

    if (widget.featureAccessService != null) {
      _featureAccessService = widget.featureAccessService!;
      _ownsFeatureAccessService = false;
    } else {
      final entitlement = PlusEntitlementService();
      _ownedEntitlementService = entitlement;
      _featureAccessService = FeatureAccessService(
        entitlementService: entitlement,
      );
      _ownsFeatureAccessService = true;
    }

    _authService.addListener(_onStateChanged);
    _entitlementService.addListener(_onStateChanged);
    _featureAccessService.addListener(_onStateChanged);

    if (widget.billingService != null) {
      _billingService = widget.billingService!;
      _ownsBillingService = false;
    } else {
      _billingService = RazorpayBillingService(
        authService: _authService,
        entitlementService: _entitlementService,
      );
      _ownsBillingService = true;
    }

    _selectedPlanCode = PlusPlanOption.lifetimeCode;
  }

  @override
  void dispose() {
    _authService.removeListener(_onStateChanged);
    _entitlementService.removeListener(_onStateChanged);
    _featureAccessService.removeListener(_onStateChanged);
    if (_ownsFeatureAccessService) {
      _featureAccessService.dispose();
    }
    if (_ownsBillingService) {
      _billingService.dispose();
    }
    _ownedEntitlementService?.dispose();
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _refreshEntitlement() async {
    final userId = _authService.currentUser?.id;
    if (userId == null || userId.isEmpty || _entitlementService.isRefreshing) {
      return;
    }
    await _entitlementService.refresh(userId: userId);
  }

  void _openAccount() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountScreen(
          authService: _authService,
          entitlementService: _entitlementService,
          isPlusActive: _entitlementService.isPlusActive,
        ),
      ),
    );
  }

  Future<void> _handlePlanSelection(PlusPlanOption plan) async {
    if (_isPurchasing) return;

    setState(() {
      _selectedPlanCode = plan.planCode;
      _billingResult = null;
    });

    if (_authService.currentUser == null) {
      final proceedToSignIn = await NiyataDialog.show<bool>(
        context: context,
        builder: (ctx) => NiyataDialog(
          icon: NiyataIcons.userCircle,
          title: 'Sign in required',
          message:
              'Sign in to associate ${plan.title} with your Niyata account so your purchase can be verified and restored.',
          actions: [
            NiyataButton(
              label: 'Cancel',
              variant: NiyataButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            NiyataButton(
              label: 'Continue to sign in',
              variant: NiyataButtonVariant.primary,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );
      if (proceedToSignIn != true || !mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AccountScreen(
            authService: _authService,
            entitlementService: _entitlementService,
            isPlusActive: _entitlementService.isPlusActive,
          ),
        ),
      );
      if (!mounted) return;
      setState(() {});
      return;
    }

    setState(() {
      _isPurchasing = true;
      _lifecyclePhase = BillingLifecyclePhase.initializingOrder;
    });

    try {
      final result = await _billingService.startPurchase(
        planCode: plan.planCode,
        onPhaseChanged: (phase) {
          if (!mounted) return;
          setState(() {
            _lifecyclePhase = phase;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isPurchasing = false;
        _lifecyclePhase = null;
        _billingResult = result;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPurchasing = false;
        _lifecyclePhase = null;
        _billingResult = const BillingResult(
          outcome: BillingOutcome.failed,
          message: 'Unable to complete purchase. Please try again.',
        );
      });
    }
  }

  String _activePlanTitle() {
    for (final plan in PlusPlanOption.all) {
      if (plan.planCode == _selectedPlanCode) return plan.title;
    }
    return 'NIYATA Plus';
  }

  String _phaseLabel(BillingLifecyclePhase phase) {
    return switch (phase) {
      BillingLifecyclePhase.initializingOrder => 'Initializing order...',
      BillingLifecyclePhase.openingCheckout => 'Opening Razorpay checkout...',
      BillingLifecyclePhase.processingPayment => 'Completing payment...',
      BillingLifecyclePhase.verifyingPayment =>
        'Verifying payment with server...',
    };
  }

  _StatusPresentation _resolveStatus() {
    final user = _authService.currentUser;
    final snapshot = _entitlementService.snapshot;
    final isRefreshing = _entitlementService.isRefreshing;
    final isPlusActive = _entitlementService.isPlusActive;

    if (user == null) {
      return const _StatusPresentation(
        label: 'Signed out',
        detail:
            'Sign in only if you want to manage or restore account-linked Plus access.',
        badge: 'FREE CLOCK',
        isActive: false,
        canRefresh: false,
      );
    }

    if (isRefreshing || snapshot.state == EntitlementStateKind.loading) {
      return const _StatusPresentation(
        label: 'Checking status',
        detail: 'Verifying your Plus entitlement with the server.',
        badge: 'LOADING',
        isActive: false,
        isLoading: true,
        canRefresh: false,
      );
    }

    if (isPlusActive) {
      final isCached = snapshot.source == EntitlementSource.cache;
      final expiry = snapshot.expiresAt;
      final expiryText = expiry != null
          ? 'Expires ${DateFormat.yMMMd().format(expiry.toLocal())}.'
          : null;
      final detail = isCached
          ? 'Using a valid offline cached entitlement. Reconnect to refresh verification.'
          : (expiryText ?? 'Verified online with your Niyata account.');
      final subDetail = isCached && expiryText != null ? expiryText : null;
      return _StatusPresentation(
        label: 'Plus active',
        detail: subDetail != null ? '$detail $subDetail' : detail,
        badge: isCached ? 'CACHED OFFLINE' : 'VERIFIED',
        isActive: true,
        canRefresh: true,
      );
    }

    switch (snapshot.state) {
      case EntitlementStateKind.free:
        if (snapshot.status == EntitlementStatus.expired) {
          return const _StatusPresentation(
            label: 'Plus expired',
            detail:
                'Plus access is no longer active. Your saved presets and appearance profiles are preserved.',
            badge: 'EXPIRED',
            isActive: false,
            canRefresh: true,
          );
        }
        if (snapshot.status == EntitlementStatus.revoked) {
          return const _StatusPresentation(
            label: 'Plus inactive',
            detail:
                'Plus access is no longer active for this account. Your saved presets and appearance profiles are preserved.',
            badge: 'REVOKED',
            isActive: false,
            canRefresh: true,
          );
        }
        return const _StatusPresentation(
          label: 'Free',
          detail:
              'Your account does not currently have an active Plus entitlement.',
          badge: 'FREE',
          isActive: false,
          canRefresh: true,
        );
      case EntitlementStateKind.error:
        return const _StatusPresentation(
          label: 'Unable to verify',
          detail:
              'Could not verify Plus status right now. You can retry when connected.',
          badge: 'UNAVAILABLE',
          isActive: false,
          canRefresh: true,
          actionLabel: 'Retry',
        );
      case EntitlementStateKind.unknown:
      case EntitlementStateKind.signedOut:
      case EntitlementStateKind.loading:
      case EntitlementStateKind.plus:
        return const _StatusPresentation(
          label: 'Status unknown',
          detail:
              'Plus entitlement has not been verified yet. Try refreshing when online.',
          badge: 'UNKNOWN',
          isActive: false,
          canRefresh: true,
          actionLabel: 'Retry',
        );
    }
  }

  PlusPlanOption _activeSelectedPlan() {
    return PlusPlanOption.all.firstWhere(
      (p) => p.planCode == _selectedPlanCode,
      orElse: () => PlusPlanOption.all.last,
    );
  }

  String _buttonLabelForPlan(PlusPlanOption plan, bool isYearlyActive) {
    final isCurrentYearly =
        isYearlyActive && plan.planCode == PlusPlanOption.yearlyCode;
    if (isCurrentYearly) return 'Extend 12 months';
    if (plan.planCode == PlusPlanOption.lifetimeCode &&
        _entitlementService.isPlusActive) {
      return 'Upgrade to Lifetime';
    }
    return 'Continue with ${plan.priceLabel}';
  }

  Widget _buildHeroCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final status = _resolveStatus();
    final previewUnlocked =
        !_featureAccessService.enforceGating && !status.isActive;

    const heroBg = Color(0xFFF5F5F5);
    const heroInk = Color(0xFF000000);
    const heroInkMuted = Color(0xB3000000);
    const heroHairline = Color(0x1F000000);

    return Container(
      padding: EdgeInsets.all(spacing.lg),
      decoration: BoxDecoration(color: heroBg, borderRadius: radii.dialog),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: heroInk,
                  borderRadius: radii.small,
                ),
                child: Text(
                  'NIYATA PLUS',
                  style: typography.monoBadge.copyWith(color: heroBg),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: radii.small,
                  border: Border.all(color: heroHairline),
                ),
                child: Text(
                  status.badge,
                  style: typography.monoBadge.copyWith(color: heroInk),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Text(
            'Precision Instrument Tier',
            style: typography.displayLarge.copyWith(
              fontSize: 26,
              color: heroInk,
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            'More control over how you focus and experience time.',
            style: typography.bodySecondary.copyWith(color: heroInkMuted),
          ),
          SizedBox(height: spacing.md),
          Container(height: 1, color: heroHairline),
          SizedBox(height: spacing.md),
          Row(
            children: [
              if (status.isLoading) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: heroInk,
                  ),
                ),
                SizedBox(width: spacing.xs),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.label,
                      style: typography.cardTitle.copyWith(color: heroInk),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status.detail,
                      style: typography.caption.copyWith(color: heroInkMuted),
                    ),
                  ],
                ),
              ),
              if (status.canRefresh)
                NiyataButton(
                  label: status.actionLabel,
                  variant: NiyataButtonVariant.ghost,
                  onPressed: _entitlementService.isRefreshing
                      ? null
                      : () => unawaited(_refreshEntitlement()),
                ),
            ],
          ),
          if (previewUnlocked) ...[
            SizedBox(height: spacing.sm),
            Text(
              'Plus enforcement is currently disabled in this build, so Plus features remain unlocked for preview.',
              style: typography.caption.copyWith(
                color: colors.inkMuted == heroInkMuted
                    ? heroInkMuted
                    : heroInkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlansSection(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final snapshot = _entitlementService.snapshot;
    final isLifetimeActive =
        _entitlementService.isPlusActive &&
        snapshot.planCode == PlusPlanOption.lifetimeCode;
    final isYearlyActive =
        _entitlementService.isPlusActive &&
        snapshot.planCode == PlusPlanOption.yearlyCode;
    final billingAvailable = _billingService.isAvailable;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Plans'),
        if (isLifetimeActive)
          NiyataCard(
            child: Text(
              'You already have permanent NIYATA Plus Lifetime access. No further purchase is needed.',
              style: typography.bodySecondary,
            ),
          )
        else ...[
          for (final plan in PlusPlanOption.all) ...[
            Builder(
              builder: (context) {
                final isSelected = _selectedPlanCode == plan.planCode;
                final isCurrentYearly =
                    isYearlyActive &&
                    plan.planCode == PlusPlanOption.yearlyCode;
                final buttonLabel = _buttonLabelForPlan(plan, isYearlyActive);

                return NiyataCard(
                  tone: NiyataCardTone.surface1,
                  strongBorder: isSelected,
                  onTap: _isPurchasing
                      ? null
                      : () => setState(() => _selectedPlanCode = plan.planCode),
                  child: Container(
                    decoration: isSelected
                        ? BoxDecoration(borderRadius: radii.small)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Text(plan.title, style: typography.cardTitle),
                                  if (isCurrentYearly) ...[
                                    SizedBox(width: spacing.xs),
                                    const NiyataBadge(
                                      label: 'CURRENT',
                                      tone: NiyataBadgeTone.outlined,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Text(
                              plan.priceLabel,
                              style: typography.monoLarge.copyWith(
                                fontSize: 22,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(plan.periodLabel, style: typography.monoSmall),
                          ],
                        ),
                        SizedBox(height: spacing.xs),
                        Text(plan.summary, style: typography.bodySecondary),
                        const SizedBox(height: 2),
                        Text(plan.renewalNote, style: typography.caption),
                        SizedBox(height: spacing.md),
                        NiyataButton(
                          label: billingAvailable
                              ? buttonLabel
                              : 'Unavailable offline',
                          variant: isSelected
                              ? NiyataButtonVariant.primary
                              : NiyataButtonVariant.secondary,
                          isLoading: _isPurchasing && isSelected,
                          expand: true,
                          borderRadius: radii.pillRadius,
                          onPressed: _isPurchasing || !billingAvailable
                              ? null
                              : () => _handlePlanSelection(plan),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            SizedBox(height: spacing.sm),
          ],
          if (_isPurchasing && _lifecyclePhase != null)
            Padding(
              padding: EdgeInsets.only(top: spacing.xs, bottom: spacing.xs),
              child: Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.accentSolid,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      '${_activePlanTitle()} · ${_phaseLabel(_lifecyclePhase!)}',
                      style: typography.monoSmall,
                    ),
                  ),
                ],
              ),
            ),
          if (_billingResult != null)
            _buildBillingFeedbackCard(context, _billingResult!),
        ],
      ],
    );
  }

  Widget _buildBillingFeedbackCard(BuildContext context, BillingResult result) {
    final spacing = NiyataSpacing.of(context);
    final typography = NiyataTypography.of(context);
    final showRefresh =
        result.outcome == BillingOutcome.pendingVerification ||
        result.outcome == BillingOutcome.cancelled ||
        result.outcome == BillingOutcome.failed;

    return Padding(
      padding: EdgeInsets.only(top: spacing.xs),
      child: NiyataCard(
        strongBorder: true,
        padding: EdgeInsets.all(spacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Text(result.message, style: typography.bodySecondary),
            ),
            if (showRefresh && _authService.currentUser != null)
              NiyataButton(
                label: 'Refresh',
                variant: NiyataButtonVariant.ghost,
                onPressed: _entitlementService.isRefreshing
                    ? null
                    : _refreshEntitlement,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecSheet(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Specification Matrix',
          trailing: NiyataBadge(
            label: 'FREE VS PLUS',
            tone: NiyataBadgeTone.subtle,
          ),
        ),
        NiyataGroup(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text('CAPABILITY', style: typography.sectionLabel),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      'FREE',
                      textAlign: TextAlign.center,
                      style: typography.monoBadge.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      'PLUS',
                      textAlign: TextAlign.center,
                      style: typography.monoBadge.copyWith(
                        color: colors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _specRow(
              context,
              title: 'Core Clock & Pomodoro Timer',
              subtitle:
                  'Inter clock & app fonts, Classic layout, standard date, seconds, 100% scale, offline focus & break',
              inFree: true,
            ),
            for (final info in PlusFeatureInfo.all)
              _specRow(
                context,
                title: info.title,
                subtitle: info.description,
                inFree: false,
              ),
          ],
        ),
      ],
    );
  }

  Widget _specRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool inFree,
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
          SizedBox(
            width: 48,
            child: Center(
              child: inFree
                  ? Icon(NiyataIcons.check, size: 16, color: colors.inkPrimary)
                  : Text('—', style: typography.monoSmall),
            ),
          ),
          SizedBox(
            width: 48,
            child: Center(
              child: Icon(
                NiyataIcons.check,
                size: 16,
                color: colors.accentSolid,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlannedFeatureList(BuildContext context) {
    final spacing = NiyataSpacing.of(context);
    final typography = NiyataTypography.of(context);
    const plannedItems = <(String, String)>[
      (
        'Automatic focus & break cycles',
        'Automatically transition between focus and break sessions.',
      ),
      (
        'Configurable long breaks',
        'Set custom long-break intervals and durations.',
      ),
      ('Focus session history', 'Review completed focus sessions over time.'),
      (
        'Daily & weekly focus statistics',
        'Track focus trends across days and weeks.',
      ),
      ('Total focus time', 'View total accumulated focus time.'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Planned for Plus (Coming Later)'),
        NiyataGroup(
          children: [
            for (final item in plannedItems)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.$1, style: typography.cardTitle),
                          const SizedBox(height: 2),
                          Text(item.$2, style: typography.caption),
                        ],
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    const NiyataBadge(
                      label: 'PLANNED',
                      tone: NiyataBadgeTone.subtle,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildAccountSection(BuildContext context) {
    final user = _authService.currentUser;
    final billingAvailable = _billingService.isAvailable;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Account'),
        NiyataGroup(
          children: [
            NiyataListTile(
              icon: NiyataIcons.userCircle,
              title: user != null
                  ? (user.email ?? user.displayName ?? 'Signed in')
                  : 'Not signed in',
              subtitle: billingAvailable
                  ? 'Signing in does not automatically grant Plus access.'
                  : 'Signing in does not automatically grant Plus access. Purchases are not enabled yet.',
            ),
            NiyataListTile(
              icon: NiyataIcons.userGear,
              title: user != null ? 'Manage account' : 'Account & sign in',
              showChevron: true,
              onTap: _openAccount,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPinnedBottomBar(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final snapshot = _entitlementService.snapshot;
    final isLifetimeActive =
        _entitlementService.isPlusActive &&
        snapshot.planCode == PlusPlanOption.lifetimeCode;
    if (isLifetimeActive) return const SizedBox.shrink();

    final plan = _activeSelectedPlan();
    final billingAvailable = _billingService.isAvailable;
    final label = billingAvailable
        ? 'Pay ${plan.priceLabel}'
        : 'Unavailable offline';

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
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.title.toUpperCase(), style: typography.sectionLabel),
                Text(
                  '${plan.priceLabel} ${plan.periodLabel}',
                  style: typography.monoMedium,
                ),
              ],
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: NiyataButton(
                label: label,
                isLoading: _isPurchasing,
                expand: true,
                borderRadius: radii.pillRadius,
                onPressed: _isPurchasing || !billingAvailable
                    ? null
                    : () => _handlePlanSelection(plan),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('NIYATA Plus')),
      bottomNavigationBar: _buildPinnedBottomBar(context),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(spacing.lg),
          children: [
            _buildHeroCard(context),
            SizedBox(height: spacing.xl),
            _buildPlansSection(context),
            SizedBox(height: spacing.xl),
            _buildSpecSheet(context),
            SizedBox(height: spacing.xl),
            _buildPlannedFeatureList(context),
            SizedBox(height: spacing.xl),
            _buildAccountSection(context),
            SizedBox(height: spacing.lg),
            Text(
              'Included free and offline: Inter clock font, app fonts, Classic layout, standard date format, seconds toggle, 100% scale, and manual focus & break durations. Plus unlocks additional clock fonts, layouts, date formats, milliseconds, custom scale (60%–150%), hiding the wordmark, and saved presets/profiles.',
              style: typography.caption,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPresentation {
  final String label;
  final String detail;
  final String badge;
  final bool isActive;
  final bool isLoading;
  final bool canRefresh;
  final String actionLabel;

  const _StatusPresentation({
    required this.label,
    required this.detail,
    required this.badge,
    required this.isActive,
    this.isLoading = false,
    this.canRefresh = false,
    this.actionLabel = 'Refresh',
  });
}
