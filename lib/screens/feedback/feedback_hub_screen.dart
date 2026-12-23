import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../models/feedback_models.dart';
import '../../services/feedback_attachment_picker.dart';
import '../../services/feedback_service.dart';
import 'feedback_form_screen.dart';

/// Dedicated Feedback Hub presenting Niyata's three distinct feedback paths.
class FeedbackHubScreen extends StatelessWidget {
  final FeedbackService? feedbackService;
  final FeedbackAttachmentPicker? attachmentPicker;

  const FeedbackHubScreen({
    super.key,
    this.feedbackService,
    this.attachmentPicker,
  });

  void _openCategory(BuildContext context, FeedbackType type) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FeedbackFormScreen(
          type: type,
          feedbackService: feedbackService,
          attachmentPicker: attachmentPicker,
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
      appBar: AppBar(title: const Text('Feedback')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              spacing.lg,
              spacing.md,
              spacing.lg,
              spacing.xxl,
            ),
            children: [
              Text('Shape Niyata', style: typography.displayLarge),
              SizedBox(height: spacing.xs),
              Text(
                'Choose a category to send feedback directly.',
                style: typography.bodySecondary,
              ),
              SizedBox(height: spacing.xl),
              _FeaturedIssueCard(
                onTap: () => _openCategory(context, FeedbackType.issue),
              ),
              SizedBox(height: spacing.md),
              LayoutBuilder(
                builder: (context, constraints) {
                  final useTwoColumns = constraints.maxWidth >= 420;
                  final generalCard = _SecondaryCategoryTile(
                    type: FeedbackType.general,
                    icon: NiyataIcons.feedback,
                    useGlassSurface: false,
                    onTap: () => _openCategory(context, FeedbackType.general),
                  );
                  final ideaCard = _SecondaryCategoryTile(
                    type: FeedbackType.idea,
                    icon: NiyataIcons.idea,
                    useGlassSurface: true,
                    onTap: () => _openCategory(context, FeedbackType.idea),
                  );

                  if (useTwoColumns) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: generalCard),
                          SizedBox(width: spacing.md),
                          Expanded(child: ideaCard),
                        ],
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      generalCard,
                      SizedBox(height: spacing.md),
                      ideaCard,
                    ],
                  );
                },
              ),
              SizedBox(height: spacing.xl),
              Text(
                'No sign-in required. Only your message, app version, and platform are sent.',
                style: typography.caption.copyWith(color: colors.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedIssueCard extends StatelessWidget {
  final VoidCallback onTap;

  const _FeaturedIssueCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    const heroBg = Color(0xFFF0F0EE);
    const heroInk = Color(0xFF000000);
    const heroInkMuted = Color(0xB3000000);

    return NiyataCard(
      tone: NiyataCardTone.inverted,
      borderRadius: radii.dialog,
      padding: EdgeInsets.all(spacing.lg),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: heroInk,
                  borderRadius: radii.medium,
                ),
                child: const Icon(NiyataIcons.bug, size: 19, color: heroBg),
              ),
              const Spacer(),
              const Icon(NiyataIcons.chevronRight, size: 18, color: heroInk),
            ],
          ),
          SizedBox(height: spacing.md),
          Text(
            FeedbackType.issue.title,
            style: typography.screenTitle.copyWith(color: heroInk),
          ),
          SizedBox(height: spacing.xxs),
          Text(
            FeedbackType.issue.hubDescription,
            style: typography.body.copyWith(color: heroInkMuted),
          ),
        ],
      ),
    );
  }
}

class _SecondaryCategoryTile extends StatelessWidget {
  final FeedbackType type;
  final IconData icon;
  final bool useGlassSurface;
  final VoidCallback onTap;

  const _SecondaryCategoryTile({
    required this.type,
    required this.icon,
    required this.useGlassSurface,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    final content = Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: useGlassSurface
            ? colors.bgSurface2.withValues(alpha: 0.72)
            : colors.bgSurface1,
        borderRadius: radii.card,
        border: useGlassSurface
            ? NiyataStrokes.strong(colors)
            : NiyataStrokes.subtle(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: useGlassSurface
                      ? colors.bgSurface3
                      : colors.bgSurface2,
                  borderRadius: radii.medium,
                  border: NiyataStrokes.subtle(colors),
                ),
                child: Icon(icon, size: 18, color: colors.inkPrimary),
              ),
              const Spacer(),
              Icon(
                NiyataIcons.chevronRight,
                size: 16,
                color: colors.inkSecondary,
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Text(type.title, style: typography.cardTitle),
          SizedBox(height: spacing.xxs),
          Text(type.hubDescription, style: typography.bodySecondary),
        ],
      ),
    );

    return NiyataPressable(
      onTap: onTap,
      haptic: NiyataHaptic.light,
      child: useGlassSurface
          ? ClipRRect(
              borderRadius: radii.card,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: content,
              ),
            )
          : content,
    );
  }
}
