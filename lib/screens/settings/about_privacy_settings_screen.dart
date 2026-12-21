import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../services/auth_service.dart';
import '../../services/feature_access_service.dart';
import '../../services/measurement_service.dart';
import '../account_screen.dart';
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
  late bool _analyticsOptedOut;

  @override
  void initState() {
    super.initState();
    _analyticsOptedOut = widget.initialAnalyticsOptedOut;
  }

  Future<void> _toggleAnalytics(bool enabled) async {
    final optedOut = !enabled;
    setState(() => _analyticsOptedOut = optedOut);
    widget.onAnalyticsOptOutChanged(optedOut);
    await widget.measurementService.setOptedOut(optedOut);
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
                icon: Icons.analytics_outlined,
                title: 'Help improve Niyata',
                subtitle:
                    'Share basic feature usage to improve the app. Never includes personal info.',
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
                icon: Icons.workspace_premium_outlined,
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
                icon: Icons.account_circle_outlined,
                title: 'Account',
                subtitle: 'Optional sign-in and Plus recovery',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AccountScreen(
                        authService: widget.authService,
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
        ],
      ),
    );
  }
}
