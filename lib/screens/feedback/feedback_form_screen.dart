import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../models/feedback_models.dart';
import '../../services/feedback_attachment_picker.dart';
import '../../services/feedback_service.dart';

/// Focused, category-driven feedback form for General Feedback, Issue Reports,
/// and Feature Ideas, styled with Niyata's monochrome instrument surfaces.
class FeedbackFormScreen extends StatefulWidget {
  final FeedbackType type;
  final FeedbackService? feedbackService;
  final FeedbackAttachmentPicker? attachmentPicker;

  const FeedbackFormScreen({
    super.key,
    required this.type,
    this.feedbackService,
    this.attachmentPicker,
  });

  @override
  State<FeedbackFormScreen> createState() => _FeedbackFormScreenState();
}

class _FeedbackFormScreenState extends State<FeedbackFormScreen> {
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final _emailController = TextEditingController();

  late final FeedbackService _feedbackService;
  late final FeedbackAttachmentPicker _attachmentPicker;

  FeedbackAttachment? _attachment;
  String? _attachmentError;
  String? _subjectError;
  String? _messageError;
  String? _emailError;
  String? _submitError;
  bool _canRetry = false;
  bool _isSubmitting = false;
  bool _isPickingAttachment = false;
  FeedbackSubmissionResult? _submittedResult;

  @override
  void initState() {
    super.initState();
    _feedbackService = widget.feedbackService ?? FeedbackService();
    _attachmentPicker =
        widget.attachmentPicker ?? FileSelectorFeedbackAttachmentPicker();
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  bool _validate() {
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();
    final email = _emailController.text.trim();

    String? subjectErr;
    if (widget.type.isSubjectRequired && subject.isEmpty) {
      subjectErr = widget.type == FeedbackType.issue
          ? 'Please enter a brief issue summary.'
          : 'Please enter a title for your idea.';
    } else if (subject.length > FeedbackLimits.maxSubjectLength) {
      subjectErr =
          'Must be ${FeedbackLimits.maxSubjectLength} characters or fewer.';
    }

    String? messageErr;
    if (message.isEmpty) {
      messageErr = widget.type == FeedbackType.issue
          ? 'Please describe what happened.'
          : widget.type == FeedbackType.idea
          ? 'Please describe your idea.'
          : 'Please enter your feedback message.';
    } else if (message.length > FeedbackLimits.maxMessageLength) {
      messageErr =
          'Must be ${FeedbackLimits.maxMessageLength} characters or fewer.';
    }

    String? emailErr;
    if (!isValidFeedbackEmail(email)) {
      emailErr = 'Please enter a valid email address or leave this blank.';
    }

    setState(() {
      _subjectError = subjectErr;
      _messageError = messageErr;
      _emailError = emailErr;
      _submitError = null;
      _canRetry = false;
    });

    return subjectErr == null && messageErr == null && emailErr == null;
  }

  Future<void> _pickAttachment() async {
    if (_isSubmitting || _isPickingAttachment) return;
    setState(() {
      _isPickingAttachment = true;
      _attachmentError = null;
    });

    try {
      final picked = await _attachmentPicker.pickScreenshot();
      if (!mounted) return;
      setState(() {
        _isPickingAttachment = false;
        if (picked != null) {
          _attachment = picked;
        }
      });
    } on FeedbackAttachmentException catch (e) {
      if (!mounted) return;
      setState(() {
        _isPickingAttachment = false;
        _attachmentError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPickingAttachment = false;
        _attachmentError =
            'Could not attach that image. Please try another screenshot.';
      });
    }
  }

  void _removeAttachment() {
    if (_isSubmitting) return;
    setState(() {
      _attachment = null;
      _attachmentError = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_validate()) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
      _canRetry = false;
    });

    try {
      final result = await _feedbackService.submit(
        type: widget.type,
        subject: _subjectController.text,
        message: _messageController.text,
        contactEmail: _emailController.text,
        attachment: widget.type == FeedbackType.issue ? _attachment : null,
      );
      if (!mounted) return;

      _clearForm();
      setState(() {
        _isSubmitting = false;
        _submittedResult = result;
      });
    } on FeedbackSubmissionException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError = e.message;
        _canRetry = e.isRetryable;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError =
            'Could not send your feedback right now. Your message has been kept so you can retry.';
        _canRetry = true;
      });
    }
  }

  void _clearForm() {
    _subjectController.clear();
    _messageController.clear();
    _emailController.clear();
    _attachment = null;
    _attachmentError = null;
    _subjectError = null;
    _messageError = null;
    _emailError = null;
  }

  void _startAnother() {
    setState(() {
      _submittedResult = null;
      _submitError = null;
      _canRetry = false;
    });
  }

  String _fieldLabel(String base, {required bool required}) {
    return required ? base : '$base (optional)';
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: Text(widget.type.title)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: _submittedResult != null
              ? _SuccessStateView(
                  type: widget.type,
                  result: _submittedResult!,
                  onDone: () => Navigator.of(context).pop(),
                  onSendAnother: _startAnother,
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          spacing.lg,
                          spacing.md,
                          spacing.lg,
                          spacing.xl,
                        ),
                        children: [
                          _FormHeaderBanner(type: widget.type),
                          SizedBox(height: spacing.lg),
                          if (_submitError != null) ...[
                            _SubmissionErrorBanner(
                              message: _submitError!,
                              canRetry: _canRetry && !_isSubmitting,
                              onRetry: _submit,
                            ),
                            SizedBox(height: spacing.lg),
                          ],
                          Container(
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.bgSurface1,
                              borderRadius: radii.card,
                              border: NiyataStrokes.subtle(colors),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                NiyataTextField(
                                  controller: _subjectController,
                                  enabled: !_isSubmitting,
                                  label: _fieldLabel(
                                    widget.type.subjectLabel,
                                    required: widget.type.isSubjectRequired,
                                  ),
                                  hintText: widget.type.subjectHint,
                                  errorText: _subjectError,
                                  maxLength: FeedbackLimits.maxSubjectLength,
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) {
                                    if (_subjectError != null) {
                                      setState(() => _subjectError = null);
                                    }
                                  },
                                ),
                                SizedBox(height: spacing.md),
                                NiyataTextField(
                                  controller: _messageController,
                                  enabled: !_isSubmitting,
                                  label: widget.type.messageLabel,
                                  hintText: widget.type.messageHint,
                                  errorText: _messageError,
                                  maxLength: FeedbackLimits.maxMessageLength,
                                  minLines: 4,
                                  maxLines: 7,
                                  keyboardType: TextInputType.multiline,
                                  onChanged: (_) {
                                    if (_messageError != null) {
                                      setState(() => _messageError = null);
                                    }
                                  },
                                ),
                                if (widget.type == FeedbackType.issue) ...[
                                  SizedBox(height: spacing.md),
                                  _ScreenshotMediaBay(
                                    attachment: _attachment,
                                    errorMessage: _attachmentError,
                                    enabled: !_isSubmitting,
                                    isPicking: _isPickingAttachment,
                                    onPick: _pickAttachment,
                                    onRemove: _removeAttachment,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(height: spacing.md),
                          Container(
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.bgSurface1,
                              borderRadius: radii.card,
                              border: NiyataStrokes.subtle(colors),
                            ),
                            child: NiyataTextField(
                              controller: _emailController,
                              enabled: !_isSubmitting,
                              label: _fieldLabel(
                                'Contact email',
                                required: false,
                              ),
                              hintText: 'Only if you want a reply',
                              errorText: _emailError,
                              maxLength: FeedbackLimits.maxEmailLength,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              onChanged: (_) {
                                if (_emailError != null) {
                                  setState(() => _emailError = null);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          padding: EdgeInsets.fromLTRB(
                            spacing.lg,
                            spacing.sm,
                            spacing.lg,
                            spacing.md,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bgCanvas.withValues(alpha: 0.86),
                            border: Border(
                              top: NiyataStrokes.subtleSide(colors),
                            ),
                          ),
                          child: SafeArea(
                            top: false,
                            child: NiyataButton(
                              label: _isSubmitting
                                  ? 'Sending...'
                                  : 'Submit Feedback',
                              icon: NiyataIcons.send,
                              isLoading: _isSubmitting,
                              expand: true,
                              onPressed: _isSubmitting ? null : _submit,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _FormHeaderBanner extends StatelessWidget {
  final FeedbackType type;

  const _FormHeaderBanner({required this.type});

  IconData get _icon {
    switch (type) {
      case FeedbackType.general:
        return NiyataIcons.feedback;
      case FeedbackType.issue:
        return NiyataIcons.bug;
      case FeedbackType.idea:
        return NiyataIcons.idea;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    if (type == FeedbackType.issue) {
      const heroBg = Color(0xFFF0F0EE);
      const heroInk = Color(0xFF000000);
      const heroInkMuted = Color(0xB3000000);

      return Container(
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(color: heroBg, borderRadius: radii.card),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: heroInk,
                borderRadius: radii.medium,
              ),
              child: Icon(_icon, size: 19, color: heroBg),
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Text(
                type.formIntroduction,
                style: typography.body.copyWith(color: heroInkMuted),
              ),
            ),
          ],
        ),
      );
    }

    final isIdea = type == FeedbackType.idea;
    final card = Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: isIdea
            ? colors.bgSurface2.withValues(alpha: 0.72)
            : colors.bgSurface1,
        borderRadius: radii.card,
        border: isIdea
            ? NiyataStrokes.strong(colors)
            : NiyataStrokes.subtle(colors),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isIdea ? colors.bgSurface3 : colors.bgSurface2,
              borderRadius: radii.medium,
              border: NiyataStrokes.subtle(colors),
            ),
            child: Icon(_icon, size: 19, color: colors.inkPrimary),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(type.formIntroduction, style: typography.bodySecondary),
          ),
        ],
      ),
    );

    if (!isIdea) return card;

    return ClipRRect(
      borderRadius: radii.card,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: card,
      ),
    );
  }
}

class _ScreenshotMediaBay extends StatelessWidget {
  final FeedbackAttachment? attachment;
  final String? errorMessage;
  final bool enabled;
  final bool isPicking;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const _ScreenshotMediaBay({
    required this.attachment,
    required this.errorMessage,
    required this.enabled,
    required this.isPicking,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attachment == null)
          NiyataPressable(
            onTap: enabled && !isPicking ? onPick : null,
            enabled: enabled && !isPicking,
            haptic: NiyataHaptic.light,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.inputFill,
                borderRadius: radii.medium,
                border: NiyataStrokes.subtle(colors),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.bgSurface2,
                      borderRadius: radii.small,
                      border: NiyataStrokes.subtle(colors),
                    ),
                    child: isPicking
                        ? Padding(
                            padding: const EdgeInsets.all(9),
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: colors.inkPrimary,
                            ),
                          )
                        : Icon(
                            NiyataIcons.image,
                            size: 17,
                            color: colors.inkSecondary,
                          ),
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPicking
                              ? 'Opening...'
                              : 'Attach Screenshot (optional)',
                          style: typography.label.copyWith(
                            color: colors.inkPrimary,
                          ),
                        ),
                        Text(
                          'PNG, JPG, or WEBP · up to 2 MB',
                          style: typography.caption.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    NiyataIcons.paperclip,
                    size: 16,
                    color: colors.inkSecondary,
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colors.inputFill,
              borderRadius: radii.medium,
              border: NiyataStrokes.strong(colors),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 168,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        color: colors.bgSurface2,
                        child: Image.memory(
                          attachment!.bytes,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => Center(
                            child: Icon(
                              NiyataIcons.image,
                              size: 28,
                              color: colors.inkMuted,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: spacing.xs,
                        bottom: spacing.xs,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bgCanvas.withValues(alpha: 0.84),
                            borderRadius: radii.small,
                            border: NiyataStrokes.subtle(colors),
                          ),
                          child: Text(
                            '${attachment!.displayName} · ${attachment!.formattedSize}',
                            style: typography.caption.copyWith(
                              color: colors.inkPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    border: Border(top: NiyataStrokes.subtleSide(colors)),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.sm,
                    vertical: spacing.xxs,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      NiyataButton(
                        label: 'Remove',
                        icon: NiyataIcons.delete,
                        variant: NiyataButtonVariant.ghost,
                        onPressed: enabled ? onRemove : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (errorMessage != null) ...[
          SizedBox(height: spacing.xs),
          Text(
            errorMessage!,
            style: typography.caption.copyWith(color: colors.inkPrimary),
          ),
        ],
      ],
    );
  }
}

class _SubmissionErrorBanner extends StatelessWidget {
  final String message;
  final bool canRetry;
  final VoidCallback onRetry;

  const _SubmissionErrorBanner({
    required this.message,
    required this.canRetry,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.bgSurface2,
        borderRadius: radii.medium,
        border: NiyataStrokes.strong(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(NiyataIcons.error, size: 18, color: colors.inkPrimary),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: typography.body.copyWith(color: colors.inkPrimary),
                ),
              ),
            ],
          ),
          if (canRetry) ...[
            SizedBox(height: spacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: NiyataButton(
                label: 'Retry',
                icon: NiyataIcons.sync,
                variant: NiyataButtonVariant.secondary,
                onPressed: onRetry,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SuccessStateView extends StatelessWidget {
  final FeedbackType type;
  final FeedbackSubmissionResult result;
  final VoidCallback onDone;
  final VoidCallback onSendAnother;

  const _SuccessStateView({
    required this.type,
    required this.result,
    required this.onDone,
    required this.onSendAnother,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final motion = NiyataMotion.of(context);

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.94, end: 1.0),
            duration: NiyataMotion.durationFor(
              context,
              motion.transitionStandard,
            ),
            curve: motion.transitionCurve,
            builder: (context, scale, child) {
              return Transform.scale(scale: scale, child: child);
            },
            child: Container(
              padding: EdgeInsets.all(spacing.xl),
              decoration: BoxDecoration(
                color: colors.bgSurface1,
                borderRadius: radii.dialog,
                border: NiyataStrokes.strong(colors),
              ),
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colors.accentSolid,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      NiyataIcons.check,
                      size: 24,
                      color: colors.accentOnSolid,
                    ),
                  ),
                  SizedBox(height: spacing.md),
                  Text(
                    'Thank you',
                    style: typography.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    'Your ${type.title.toLowerCase()} has been received.',
                    style: typography.bodySecondary,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: spacing.md),
                  NiyataBadge(
                    label:
                        'REF ${result.submissionId.split('-').first.toUpperCase()}',
                    tone: NiyataBadgeTone.outlined,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: spacing.lg),
          NiyataButton(label: 'Done', expand: true, onPressed: onDone),
          SizedBox(height: spacing.sm),
          NiyataButton(
            label: 'Send Another',
            variant: NiyataButtonVariant.secondary,
            expand: true,
            onPressed: onSendAnother,
          ),
        ],
      ),
    );
  }
}
