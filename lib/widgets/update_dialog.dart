import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:mosix/constants/app_info.dart';
import 'package:mosix/services/release_notes.dart';
import 'package:mosix/services/update_checker.dart';
import 'package:mosix/services/update_download.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/utils/string_utils.dart';
import 'package:mosix/widgets/app_alert_dialog.dart';
import 'package:mosix/widgets/app_action_button.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/app_progress_indicator.dart';
import 'package:mosix/widgets/settings_group.dart'
    show materialRefreshedLayout;
import 'package:mosix/widgets/desktop/desktop_alert_panel.dart';
import 'package:mosix/widgets/desktop/desktop_push_button.dart';
import 'package:mosix/widgets/eased_size.dart';
import 'package:mosix/widgets/update_sheet.dart';
import 'package:mosix/theme/mosix_theme.dart';

/// A new version in the Mosix style and on a TV; the Material style has the
/// `UpdateSheet`.
class UpdateDialog extends StatefulWidget {
  final UpdateInfo updateInfo;
  final VoidCallback onDismiss;
  final VoidCallback onDisableUpdates;

<<<<<<< HEAD
=======
  /// When true the dialog cannot be dismissed: the installed version is too
  /// many releases behind and updating is mandatory.
  final bool forced;

  /// Starts the download at once, for a notice whose Download was pressed.
  final bool startNow;

>>>>>>> theirs
  const UpdateDialog({
    super.key,
    required this.updateInfo,
    required this.onDismiss,
    required this.onDisableUpdates,
<<<<<<< HEAD
=======
    this.forced = false,
    this.startNow = false,
>>>>>>> theirs
  });

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  /// The dialog on screen, which the buttons of update notices reach.
  static _UpdateDialogState? _open;

  final _download = UpdateDownload.instance;
  bool _installing = false;

  @override
  void initState() {
    super.initState();
    _open = this;
    _download.addListener(_changed);
    if (widget.startNow) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goOn());
    }
  }

  @override
  void dispose() {
    _download.removeListener(_changed);
    if (_open == this) _open = null;
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Does what comes next: downloads, tries again, or installs.
  void _goOn() {
    if (!mounted || _isDownloading || _desktopFinish != null) return;
    unawaited(_downloadAndInstall());
  }

  UpdatePhase get _phase => _download.phaseOf(widget.updateInfo.version);
  bool get _isDownloading => _installing || _phase == UpdatePhase.downloading;
  double get _progress => _download.share ?? 0;
  String get _statusText => _installing
      ? context.l10n.updateStartingInstaller
      : _download.total <= 0
      ? context.l10n.updateStartingDownload
      : '${formatMegabytes(_download.received)} / '
            '${formatMegabytes(_download.total)} MB';

  /// Why the last attempt failed. Shown in the dialog, as a page message
  /// would sit behind it.
  String? _notice;

  /// Room for a release's written notes; a bare commit list is cut here.
  static const int _changelogLimit = 8096;
  static final RegExp _sectionPattern = RegExp(r'^#{1,3}\s*(.+)$');
  static final RegExp _listPattern = RegExp(r'^[-*]\s+(.+)$');

  /// Set once a desktop update needs one more step from the user: quitting
  /// (macOS) or restarting (Linux AppImage).
  _DesktopFinish? _desktopFinish;

  bool get _opensReleasePage {
    final info = widget.updateInfo;
    if (info.installKind == UpdateInstallKind.apk) {
      return info.apkDownloadUrl == null;
    }
    return !info.hasDesktopPackage;
  }

  Future<void> _openReleasePage() async {
    setState(() => _notice = null);
    final uri = Uri.tryParse(widget.updateInfo.downloadUrl);
    var opened = false;
    try {
      opened =
          uri != null &&
          await canLaunchUrl(uri) &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    if (!opened) {
      setState(() => _notice = context.l10n.announcementUnableToOpenLink);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _downloadAndInstall() async {
    if (_opensReleasePage) {
      await _openReleasePage();
      return;
    }
    setState(() => _notice = null);
    if (_phase != UpdatePhase.ready) await _download.start(widget.updateInfo);
    if (!mounted) return;
    if (_phase == UpdatePhase.ready) {
      await _install();
    } else if (_phase == UpdatePhase.failed) {
      setState(() => _notice = context.l10n.updateFailedMessage);
    }
  }

  Future<void> _install() async {
    final kind = widget.updateInfo.installKind;
    if (kind == UpdateInstallKind.apk) {
      // A mandatory dialog stays up behind the installer, so backing out of
      // the install cannot bypass it.
      if (!widget.forced) Navigator.pop(context);
      await _download.apply();
      return;
    }
    setState(() => _installing = true);
    try {
<<<<<<< HEAD
      filePath = await ApkDownloader.downloadApk(
        url: apkUrl,
        version: widget.updateInfo.version,
        expectedSha256: widget.updateInfo.apkSha256,
        onProgress: (received, total) {
          if (mounted) {
            setState(() {
              _progress = total > 0 ? received / total : 0;
              final receivedMB = formatMegabytes(received);
              final totalMB = formatMegabytes(total);
              _statusText = '$receivedMB / $totalMB MB';
            });
          }
          progressNotifications.update(received, total);
        },
      );
    } finally {
      await progressNotifications.finish();
      await notificationService.endBackgroundWork(
        NotificationService.updateDownloadWorkKind,
      );
    }

    if (filePath != null) {
      await notificationService.cancelUpdateNotification();

      await notificationService.showUpdateDownloadComplete(
        version: widget.updateInfo.version,
      );

      if (mounted) {
        Navigator.pop(context);
      }

      await ApkDownloader.installApk(filePath);
    } else {
      await notificationService.cancelUpdateNotification();

      await notificationService.showUpdateDownloadFailed();

      if (mounted) {
        setState(() {
          _isDownloading = false;
          _statusText = context.l10n.updateDownloadFailed;
          _notice = context.l10n.updateFailedMessage;
        });
      }
    }
  }

  Future<void> _downloadAndInstallDesktop() async {
    final info = widget.updateInfo;
    final updater = DesktopUpdater();
    setState(() {
      _isDownloading = true;
      _progress = 0;
      _statusText = context.l10n.updateStartingDownload;
      _notice = null;
    });

    try {
      final file = await updater.download(
        info,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _progress = total > 0 ? received / total : 0;
            _statusText =
                '${formatMegabytes(received)} / ${formatMegabytes(total)} MB';
          });
        },
      );
      if (!mounted) return;

      switch (info.installKind) {
=======
      await _download.apply();
      switch (kind) {
        // The installer waits for this process to close its files.
>>>>>>> theirs
        case UpdateInstallKind.windowsInstaller:
          await _download.leave();
        case UpdateInstallKind.linuxAppImage:
          _desktopFinish = _DesktopFinish.restart;
        case _:
          _desktopFinish = _DesktopFinish.quit;
      }
    } catch (_) {
      if (mounted) _notice = context.l10n.updateFailedMessage;
    }
    if (mounted) setState(() => _installing = false);
  }

  String _primaryLabel(BuildContext context) => switch (_desktopFinish) {
    _DesktopFinish.restart => context.l10n.updateRestartNow,
    _DesktopFinish.quit => context.l10n.updateQuitApp,
    null =>
      _opensReleasePage
          ? context.l10n.updateViewRelease
          : context.l10n.updateDownloadInstall,
  };

  VoidCallback get _primaryAction =>
      _desktopFinish != null ? _download.leave : _downloadAndInstall;

  void _later() {
    widget.onDismiss();
    Navigator.pop(context);
  }

  void _dontRemind() {
    widget.onDisableUpdates();
    Navigator.pop(context);
  }

  /// A column that moves to its new height when the prompt says something
  /// else, instead of jumping there.
  Widget _eased(List<Widget> children) => EasedSize(
    child: SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );

  /// A Mosix computer shows the update as an alert panel: the app mark, a
  /// small title and note, the notes in a thin-bordered box and push buttons.
  Widget _buildDesktopPanel(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      fontSize: 11,
      color: colorScheme.onSurfaceVariant,
    );
    final border = Border.all(
      color: colorScheme.onSurface.withValues(alpha: 0.15),
    );
    final Widget body;
    if (_isDownloading) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.updateDownloading, style: small),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: AppProgressIndicator.linear(
              value: _progress,
              minHeight: 4,
              trackColor: colorScheme.onSurface.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text(_statusText, style: small)),
              Text('${(_progress * 100).toInt()}%', style: small),
            ],
          ),
        ],
      );
    } else if (_desktopFinish != null) {
      body = Text(
        _desktopFinish == _DesktopFinish.restart
            ? context.l10n.updateReadyToRestart
            : context.l10n.updateMacInstallHint,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 12,
          color: colorScheme.onSurface,
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.updateWhatsNew,
            style: small?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 180),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: border,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  _formatChangelog(
                    widget.updateInfo.changelog,
                    context.l10n.updateSeeReleaseNotes,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    height: 1.4,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    final versions =
        'v${AppInfo.displayVersion} → v${widget.updateInfo.version}';
    return PopScope(
      child: DesktopAlertPanel(
        icon: const DesktopAlertAppMark(),
        title: context.l10n.updateAvailable,
        message: '${context.l10n.updateNewVersionReady}\n$versions',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
<<<<<<< HEAD
            body,
            if (!_isDownloading && _notice != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _notice!,
                  style: small?.copyWith(color: colorScheme.error),
=======
            if (widget.forced) ...[
              Text(versions, style: small),
              const SizedBox(height: 12),
            ],
            _eased([
              body,
              if (!_isDownloading && _notice != null) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _notice!,
                    style: small?.copyWith(color: colorScheme.error),
                  ),
>>>>>>> theirs
                ),
              ],
            ]),
          ],
        ),
        leadingActions: [
          if (!_isDownloading && _desktopFinish == null)
            DesktopPushButton(
              label: context.l10n.updateDontRemind,
              onPressed: _dontRemind,
            ),
        ],
        actions: [
          if (_isDownloading) ...[
            DesktopPushButton(
              label: context.l10n.dialogCancel,
              onPressed: () => Navigator.pop(context),
            ),
          ] else ...[
            DesktopPushButton(
              label: context.l10n.updateLater,
              onPressed: _later,
            ),
            DesktopPushButton(
              accent: true,
              label: _primaryLabel(context),
              onPressed: _primaryAction,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Closing it mid-download stops the download, whether by Cancel, Escape
    // or a click beside it; a required update cannot be closed.
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _download.stop();
      },
      child: _buildDialog(context),
    );
  }

  Widget _buildDialog(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (isDesktopPlatform && context.isMosix) {
      return _buildDesktopPanel(context);
    }
    final notice = Text(
      widget.forced
          ? context.l10n.updateRequiredNotice(widget.updateInfo.releasesBehind)
          : context.l10n.updateNewVersionReady,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: widget.forced ? colorScheme.error : colorScheme.onSurfaceVariant,
      ),
    );
    final title = Text(
      widget.forced
          ? context.l10n.updateRequiredTitle
          : context.l10n.updateAvailable,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
    );

    return PopScope(
      canPop: true,
      child: AppDialogSurface(
        backgroundColor: colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          // Keeps the changelog column readable on tablets/landscape.
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _eased([
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.system_update_rounded,
                      color: colorScheme.onPrimaryContainer,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, const SizedBox(height: 2), notice],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                // Material's version chips carry their own containers, so
                // the row is not boxed a second time.
                decoration: context.isMosix
                    ? BoxDecoration(
                        color: MosixTheme.controlFill(context),
                        borderRadius: BorderRadius.circular(16),
                      )
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: _VersionChip(
                        version: AppInfo.displayVersion,
                        label: context.l10n.updateCurrent,
                        colorScheme: colorScheme,
                      ),
                    ),
<<<<<<< HEAD
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.updateAvailable,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.updateNewVersionReady,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
=======
                    const SizedBox(width: 12),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: _VersionChip(
                        version: widget.updateInfo.version,
                        label: context.l10n.updateNew,
                        colorScheme: colorScheme,
                        isNew: true,
>>>>>>> theirs
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (_isDownloading) ...[
                Container(
                  padding: context.isMosix
                      ? const EdgeInsets.all(16)
                      : EdgeInsets.zero,
                  decoration: context.isMosix
                      ? BoxDecoration(
                          color: MosixTheme.controlFill(context),
                          borderRadius: BorderRadius.circular(16),
                        )
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AppLoadingIndicator(
                            size: 20,
                            strokeWidth: 2,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            context.l10n.updateDownloading,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: AppProgressIndicator.linear(
                          value: _progress,
                          minHeight: 6,
                          trackColor: colorScheme.surfaceContainerHighest,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _statusText,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          Text(
                            '${(_progress * 100).toInt()}%',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ] else if (_desktopFinish != null) ...[
                Text(
                  _desktopFinish == _DesktopFinish.restart
                      ? context.l10n.updateReadyToRestart
                      : context.l10n.updateMacInstallHint,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ] else ...[
                Text(
                  context.l10n.updateWhatsNew,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 180),
                  // The scroll well uses the next tonal step above the
                  // dialog surface.
                  decoration: BoxDecoration(
                    color: context.isMosix
                        ? MosixTheme.controlFill(context)
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _formatChangelog(
                        widget.updateInfo.changelog,
                        context.l10n.updateSeeReleaseNotes,
                      ),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(height: 1.5),
                    ),
                  ),
                ),
              ],
              if (!_isDownloading && _notice != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _notice!,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: colorScheme.error),
                  ),
                ),
              ],
              const SizedBox(height: 24),

<<<<<<< HEAD
                if (_isDownloading)
                  SizedBox(
                    width: double.infinity,
                    child: AppDialogAction(
                      outlined: true,
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(context.l10n.dialogCancel),
                    ),
                  )
                else
                  Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: AppActionButton(
                          onPressed: _desktopFinish != null
                              ? _finishDesktopUpdate
                              : _downloadAndInstall,
                          icon: Icon(switch (_desktopFinish) {
                            _DesktopFinish.restart => Icons.restart_alt_rounded,
                            _DesktopFinish.quit => Icons.exit_to_app_rounded,
                            null =>
                              _opensReleasePage
                                  ? Icons.open_in_new_rounded
                                  : Icons.download_rounded,
                          }, size: 20),
                          label: Text(switch (_desktopFinish) {
                            _DesktopFinish.restart =>
                              context.l10n.updateRestartNow,
                            _DesktopFinish.quit => context.l10n.updateQuitApp,
                            null =>
                              _opensReleasePage
                                  ? context.l10n.updateViewRelease
                                  : context.l10n.updateDownloadInstall,
                          }),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
=======
              if (_isDownloading)
                SizedBox(
                  width: double.infinity,
                  child: widget.forced
                      ? const SizedBox.shrink()
                      : AppDialogAction(
                          outlined: true,
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
>>>>>>> theirs
                          ),
                          child: Text(context.l10n.dialogCancel),
                        ),
                )
              else
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: AppActionButton(
                        onPressed: _primaryAction,
                        icon: Icon(switch (_desktopFinish) {
                          _DesktopFinish.restart => Icons.restart_alt_rounded,
                          _DesktopFinish.quit => Icons.exit_to_app_rounded,
                          null =>
                            _opensReleasePage
                                ? Icons.open_in_new_rounded
                                : Icons.download_rounded,
                        }, size: 20),
                        label: Text(_primaryLabel(context)),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
<<<<<<< HEAD
                      const SizedBox(height: 8),
=======
                    ),
                    if (!widget.forced) const SizedBox(height: 8),
                    if (!widget.forced)
>>>>>>> theirs
                      Row(
                        children: [
                          Expanded(
                            child: AppDialogAction(
                              onPressed: () {
                                widget.onDisableUpdates();
                                Navigator.pop(context);
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
<<<<<<< HEAD
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
=======
>>>>>>> theirs
                              ),
                              child: Text(
                                context.l10n.updateDontRemind,
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: AppDialogAction(
                              outlined: true,
                              onPressed: () {
                                widget.onDismiss();
                                Navigator.pop(context);
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
<<<<<<< HEAD
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
=======
>>>>>>> theirs
                                ),
                              ),
                              child: Text(context.l10n.updateLater),
                            ),
                          ),
                        ],
                      ),
<<<<<<< HEAD
                    ],
                  ),
              ],
            ),
=======
                  ],
                ),
            ]),
>>>>>>> theirs
          ),
        ),
      ),
    );
  }

  String _formatChangelog(String changelog, String emptyFallback) {
    final formattedLines = <String>[];

    for (var line in ReleaseNotes.linesOf(changelog)) {
      line = line.trim();
      if (line.isEmpty) continue;

      final sectionMatch = _sectionPattern.firstMatch(line);
      if (sectionMatch != null) {
        final section = sectionMatch.group(1)?.trim();
        if (section != null && section.isNotEmpty) {
          if (formattedLines.isNotEmpty) formattedLines.add('');
          formattedLines.add(section);
        }
        continue;
      }

      final listMatch = _listPattern.firstMatch(line);
      if (listMatch != null) {
        formattedLines.add('• ${ReleaseNotes.plain(listMatch.group(1)!)}');
      }
    }

    var formatted = formattedLines.join('\n').trim();
    if (formatted.length > _changelogLimit) {
      formatted = '${formatted.substring(0, _changelogLimit)}...';
    }

    return formatted.isEmpty ? emptyFallback : formatted;
  }
}

enum _DesktopFinish { quit, restart }

class _VersionChip extends StatelessWidget {
  final String version;
  final String label;
  final ColorScheme colorScheme;
  final bool isNew;

  const _VersionChip({
    required this.version,
    required this.label,
    required this.colorScheme,
    this.isNew = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: context.isMosix
                ? Colors.transparent
                : isNew
                ? colorScheme.primaryContainer
                : colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'v$version',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: context.isMosix && isNew
                  ? colorScheme.primary
                  : isNew
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSurfaceVariant,
              fontWeight: isNew ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tells of [updateInfo]. A [quiet] one on a Material computer is a small
/// card in the window's corner first.
Future<void> showUpdateDialog(
  BuildContext context, {
  required UpdateInfo updateInfo,
  required VoidCallback onDisableUpdates,
<<<<<<< HEAD
=======
  bool forced = false,
  bool startNow = false,
  bool quiet = false,
>>>>>>> theirs
}) async {
  // The check at the start and a tapped notice can both come here.
  if (_UpdateDialogState._open case final open?) {
    if (startNow) open._goOn();
    return;
  }
  if (materialRefreshedLayout(context)) {
    return showUpdateSheet(
      context,
      info: updateInfo,
      forced: forced,
      startNow: startNow,
      quiet: quiet,
    );
  }
  return showAppDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) => UpdateDialog(
      updateInfo: updateInfo,
      onDismiss: () {},
      onDisableUpdates: onDisableUpdates,
<<<<<<< HEAD
=======
      forced: forced,
      startNow: startNow,
>>>>>>> theirs
    ),
  );
}

/// Installs [version] if its download is still at hand.
Future<bool> installReadyUpdate(String? version) async {
  final download = UpdateDownload.instance;
  if (version == null || download.phaseOf(version) != UpdatePhase.ready) {
    return false;
  }
  await download.apply();
  return true;
}
