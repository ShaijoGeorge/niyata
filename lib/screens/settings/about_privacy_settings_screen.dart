import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../services/auth_service.dart';
import '../../services/feature_access_service.dart';
import '../../services/measurement_service.dart';
import '../account_screen.dart';
import 'developer_cache_screen.dart';
import 'legal_screen.dart';
import 'settings_shared.dart';

/// Sub-screen for usage sharing preferences, NIYATA Plus, and Account.
class AboutPrivacySettingsScreen extends StatefulWidget {
  final MeasurementService measurementService;
  final FeatureAccessService featureAccessService;
  final AuthService? authService;
  final bool initialAnalyticsOptedOut;
  final ValueChanged<bool> onAnalyticsOptOutChanged;

  const AboutPrivacySettingsScreen({
    super.key,
    required this.measurementService,
    required this.featureAccessService,
    this.authService,
    required this.initialAnalyticsOptedOut,
    required this.onAnalyticsOptOutChanged,
  });

  @override
  State<AboutPrivacySettingsScreen> createState() =>
      _AboutPrivacySettingsScreenState();
}

class _AboutPrivacySettingsScreenState
    extends State<AboutPrivacySettingsScreen> {
  static const int _developerTapThreshold = 5;
  late bool _analyticsOptedOut;
  bool _isUpdatingAnalytics = false;
  int _versionTapCount = 0;

  @override
  void initState() {
    super.initState();
    _analyticsOptedOut = widget.initialAnalyticsOptedOut;
  }

  void _handleVersionTap() {
    _versionTapCount += 1;
    if (_versionTapCount < _developerTapThreshold) return;
    _versionTapCount = 0;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DeveloperCacheScreen()),
    );
  }

  Future<void> _toggleAnalytics(bool enabled) async {
    if (_isUpdatingAnalytics) return;
    final optedOut = !enabled;
    _isUpdatingAnalytics = true;
    final saved = await widget.measurementService.setOptedOut(optedOut);
    _isUpdatingAnalytics = false;
    if (!mounted) return;

    if (!saved) {
      final persistedOptedOut = await widget.measurementService.isOptedOut();
      if (!mounted) return;
      setState(() => _analyticsOptedOut = persistedOptedOut);
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not update preference',
        message:
            'Your usage metrics preference could not be saved to device storage. Please try again.',
      );
      return;
    }

    setState(() => _analyticsOptedOut = optedOut);
    widget.onAnalyticsOptOutChanged(optedOut);
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Privacy & Account')),
      body: ListView(
        padding: EdgeInsets.all(spacing.lg),
        children: [
          const SectionHeader(title: 'App Improvement'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.analytics,
                title: 'Help improve Niyata',
                subtitle:
                    'Send anonymous app version and platform metrics. Never includes personal info.',
                trailing: NiyataSwitch(
                  value: !_analyticsOptedOut,
                  onChanged: _toggleAnalytics,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xl),
          const SectionHeader(title: 'Membership & Identity'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.premium,
                title: 'NIYATA Plus',
                subtitle: 'Optional features and entitlement status',
                showChevron: true,
                onTap: () => openPlusOverviewScreen(
                  context,
                  authService: widget.authService,
                  featureAccessService: widget.featureAccessService,
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.userCircle,
                title: 'Account',
                subtitle: 'Optional sign-in and Plus recovery',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AccountScreen(
                        authService: widget.authService,
                        entitlementService:
                            widget.featureAccessService.entitlementService,
                        isPlusActive: widget
                            .featureAccessService
                            .entitlementService
                            .isPlusActive,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          SizedBox(height: spacing.xl),
          const SectionHeader(title: 'Legal'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.document,
                title: 'Legal',
                subtitle: 'Terms of Use and Privacy Policy',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LegalScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          SizedBox(height: spacing.xxl),
          Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleVersionTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.xs,
                ),
                child: Text(
                  'Niyata v${MeasurementService.defaultAppVersion}',
                  style: NiyataTypography.of(
                    context,
                  ).caption.copyWith(color: colors.inkMuted),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
