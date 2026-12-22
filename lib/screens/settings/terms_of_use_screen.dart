import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import 'legal_screen.dart';

/// Terms of Use screen tailored to Niyata's features, accounts, and Plus plans.
class TermsOfUseScreen extends StatelessWidget {
  const TermsOfUseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Terms of Use')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          const LegalHeaderCard(
            icon: NiyataIcons.document,
            title: 'Terms of Use',
            subtitle: 'By using Niyata, you agree to these terms.',
            tagLabel: 'NIYATA LEGAL',
            badgeLabel: 'TERMS',
            footer: 'Effective date: ${LegalConstants.lastUpdated}',
          ),
          SizedBox(height: spacing.xl),
          const LegalSection(
            number: '1',
            title: 'Acceptance of Terms',
            content:
                'By downloading, installing, or using Niyata ("the App"), you agree to be bound by these Terms of Use. If you do not agree to these terms, please do not use the App.',
          ),
          const LegalSection(
            number: '2',
            title: 'Description of Service',
            content:
                'Niyata is a minimalist digital clock and focus timer designed for steady, distraction-free focus. Core clock and timer features are free to use offline without creating an account. Optional account sign-in and paid NIYATA Plus upgrades unlock additional customization and recovery features.',
          ),
          const LegalSection(
            number: '3',
            title: 'Use of the App',
            content:
                'You may use Niyata for personal or everyday productivity purposes in accordance with applicable laws. You agree not to misuse, disrupt, reverse-engineer, or attempt to gain unauthorized access to the App or its related services.',
          ),
          const LegalSection(
            number: '4',
            title: 'Optional User Accounts',
            content:
                'Signing in is optional and is required only to link, verify, or restore NIYATA Plus purchases across devices. You are responsible for maintaining access to the email account you use to sign in and for notifying us of any unauthorized access.',
          ),
          const LegalSection(
            number: '5',
            title: 'NIYATA Plus & Payments',
            content:
                'NIYATA Plus is offered as optional one-time payments: Yearly (12 months of access, manual renewal with no auto-debit) and Lifetime (ongoing access for the supported lifetime of the App). Payments are processed securely through our payment partner and verified before Plus access is activated. Refunds, failed charges, or duplicate payment inquiries are reviewed individually when you contact support with your payment details.',
          ),
          const LegalSection(
            number: '6',
            title: 'Third-Party Services',
            content:
                'Optional online features rely on trusted third-party providers for authentication, cloud infrastructure, and payment processing. Your use of those features is also subject to the applicable terms and privacy policies of those providers.',
          ),
          const LegalSection(
            number: '7',
            title: 'Intellectual Property',
            content:
                'Niyata, including its design, interface, icons, audio assets, and branding, is the intellectual property of its developer. You may not copy, modify, redistribute, sell, or lease any part of the App without prior written permission.',
          ),
          const LegalSection(
            number: '8',
            title: 'Disclaimers & Limitation of Liability',
            content:
                'Niyata is provided "as is" and "as available" without warranties of any kind, express or implied. Timer accuracy and local notifications may be affected by device power-saving, battery optimization, or operating-system restrictions. To the fullest extent permitted by law, the developer shall not be liable for any indirect, incidental, or consequential damages arising from your use of the App, including missed alerts or loss of locally stored settings.',
          ),
          const LegalSection(
            number: '9',
            title: 'Account Suspension & Termination',
            content:
                'You may stop using Niyata at any time by uninstalling it, and you may sign out of your account from Settings. We may suspend or revoke access to an account or Plus entitlement in cases of fraud, payment chargebacks, abuse, or violation of these Terms. You may also request account deletion by contacting support.',
          ),
          const LegalSection(
            number: '10',
            title: 'Changes to These Terms',
            content:
                'We may update these Terms of Use from time to time. Updated terms will be reflected in the App with a revised effective date. Continued use of Niyata after changes are posted constitutes your acceptance of the updated Terms.',
          ),
          const LegalSection(
            number: '11',
            title: 'Contact',
            contentWidget: LegalContactRow(
              description:
                  'If you have questions about these Terms of Use or NIYATA Plus purchases, please contact us at:',
              subject: 'Niyata Terms of Use Inquiry',
            ),
          ),
          SizedBox(height: spacing.lg),
        ],
      ),
    );
  }
}
