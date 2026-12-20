import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../services/auth_service.dart';
import '../services/billing_service.dart';
import '../services/feature_access_service.dart';
import '../services/plus_entitlement_service.dart';
import '../widgets/plus_lock_prompt.dart';
import 'account_screen.dart';

/// Dedicated overview screen for NIYATA Plus features and entitlement status.
///
/// Viewing this screen never requires authentication, and signing in never
/// automatically grants Plus access.
class PlusOverviewScreen extends StatefulWidget {
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;
  final BillingService billingService;

  const PlusOverviewScreen({
    super.key,
    this.authService,
    this.featureAccessService,
    this.billingService = const UnconfiguredBillingService(),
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
  }

  @override
  void dispose() {
    _authService.removeListener(_onStateChanged);
    _entitlementService.removeListener(_onStateChanged);
    _featureAccessService.removeListener(_onStateChanged);
    if (_ownsFeatureAccessService) {
      _featureAccessService.dispose();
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
        builder: (_) => AccountScreen(authService: _authService),
      ),
    );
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
        return const _StatusPresentation(
          label: 'Status unknown',
          detail:
              'Plus entitlement has not been verified yet. Try refreshing when online.',
          badge: 'UNKNOWN',
          isActive: false,
          canRefresh: true,
          actionLabel: 'Retry',
        );
      case EntitlementStateKind.signedOut:
      case EntitlementStateKind.loading:
      case EntitlementStateKind.plus:
        return const _StatusPresentation(
          label: 'Status unknown',
          detail:
              'Plus entitlement is not currently verified. Try refreshing when online.',
          badge: 'UNKNOWN',
          isActive: false,
          canRefresh: true,
          actionLabel: 'Retry',
        );
    }
  }

  Widget _buildHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'NIYATA Plus',
          style: TextStyle(
            color: AppTheme.primaryText,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'More control over how you focus and experience time.',
          style: TextStyle(
            color: AppTheme.secondaryText,
            fontSize: 15,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard() {
    final status = _resolveStatus();
    final previewUnlocked =
        !_featureAccessService.enforceGating && !status.isActive;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'ENTITLEMENT STATUS',
                style: TextStyle(
                  color: AppTheme.mutedText,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: status.isActive
                      ? AppTheme.primaryText
                      : AppTheme.background,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: Text(
                  status.badge,
                  style: TextStyle(
                    color: status.isActive
                        ? AppTheme.background
                        : AppTheme.subtleText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (status.isLoading) ...[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primaryText,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  status.label,
                  style: const TextStyle(
                    color: AppTheme.primaryText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (status.canRefresh)
                TextButton(
                  onPressed: _entitlementService.isRefreshing
                      ? null
                      : () => unawaited(_refreshEntitlement()),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryText,
                    minimumSize: const Size(48, 36),
                  ),
                  child: Text(status.actionLabel),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            status.detail,
            style: const TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (previewUnlocked) ...[
            const SizedBox(height: 10),
            const Text(
              'Plus enforcement is currently disabled in this build, so Plus features remain unlocked for preview.',
              style: TextStyle(
                color: AppTheme.mutedText,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFeatureList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'INCLUDED WITH PLUS',
          style: TextStyle(
            color: AppTheme.mutedText,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 10),
        ...PlusFeatureInfo.all.map(
          (info) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.surfaceBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(info.icon, color: AppTheme.secondaryText, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              info.title,
                              style: const TextStyle(
                                color: AppTheme.primaryText,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.background,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppTheme.surfaceBorder),
                            ),
                            child: const Text(
                              'PLUS',
                              style: TextStyle(
                                color: AppTheme.subtleText,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        info.description,
                        style: const TextStyle(
                          color: AppTheme.subtleText,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAccountCard() {
    final user = _authService.currentUser;
    final billingAvailable = widget.billingService.isAvailable;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ACCOUNT',
            style: TextStyle(
              color: AppTheme.mutedText,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            user != null
                ? (user.email ?? user.displayName ?? 'Signed in')
                : 'Not signed in',
            style: const TextStyle(
              color: AppTheme.primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            billingAvailable
                ? 'Signing in does not automatically grant Plus access.'
                : 'Signing in does not automatically grant Plus access. Purchases are not enabled yet.',
            style: const TextStyle(
              color: AppTheme.subtleText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _openAccount,
            icon: const Icon(Icons.account_circle_outlined, size: 20),
            label: Text(user != null ? 'Manage account' : 'Account & sign in'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.primaryText,
              side: const BorderSide(color: AppTheme.surfaceBorder),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFreeNote() {
    return const Text(
      'Clock font, scale, layout, date and seconds visibility, manual focus and break durations, and the Pomodoro timer always remain free and work offline.',
      style: TextStyle(color: AppTheme.mutedText, fontSize: 12, height: 1.45),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.primaryText,
        title: const Text('NIYATA Plus'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildStatusCard(),
            const SizedBox(height: 24),
            _buildFeatureList(),
            const SizedBox(height: 14),
            _buildAccountCard(),
            const SizedBox(height: 16),
            _buildFreeNote(),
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
