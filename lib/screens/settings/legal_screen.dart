import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/design_system.dart';
import 'privacy_policy_screen.dart';
import 'terms_of_use_screen.dart';

/// Shared metadata and contact constants for Niyata's legal documents.
abstract final class LegalConstants {
  static const String lastUpdated = 'December 2026';
  static const String supportEmail = 'niyataappsupport@gmail.com';
}

/// Legal hub screen linking to Terms of Use and Privacy Policy.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Legal')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          const SectionHeader(title: 'Documents'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.document,
                title: 'Terms of Use',
                subtitle: 'Rules and guidelines for using Niyata',
                showChevron: true,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TermsOfUseScreen(),
                  ),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.shieldCheck,
                title: 'Privacy Policy',
                subtitle: 'How we handle and protect your data',
                showChevron: true,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PrivacyPolicyScreen(),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xxl),
          Center(
            child: Text(
              'Last updated: ${LegalConstants.lastUpdated}',
              style: typography.caption.copyWith(color: colors.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// White inverted hero card displayed at the top of each legal document,
/// matching the hero card style used in Settings and Account screens.
class LegalHeaderCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String tagLabel;
  final String badgeLabel;
  final String footer;

  const LegalHeaderCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.tagLabel = 'NIYATA LEGAL',
    this.badgeLabel = LegalConstants.lastUpdated,
    this.footer = 'Effective date: ${LegalConstants.lastUpdated}',
  });

  @override
  Widget build(BuildContext context) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    const heroBg = Color(0xFFF0F0EE);
    const heroInk = Color(0xFF000000);
    const heroInkMuted = Color(0xB3000000);
    const heroHairline = Color(0x1F000000);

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
                  color: heroInk,
                  borderRadius: radii.small,
                ),
                child: Text(
                  tagLabel,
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
                  badgeLabel.toUpperCase(),
                  style: typography.monoBadge.copyWith(color: heroInk),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: heroInk, width: 1.0),
                ),
                child: Icon(icon, size: 20, color: heroInk),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: typography.displayLarge.copyWith(
                        fontSize: 22,
                        color: heroInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: typography.bodySecondary.copyWith(
                        color: heroInkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Container(height: 1, color: heroHairline),
          SizedBox(height: spacing.sm),
          Text(footer, style: typography.caption.copyWith(color: heroInkMuted)),
        ],
      ),
    );
  }
}

/// Numbered section layout for legal document clauses.
class LegalSection extends StatelessWidget {
  final String number;
  final String title;
  final String? content;
  final Widget? contentWidget;

  const LegalSection({
    super.key,
    required this.number,
    required this.title,
    this.content,
    this.contentWidget,
  }) : assert(
         content != null || contentWidget != null,
         'Either content or contentWidget must be provided.',
       );

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.bgSurface2,
              shape: BoxShape.circle,
              border: NiyataStrokes.subtle(colors),
            ),
            child: Text(
              number,
              style: typography.monoBadge.copyWith(
                fontSize: 10,
                color: colors.inkPrimary,
              ),
            ),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: typography.cardTitle),
                const SizedBox(height: 6),
                if (contentWidget != null)
                  contentWidget!
                else
                  Text(
                    content!,
                    style: typography.bodySecondary.copyWith(
                      height: 1.6,
                      color: colors.inkSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tappable support email link that opens the mail app, or copies on fallback.
class LegalContactRow extends StatelessWidget {
  final String description;
  final String subject;

  const LegalContactRow({
    super.key,
    required this.description,
    this.subject = 'Niyata Support Inquiry',
  });

  Future<void> _openEmail(BuildContext context) async {
    await HapticFeedback.lightImpact();
    final uri = Uri(
      scheme: 'mailto',
      path: LegalConstants.supportEmail,
      queryParameters: {'subject': subject},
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
      if (!context.mounted) return;

      final colors = NiyataColors.of(context);
      final typography = NiyataTypography.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: colors.bgSurface2,
            content: Text(
              'Email copied: ${LegalConstants.supportEmail}',
              style: typography.bodySecondary.copyWith(
                color: colors.inkPrimary,
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          description,
          style: typography.bodySecondary.copyWith(
            height: 1.6,
            color: colors.inkSecondary,
          ),
        ),
        SizedBox(height: spacing.xs),
        NiyataPressable(
          haptic: NiyataHaptic.light,
          onTap: () => _openEmail(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(NiyataIcons.email, size: 16, color: colors.inkPrimary),
                const SizedBox(width: 6),
                Text(
                  LegalConstants.supportEmail,
                  style: typography.monoSmall.copyWith(
                    color: colors.inkPrimary,
                    decoration: TextDecoration.underline,
                    decorationColor: colors.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
