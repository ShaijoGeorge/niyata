import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';

/// Full-screen monochrome gesture and button guide overlay.
class TutorialDialog extends StatefulWidget {
  final VoidCallback? onReplayTour;

  const TutorialDialog({super.key, this.onReplayTour});

  @override
  State<TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<TutorialDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: NiyataMotion.standard.transitionStandard,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: NiyataMotion.standard.transitionCurve,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(curved);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Scaffold(
        backgroundColor: Colors.black.withValues(alpha: 0.75),
        body: SafeArea(
          left: false,
          right: false,
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isLandscape ? spacing.xl : spacing.lg,
                    vertical: isLandscape ? spacing.sm : spacing.md,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isLandscape ? 780 : 440,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(context, isLandscape: isLandscape),
                        SizedBox(
                          height: isLandscape ? spacing.sm : spacing.lg,
                        ),
                        if (isLandscape)
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: _buildGesturesCard(context)),
                                SizedBox(width: spacing.md),
                                Expanded(child: _buildButtonsCard(context)),
                              ],
                            ),
                          )
                        else ...[
                          _buildGesturesCard(context),
                          SizedBox(height: spacing.sm),
                          _buildButtonsCard(context),
                        ],
                        SizedBox(
                          height: isLandscape ? spacing.md : spacing.lg,
                        ),
                        _buildFooter(context, typography, spacing),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, {required bool isLandscape}) {
    final typography = NiyataTypography.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('NIYATA', style: typography.sectionLabel),
              const SizedBox(height: 4),
              Text(
                'Controls & Gestures',
                style: typography.screenTitle.copyWith(
                  fontSize: isLandscape ? 20 : 24,
                ),
              ),
            ],
          ),
        ),
        NiyataIconButton(
          icon: Icons.close_rounded,
          tooltip: 'Close guide',
          variant: NiyataIconButtonVariant.outlined,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildGesturesCard(BuildContext context) {
    return const _GuideCard(
      heading: 'GESTURES',
      items: [
        _GuideItemData(
          icon: Icons.touch_app_outlined,
          title: 'Single Tap',
          description: 'Show or hide on-screen controls',
        ),
        _GuideItemData(
          icon: Icons.ads_click_rounded,
          title: 'Double Tap',
          description: 'Toggle time format (Clock) or start / pause (Focus)',
        ),
        _GuideItemData(
          icon: Icons.restart_alt_rounded,
          title: 'Long Press',
          description: 'Reset Focus timer with confirmation',
        ),
      ],
    );
  }

  Widget _buildButtonsCard(BuildContext context) {
    return const _GuideCard(
      heading: 'BUTTONS',
      items: [
        _GuideItemData(
          icon: Icons.info_outline_rounded,
          title: 'Guide & Settings',
          badge: 'TOP LEFT',
          description: 'Open this guide or customize fonts & timer',
        ),
        _GuideItemData(
          icon: Icons.screen_rotation_alt_rounded,
          title: 'Orientation',
          badge: 'TOP RIGHT',
          description: 'Switch between portrait and landscape',
        ),
        _GuideItemData(
          icon: Icons.swap_horiz_rounded,
          title: 'Format & Mode',
          badge: 'BOTTOM RIGHT',
          description: 'Change 12H / 24H or switch Clock & Focus',
        ),
      ],
    );
  }

  Widget _buildFooter(
    BuildContext context,
    NiyataTypography typography,
    NiyataSpacing spacing,
  ) {
    final radii = NiyataRadii.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.onReplayTour != null) ...[
          NiyataButton(
            label: 'TAKE GUIDED TOUR',
            icon: Icons.explore_outlined,
            borderRadius: radii.pillRadius,
            onPressed: () {
              Navigator.of(context).pop();
              widget.onReplayTour!();
            },
          ),
          SizedBox(height: spacing.md),
        ],
        Text(
          'TAP ANYWHERE TO CLOSE',
          style: typography.sectionLabel.copyWith(fontSize: 10),
        ),
      ],
    );
  }
}

class _GuideItemData {
  final IconData icon;
  final String title;
  final String description;
  final String? badge;

  const _GuideItemData({
    required this.icon,
    required this.title,
    required this.description,
    this.badge,
  });
}

class _GuideCard extends StatelessWidget {
  final String heading;
  final List<_GuideItemData> items;

  const _GuideCard({required this.heading, required this.items});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return NiyataCard(
      tone: NiyataCardTone.surface2,
      strongBorder: true,
      borderRadius: radii.dialog,
      padding: EdgeInsets.fromLTRB(
        spacing.md,
        spacing.md,
        spacing.md,
        spacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(heading, style: typography.sectionLabel),
          SizedBox(height: spacing.sm),
          for (int i = 0; i < items.length; i++) ...[
            _GuideItemRow(item: items[i]),
            if (i < items.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                indent: 48,
                color: colors.borderSubtle,
              ),
          ],
        ],
      ),
    );
  }
}

class _GuideItemRow extends StatelessWidget {
  final _GuideItemData item;

  const _GuideItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.bgSurface3,
              borderRadius: radii.small,
              border: NiyataStrokes.subtle(colors),
            ),
            child: Icon(item.icon, color: colors.inkPrimary, size: 18),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: spacing.xs,
                  runSpacing: 4,
                  children: [
                    Text(item.title, style: typography.cardTitle),
                    if (item.badge != null)
                      NiyataBadge(
                        label: item.badge!,
                        tone: NiyataBadgeTone.subtle,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(item.description, style: typography.bodySecondary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
