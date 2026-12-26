import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/design_system.dart';
import 'legal_screen.dart';

/// Origin story and developer note behind Niyata.
class OurStoryScreen extends StatelessWidget {
  const OurStoryScreen({super.key});

  static const String _portfolioUrl = 'https://shaijogeorge.vercel.app/';

  Future<void> _openExternalUrl(BuildContext context, String url) async {
    await HapticFeedback.lightImpact();
    final uri = Uri.parse(url);
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(ClipboardData(text: url));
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
              'Link copied: $url',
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
    final radii = NiyataRadii.of(context);

    final isDark = colors.brightness == Brightness.dark;
    final mottoInk = isDark ? const Color(0xFF000000) : colors.accentOnSolid;
    final mottoInkMuted = mottoInk.withValues(alpha: 0.6);
    final mottoHairline = mottoInk.withValues(alpha: 0.14);

    final bodyStyle = typography.body.copyWith(
      fontSize: 15,
      height: 1.7,
      color: colors.inkSecondary,
    );

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Our Story')),
      body: SafeArea(
        top: false,
        child: ListView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            spacing.lg,
            spacing.md,
            spacing.lg,
            spacing.xxl,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Editorial masthead
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 1,
                          color: colors.borderStrong,
                        ),
                        SizedBox(width: spacing.xs),
                        Expanded(
                          child: Text(
                            'FROM THE DEVELOPER',
                            style: typography.sectionLabel.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.md),
                    Text(
                      'Zero recipes.\nAll focus.',
                      style: typography.displayLarge.copyWith(
                        fontSize: 36,
                        height: 1.06,
                        letterSpacing: -1.1,
                      ),
                    ),
                    SizedBox(height: spacing.lg),
                    Divider(
                      height: 1,
                      thickness: NiyataStrokes.hairline,
                      color: colors.borderSubtle,
                    ),
                    SizedBox(height: spacing.xl),

                    // Story narrative
                    Text.rich(
                      TextSpan(
                        style: bodyStyle.copyWith(color: colors.inkPrimary),
                        children: [
                          const TextSpan(
                            text:
                                'Yes, the first version of this app was actually called ',
                          ),
                          TextSpan(
                            text: " Let's Cook Together ",
                            style: bodyStyle.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.inkPrimary,
                              backgroundColor: colors.bgSurface2,
                            ),
                          ),
                          const TextSpan(
                            text:
                                '. No, it never had a single recipe inside. Someone once asked me how to make better biryani with it. I did not have the heart to tell them it was a clock.',
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: spacing.md),
                    Text(
                      'It started as an inside joke with a friend at 1 AM. Not cooking dinner, cooking our goals. We were tired of loud apps begging for attention, tired of streaks, badges, and guilt trips dressed up as productivity. So we flipped a phone sideways, turned the screen pitch black, and made a quiet pact: just finish the one thing that matters tonight.',
                      style: bodyStyle,
                    ),
                    SizedBox(height: spacing.md),
                    Text.rich(
                      TextSpan(
                        style: bodyStyle,
                        children: [
                          const TextSpan(
                            text:
                                'Somewhere along the way, that silly little screen stopped being a joke. It stayed on desks through hard exams, nervous job applications, sleepless deadlines, and dreams people were still afraid to say out loud. So I retired the goofy name and rebuilt it from scratch as ',
                          ),
                          TextSpan(
                            text: 'Niyata (नियत)',
                            style: bodyStyle.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.inkPrimary,
                            ),
                          ),
                          const TextSpan(
                            text:
                                ', from the Sanskrit word for steady and disciplined.',
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: spacing.md),
                    Text(
                      "You don't need another noisy system promising to fix your life overnight. You just need one honest hour, a quiet room, and the courage to begin. Wherever you are starting from tonight, I am quietly rooting for you.",
                      style: bodyStyle,
                    ),
                    SizedBox(height: spacing.lg),
                    Text(
                      "Put the distractions away. Let's cook.",
                      style: bodyStyle.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: colors.inkPrimary,
                      ),
                    ),
                    SizedBox(height: spacing.xxl),

                    // High-contrast inverted monochrome motto card
                    NiyataCard(
                      tone: NiyataCardTone.inverted,
                      borderRadius: radii.dialog,
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.xl,
                        vertical: spacing.xl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MOTTO',
                            style: typography.monoBadge.copyWith(
                              color: mottoInkMuted,
                              letterSpacing: 1.8,
                            ),
                          ),
                          SizedBox(height: spacing.sm),
                          Text(
                            'Quiet the noise.\nDo the work that matters.',
                            style: typography.displayLarge.copyWith(
                              fontSize: 24,
                              height: 1.2,
                              letterSpacing: -0.6,
                              color: mottoInk,
                            ),
                          ),
                          SizedBox(height: spacing.lg),
                          Container(height: 1, color: mottoHairline),
                          SizedBox(height: spacing.sm),
                          Text(
                            'Shaped slowly, kept simple on purpose.',
                            style: typography.caption.copyWith(
                              color: mottoInkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: spacing.xxl),

                    // Integrated developer signature & links
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.bgSurface2,
                            shape: BoxShape.circle,
                            border: NiyataStrokes.strong(colors),
                          ),
                          child: Text(
                            'SG',
                            style: typography.monoSmall.copyWith(
                              color: colors.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Shaijo George',
                                style: typography.cardTitle,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Designer & developer behind Niyata',
                                style: typography.bodySecondary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.md),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: NiyataPressable(
                        haptic: NiyataHaptic.light,
                        onTap: () => _openExternalUrl(context, _portfolioUrl),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "See what else I'm cooking",
                                style: typography.label.copyWith(
                                  color: colors.inkPrimary,
                                  decoration: TextDecoration.underline,
                                  decorationColor: colors.borderStrong,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                NiyataIcons.chevronRight,
                                size: 15,
                                color: colors.inkSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: spacing.lg),

                    // TODO: Replace placeholder with live Niyata website URL.
                    const NiyataButton(
                      label: 'Website coming soon',
                      icon: NiyataIcons.compass,
                      variant: NiyataButtonVariant.secondary,
                      expand: true,
                      onPressed: null,
                    ),
                    SizedBox(height: spacing.xl),

                    Divider(
                      height: 1,
                      thickness: NiyataStrokes.hairline,
                      color: colors.borderSubtle,
                    ),
                    SizedBox(height: spacing.lg),
                    const LegalContactRow(
                      description:
                          'Have a question, idea, or just want to say hello? Write to:',
                      subject: 'Niyata Support Inquiry',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
