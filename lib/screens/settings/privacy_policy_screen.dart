import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import 'legal_screen.dart';

/// Privacy Policy screen describing Niyata's data practices in plain language.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Privacy Policy')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          const LegalHeaderCard(
            icon: NiyataIcons.shieldCheck,
            title: 'Privacy Policy',
            subtitle: 'Built offline-first with minimal data collection.',
            tagLabel: 'NIYATA LEGAL',
            badgeLabel: 'PRIVACY',
            footer: 'Effective date: ${LegalConstants.lastUpdated}',
          ),
          SizedBox(height: spacing.xl),
          const LegalSection(
            number: '1',
            title: 'Overview',
            content:
                'Niyata is a minimalist digital clock and focus timer. Core clock and timer features work offline without requiring an account. We collect only the limited information needed to support optional sign-in, NIYATA Plus purchases, and opt-out anonymous usage metrics.',
          ),
          const LegalSection(
            number: '2',
            title: 'Information Stored on Your Device',
            content:
                'Your clock and display settings, focus and break durations, saved presets, appearance profiles, alert preferences, and active timer state are stored locally on your device. This information stays on your device unless you choose to clear app data or uninstall Niyata.',
          ),
          const LegalSection(
            number: '3',
            title: 'Anonymous Usage Metrics (Opt-Out)',
            content:
                'To understand active app versions and supported platforms without identifying individuals, Niyata may record a random anonymous identifier alongside your basic device type and app version. No personal information, hardware identifiers, or advertising IDs are collected. You can opt out at any time in Settings → Privacy & Account → Help improve Niyata.',
          ),
          const LegalSection(
            number: '4',
            title: 'Optional Account & Sign-In',
            content:
                'Creating an account is optional and used to link and restore NIYATA Plus access. If you sign in with Google or an email verification code, we process your email address and, when provided, your display name. Niyata does not collect or store passwords.',
          ),
          const LegalSection(
            number: '5',
            title: 'Payments & NIYATA Plus',
            content:
                'Optional NIYATA Plus purchases are processed securely through our payment partner. We do not collect or store your card, bank, or UPI details. We keep only the purchase status, plan details, and verification references needed to activate, maintain, and restore your Plus access.',
          ),
          const LegalSection(
            number: '6',
            title: 'Notifications & Device Controls',
            content:
                'Focus and break timer alerts and ongoing countdown notifications are scheduled and displayed locally on your device. Optional sound, vibration, and keep-screen-awake settings operate solely on your device and can be changed at any time in Settings or your device settings.',
          ),
          const LegalSection(
            number: '7',
            title: 'How We Use Your Information',
            content:
                'Niyata does not show third-party ads and does not sell, rent, or trade your personal information. The limited data described above is used solely to support optional sign-in, verify and restore NIYATA Plus purchases, and maintain app reliability.',
          ),
          const LegalSection(
            number: '8',
            title: 'Data Storage & Security',
            content:
                'Information processed for optional accounts, purchases, and anonymous metrics is transmitted over encrypted connections and protected with access controls designed to restrict account data to its owner.',
          ),
          const LegalSection(
            number: '9',
            title: 'Data Retention & Account Deletion',
            content:
                'Locally stored preferences remain on your device until you clear app data or uninstall the App. If you have an account, you may request account deletion by contacting support with your account email. Deletion removes your account profile; transaction records may be retained separately where needed for purchase recovery, legal, or accounting requirements.',
          ),
          const LegalSection(
            number: '10',
            title: "Children's Privacy",
            content:
                'Niyata is not directed at children under 13, and we do not knowingly collect personal information from children under 13. If you believe a child has provided personal information, please contact us so we can remove it.',
          ),
          const LegalSection(
            number: '11',
            title: 'Changes to This Policy',
            content:
                'We may update this Privacy Policy from time to time to reflect app updates or legal requirements. Changes will be posted here with an updated effective date. Continued use of Niyata after changes are posted constitutes acceptance of the updated policy.',
          ),
          const LegalSection(
            number: '12',
            title: 'Contact',
            contentWidget: LegalContactRow(
              description:
                  'If you have questions about this Privacy Policy or wish to request account deletion, please contact us at:',
              subject: 'Niyata Privacy Policy Inquiry',
            ),
          ),
          SizedBox(height: spacing.lg),
        ],
      ),
    );
  }
}
