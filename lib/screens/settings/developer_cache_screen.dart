import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design_system/design_system.dart';
import '../../services/measurement_service.dart';

/// Developer-only cache & local storage inspector and cleaner.
///
/// Intentionally available in both debug and release builds via a hidden
/// multi-tap gesture so developers can inspect and reset local cache state
/// without cluttering user-facing settings.
class DeveloperCacheScreen extends StatefulWidget {
  final Future<SharedPreferences> Function()? prefsProvider;

  const DeveloperCacheScreen({super.key, this.prefsProvider});

  @override
  State<DeveloperCacheScreen> createState() => _DeveloperCacheScreenState();
}

class _DeveloperCacheScreenState extends State<DeveloperCacheScreen> {
  bool _isLoading = true;
  String? _error;
  List<_CacheEntry> _entries = const [];
  int _totalBytes = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadEntries());
  }

  Future<SharedPreferences> _getPrefs() =>
      (widget.prefsProvider ?? SharedPreferences.getInstance)();

  bool _isSensitiveKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('token') ||
        lower.contains('secret') ||
        lower.contains('password') ||
        lower.contains('supabase') ||
        lower.contains('session');
  }

  String _formatValuePreview(String key, Object? value) {
    if (_isSensitiveKey(key)) return '[REDACTED]';
    if (value == null) return 'null';
    if (value is List<String>) return jsonEncode(value);
    return value.toString();
  }

  int _estimateBytes(String key, Object? value) {
    final keyBytes = utf8.encode(key).length;
    final valBytes = utf8.encode(value?.toString() ?? '').length;
    return keyBytes + valBytes;
  }

  Future<void> _loadEntries() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final prefs = await _getPrefs();
      final keys = prefs.getKeys().toList()..sort();
      final entries = <_CacheEntry>[];
      var totalBytes = 0;

      for (final key in keys) {
        final raw = prefs.get(key);
        final bytes = _estimateBytes(key, raw);
        totalBytes += bytes;
        entries.add(
          _CacheEntry(
            key: key,
            typeLabel: _typeLabel(raw),
            preview: _formatValuePreview(key, raw),
            bytes: bytes,
            isSensitive: _isSensitiveKey(key),
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _entries = entries;
        _totalBytes = totalBytes;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to read local cache: $e';
        _isLoading = false;
      });
    }
  }

  String _typeLabel(Object? value) {
    if (value is bool) return 'BOOL';
    if (value is int) return 'INT';
    if (value is double) return 'DOUBLE';
    if (value is String) return 'STRING';
    if (value is List<String>) return 'LIST';
    return 'OTHER';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  Future<void> _confirmAndRun({
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function(SharedPreferences prefs) action,
    required String doneMessage,
  }) async {
    final confirmed = await NiyataDialog.show<bool>(
      context: context,
      builder: (ctx) => NiyataDialog(
        icon: NiyataIcons.delete,
        title: title,
        message: message,
        actions: [
          NiyataButton(
            label: 'Cancel',
            variant: NiyataButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          NiyataButton(
            label: confirmLabel,
            variant: NiyataButtonVariant.destructive,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final prefs = await _getPrefs();
      await action(prefs);
      await _loadEntries();
      if (!mounted) return;
      _showNotice(doneMessage);
    } catch (e) {
      if (!mounted) return;
      _showNotice('Cache operation failed: $e');
    }
  }

  void _showNotice(String message) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: colors.bgSurface2,
          content: Text(
            message,
            style: typography.bodySecondary.copyWith(color: colors.inkPrimary),
          ),
        ),
      );
  }

  Future<void> _removeKeysByPrefix(
    SharedPreferences prefs,
    List<String> prefixes,
  ) async {
    final matching = prefs
        .getKeys()
        .where((k) => prefixes.any(k.startsWith))
        .toList();
    for (final key in matching) {
      await prefs.remove(key);
    }
  }

  Future<void> _inspectEntry(_CacheEntry entry) async {
    await NiyataDialog.show<void>(
      context: context,
      builder: (ctx) {
        final colors = NiyataColors.of(ctx);
        final typography = NiyataTypography.of(ctx);
        final spacing = NiyataSpacing.of(ctx);
        final radii = NiyataRadii.of(ctx);
        return NiyataDialog(
          icon: NiyataIcons.document,
          title: entry.key,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${entry.typeLabel} · ${_formatBytes(entry.bytes)}',
                style: typography.monoBadge.copyWith(color: colors.inkMuted),
              ),
              SizedBox(height: spacing.sm),
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                padding: EdgeInsets.all(spacing.sm),
                decoration: BoxDecoration(
                  color: colors.bgCanvas,
                  borderRadius: radii.small,
                  border: NiyataStrokes.subtle(colors),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    entry.preview,
                    style: typography.monoSmall.copyWith(
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            NiyataButton(
              label: 'Delete Key',
              variant: NiyataButtonVariant.destructive,
              onPressed: () {
                Navigator.of(ctx).pop();
                unawaited(
                  _confirmAndRun(
                    title: 'Delete key?',
                    message: 'Remove "${entry.key}" from local storage?',
                    confirmLabel: 'Delete',
                    action: (prefs) => prefs.remove(entry.key),
                    doneMessage: 'Deleted "${entry.key}".',
                  ),
                );
              },
            ),
            NiyataButton(
              label: 'Close',
              variant: NiyataButtonVariant.primary,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    const heroBg = Color(0xFFF0F0EE);
    const heroInk = Color(0xFF000000);
    const heroInkMuted = Color(0xB3000000);
    const heroHairline = Color(0x1F000000);

    final buildMode = kReleaseMode
        ? 'RELEASE'
        : (kProfileMode ? 'PROFILE' : 'DEBUG');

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
                  'DEVELOPER · CACHE',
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
                  buildMode,
                  style: typography.monoBadge.copyWith(color: heroInk),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Text(
            '${_entries.length} keys · ${_formatBytes(_totalBytes)}',
            style: typography.displayLarge.copyWith(
              fontSize: 22,
              color: heroInk,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'App v${MeasurementService.defaultAppVersion} local SharedPreferences store',
            style: typography.bodySecondary.copyWith(color: heroInkMuted),
          ),
        ],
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
      appBar: AppBar(
        title: const Text('Developer Cache'),
        actions: [
          NiyataIconButton(
            icon: NiyataIcons.sync,
            tooltip: 'Refresh cache',
            onPressed: _isLoading ? null : _loadEntries,
          ),
          SizedBox(width: spacing.xs),
        ],
      ),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          _buildSummaryCard(context),
          SizedBox(height: spacing.xl),
          const SectionHeader(title: 'Targeted Cache Actions'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.premium,
                title: 'Clear Entitlement Cache',
                subtitle: 'Remove offline Plus verification snapshots',
                showChevron: true,
                onTap: () => _confirmAndRun(
                  title: 'Clear entitlement cache?',
                  message:
                      'Removes cached Plus verification snapshots (entitlement_cache_v1_*).',
                  confirmLabel: 'Clear',
                  action: (prefs) =>
                      _removeKeysByPrefix(prefs, ['entitlement_cache_v1_']),
                  doneMessage: 'Entitlement cache cleared.',
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.timer,
                title: 'Clear Timer State',
                subtitle: 'Remove persisted timer session and end time',
                showChevron: true,
                onTap: () => _confirmAndRun(
                  title: 'Clear timer state?',
                  message: 'Removes persisted timer_* keys.',
                  confirmLabel: 'Clear',
                  action: (prefs) => _removeKeysByPrefix(prefs, ['timer_']),
                  doneMessage: 'Timer state cleared.',
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.analytics,
                title: 'Clear Measurement Cache',
                subtitle: 'Reset installation ID and ping timestamps',
                showChevron: true,
                onTap: () => _confirmAndRun(
                  title: 'Clear measurement cache?',
                  message: 'Removes analytics_* keys.',
                  confirmLabel: 'Clear',
                  action: (prefs) => _removeKeysByPrefix(prefs, ['analytics_']),
                  doneMessage: 'Measurement cache cleared.',
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.bookmark,
                title: 'Clear Presets & Profiles',
                subtitle: 'Remove saved focus presets and appearance profiles',
                showChevron: true,
                onTap: () => _confirmAndRun(
                  title: 'Clear presets & profiles?',
                  message:
                      'Removes all saved focus presets and clock appearance profiles.',
                  confirmLabel: 'Clear',
                  action: (prefs) => _removeKeysByPrefix(prefs, [
                    'pref_focus_presets_v1',
                    'pref_selected_focus_preset_id',
                    'pref_clock_appearance_profiles_v1',
                    'pref_selected_clock_appearance_profile_id',
                  ]),
                  doneMessage: 'Presets & appearance profiles cleared.',
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.compass,
                title: 'Reset Onboarding Flags',
                subtitle: 'Re-show welcome tour and notification hint',
                showChevron: true,
                onTap: () => _confirmAndRun(
                  title: 'Reset onboarding flags?',
                  message:
                      'Clears seenTutorial and notification permission hint flags.',
                  confirmLabel: 'Reset',
                  action: (prefs) => _removeKeysByPrefix(prefs, [
                    'seenTutorial',
                    'pref_notification_permission_hint_shown',
                  ]),
                  doneMessage: 'Onboarding flags reset.',
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.lg),
          NiyataButton(
            label: 'Clear All Local Cache',
            icon: NiyataIcons.delete,
            variant: NiyataButtonVariant.destructive,
            expand: true,
            onPressed: () => _confirmAndRun(
              title: 'Clear all local cache?',
              message:
                  'This clears every key in SharedPreferences, including preferences, presets, profiles, and cached entitlement.',
              confirmLabel: 'Clear All',
              action: (prefs) => prefs.clear(),
              doneMessage: 'All local cache cleared.',
            ),
          ),
          SizedBox(height: spacing.xl),
          SectionHeader(
            title: 'Stored Keys',
            trailing: NiyataBadge(
              label: '${_entries.length}',
              tone: NiyataBadgeTone.subtle,
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: LoadingState(message: 'Reading local cache...'),
            )
          else if (_error != null)
            NiyataCard(
              strongBorder: true,
              child: Text(_error!, style: typography.bodySecondary),
            )
          else if (_entries.isEmpty)
            const EmptyState(
              icon: NiyataIcons.info,
              title: 'Cache is empty',
              message: 'No keys are currently stored in SharedPreferences.',
            )
          else
            NiyataGroup(
              children: [
                for (final entry in _entries)
                  NiyataListTile(
                    title: entry.key,
                    subtitle: entry.preview,
                    trailingValue:
                        '${entry.typeLabel} · ${_formatBytes(entry.bytes)}',
                    showChevron: true,
                    onTap: () => _inspectEntry(entry),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CacheEntry {
  final String key;
  final String typeLabel;
  final String preview;
  final int bytes;
  final bool isSensitive;

  const _CacheEntry({
    required this.key,
    required this.typeLabel,
    required this.preview,
    required this.bytes,
    required this.isSensitive,
  });
}
