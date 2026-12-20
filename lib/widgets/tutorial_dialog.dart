import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';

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
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(curved);
    _scale = Tween<double>(begin: 0.97, end: 1.0).animate(curved);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.black.withValues(alpha: 0.42),
            child: SafeArea(
              left: false,
              right: false,
              child: FadeTransition(
                opacity: _fade,
                child: SlideTransition(
                  position: _slide,
                  child: ScaleTransition(
                    scale: _scale,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isLandscape ? 28.0 : 22.0,
                          vertical: isLandscape ? 16.0 : 24.0,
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
                              SizedBox(height: isLandscape ? 18 : 24),
                              if (isLandscape)
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: _buildGesturesCard()),
                                      const SizedBox(width: 16),
                                      Expanded(child: _buildButtonsCard()),
                                    ],
                                  ),
                                )
                              else ...[
                                _buildGesturesCard(),
                                const SizedBox(height: 14),
                                _buildButtonsCard(),
                              ],
                              SizedBox(height: isLandscape ? 20 : 28),
                              _buildFooter(context),
                            ],
                          ),
                        ),
                      ),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NIYATA',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.42),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: AppTheme.fontFamily,
                  letterSpacing: 3.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Controls & Gestures',
                style: TextStyle(
                  color: AppTheme.primaryText,
                  fontSize: isLandscape ? 20 : 24,
                  fontWeight: FontWeight.w700,
                  fontVariations: AppTheme.weightVariations(
                    AppTheme.appFontNotifier.value.isVariable,
                    700,
                  ),
                  fontFamily: AppTheme.fontFamily,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: Colors.white.withValues(alpha: 0.06),
          shape: CircleBorder(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Close guide',
            icon: Icon(
              Icons.close_rounded,
              color: Colors.white.withValues(alpha: 0.72),
              size: 20,
            ),
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  Widget _buildGesturesCard() {
    return _GuideCard(
      heading: 'GESTURES',
      icon: Icons.touch_app_outlined,
      items: const [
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

  Widget _buildButtonsCard() {
    return _GuideCard(
      heading: 'BUTTONS',
      icon: Icons.tune_rounded,
      items: const [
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

  Widget _buildFooter(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.onReplayTour != null) ...[
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onReplayTour!();
            },
            icon: const Icon(Icons.explore_outlined, size: 18),
            label: Text(
              'TAKE GUIDED TOUR',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFamily: AppTheme.fontFamily,
                letterSpacing: 1.4,
              ),
            ),
            style: ElevatedButton.styleFrom(
              foregroundColor: AppTheme.background,
              backgroundColor: AppTheme.primaryText,
              elevation: 0,
              minimumSize: const Size(216, AppTheme.minTouchTarget),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          'TAP ANYWHERE TO CLOSE',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.36),
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            fontFamily: AppTheme.fontFamily,
            letterSpacing: 2.0,
          ),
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
  final IconData icon;
  final List<_GuideItemData> items;

  const _GuideCard({
    required this.heading,
    required this.icon,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.45)),
              const SizedBox(width: 7),
              Text(
                heading,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.48),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppTheme.fontFamily,
                  letterSpacing: 2.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < items.length; i++) ...[
            _GuideItemRow(item: items[i]),
            if (i < items.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                indent: 52,
                color: Colors.white.withValues(alpha: 0.06),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Icon(
              item.icon,
              color: Colors.white.withValues(alpha: 0.86),
              size: 19,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        color: AppTheme.primaryText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        fontVariations: AppTheme.weightVariations(
                          AppTheme.appFontNotifier.value.isVariable,
                          600,
                        ),
                        fontFamily: AppTheme.fontFamily,
                        letterSpacing: 0.1,
                      ),
                    ),
                    if (item.badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          item.badge!,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.56),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            fontFamily: AppTheme.fontFamily,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.description,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontSize: 12.5,
                    height: 1.38,
                    fontFamily: AppTheme.fontFamily,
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
