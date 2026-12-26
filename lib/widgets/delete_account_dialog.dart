import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../services/auth_service.dart';

/// Confirmation dialog for permanently deleting a linked Niyata account.
///
/// Requires typing `DELETE` because Niyata uses passwordless sign-in.
class DeleteAccountDialog extends StatefulWidget {
  final AuthService authService;
  final String accountEmail;
  final VoidCallback onFallbackSupport;

  const DeleteAccountDialog({
    super.key,
    required this.authService,
    required this.accountEmail,
    required this.onFallbackSupport,
  });

  static Future<bool?> show(
    BuildContext context, {
    required AuthService authService,
    required String accountEmail,
    required VoidCallback onFallbackSupport,
  }) {
    return NiyataDialog.show<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteAccountDialog(
        authService: authService,
        accountEmail: accountEmail,
        onFallbackSupport: onFallbackSupport,
      ),
    );
  }

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final TextEditingController _confirmController = TextEditingController();
  bool _isDeleting = false;
  String? _errorMessage;

  bool get _canDelete =>
      _confirmController.text.trim().toUpperCase() == 'DELETE' && !_isDeleting;

  @override
  void initState() {
    super.initState();
    _confirmController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() {
      if (_errorMessage != null) _errorMessage = null;
    });
  }

  @override
  void dispose() {
    _confirmController.removeListener(_onTextChanged);
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleDelete() async {
    if (!_canDelete) return;
    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    final result = await widget.authService.deleteAccount();
    if (!mounted) return;

    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isDeleting = false;
      _errorMessage =
          result.message ?? 'Could not delete your account right now.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return NiyataDialog(
      icon: NiyataIcons.delete,
      title: 'Delete account?',
      message:
          'This permanently deletes the account for ${widget.accountEmail} and '
          'stops any active Niyata Plus access linked to it. Historical '
          'purchases do not automatically transfer to a new account, even with '
          'the same email address. Local clock and timer settings on this '
          'device will stay intact, and verified payment records remain '
          'detached for audit.',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NiyataTextField(
            controller: _confirmController,
            label: 'Type DELETE to confirm',
            hintText: 'DELETE',
            enabled: !_isDeleting,
            monospace: true,
            onSubmitted: (_) {
              if (_canDelete) _handleDelete();
            },
          ),
          if (_errorMessage != null) ...[
            SizedBox(height: spacing.sm),
            Text(
              _errorMessage!,
              style: typography.bodySecondary.copyWith(
                color: colors.inkPrimary,
              ),
            ),
            SizedBox(height: spacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: NiyataButton(
                label: 'Email Support Instead',
                icon: NiyataIcons.email,
                variant: NiyataButtonVariant.ghost,
                onPressed: _isDeleting
                    ? null
                    : () {
                        Navigator.of(context).pop(false);
                        widget.onFallbackSupport();
                      },
              ),
            ),
          ],
        ],
      ),
      actions: [
        NiyataButton(
          label: 'Cancel',
          variant: NiyataButtonVariant.ghost,
          onPressed: _isDeleting
              ? null
              : () => Navigator.of(context).pop(false),
        ),
        NiyataButton(
          label: _isDeleting ? 'Deleting...' : 'Delete Account',
          variant: NiyataButtonVariant.destructive,
          isLoading: _isDeleting,
          onPressed: _canDelete ? _handleDelete : null,
        ),
      ],
    );
  }
}
