import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/backup.dart';
import '../domain/settings.dart';
import '../l10n/app_localizations.dart';
import 'about_screen.dart';
import 'app_model.dart';
import 'services.dart';

/// Suggested backup file name.
const String backupFileName = 'opentransit-backup.json';

/// Suggested log file name.
const String logFileName = 'opentransit-log.txt';
const List<int> _leadChoices = [1, 2, 3, 5, 8, 10, 15, 20, 30];
const double _spacing = 12;

/// The settings of the app.
class SettingsScreen extends StatelessWidget {
  /// Creates a [SettingsScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    assert(AppScope.of(context).settings.leadMinutes > 0, 'a lead time');
    assert(context.mounted, 'on screen');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final AppSettings settings = app.settings;
    return Scaffold(
      appBar: AppBar(title: Text(text.settings)),
      body: ListView(
        children: [
          _theme(context),
          _lead(context),
          SwitchListTile(
            title: Text(text.wheelchairOnly),
            value: settings.wheelchairOnly,
            onChanged: (value) => unawaited(
              app.saveSettings(settings.copyWith(wheelchairOnly: value)),
            ),
          ),
          _action(context, Icons.upload_file, text.backup, _backup),
          _action(context, Icons.download, text.restore, _restore),
          _action(context, Icons.bug_report_outlined, text.saveLog, _saveLog),
          _action(context, Icons.info_outline, text.about, _about),
        ],
      ),
    );
  }

  Widget _theme(BuildContext context) {
    assert(context.mounted, 'on screen');

    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(_spacing),
      child: DropdownMenu<ThemeChoice>(
        label: Text(text.theme),
        initialSelection: app.settings.theme,
        onSelected: (choice) => unawaited(
          app.saveSettings(app.settings.copyWith(theme: choice)),
        ),
        dropdownMenuEntries: [
          DropdownMenuEntry(value: ThemeChoice.system, label: text.themeSystem),
          DropdownMenuEntry(value: ThemeChoice.light, label: text.themeLight),
          DropdownMenuEntry(value: ThemeChoice.dark, label: text.themeDark),
        ],
      ),
    );
  }

  Widget _lead(BuildContext context) {
    assert(context.mounted, 'on screen');
    assert(
      _leadChoices.every((m) => m >= minLeadMinutes && m <= maxLeadMinutes),
      'valid choices',
    );
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(_spacing),
      child: DropdownMenu<int>(
        label: Text(text.leadTime),
        initialSelection: app.settings.leadMinutes,
        onSelected: (minutes) => unawaited(
          app.saveSettings(app.settings.copyWith(leadMinutes: minutes)),
        ),
        dropdownMenuEntries: [
          for (final minutes in _leadChoices)
            DropdownMenuEntry(value: minutes, label: text.leadMinutes(minutes)),
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String label,
    Future<void> Function(BuildContext) run,
  ) {
    assert(label.isNotEmpty, 'a label');
    assert(context.mounted, 'on screen');
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => unawaited(run(context)),
    );
  }

  static Future<void> _backup(BuildContext context) async {
    assert(context.mounted, 'on screen');
    assert(
      AppScope.of(context).backupText().length <= maxBackupLength,
      'the backup can be read back',
    );
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool saved = await app.services.device.files.save(
      backupFileName,
      app.backupText(),
    );
    _say(messenger, saved ? text.backupDone : text.backupFailed);
  }

  static Future<void> _restore(BuildContext context) async {
    assert(context.mounted, 'on screen');

    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String? content = await app.services.device.files.open();
    if (content == null) {
      return;
    }
    final bool restored = await app.restore(content);
    _say(messenger, restored ? text.restoreDone : text.restoreFailed);
  }

  static Future<void> _saveLog(BuildContext context) async {
    assert(context.mounted, 'on screen');

    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String log = await app.services.info.readLog();
    assert(!log.contains('BusStopCode'), 'the log holds no requests');
    final bool saved = await app.services.device.files.save(logFileName, log);
    _say(messenger, saved ? text.logSaved : text.backupFailed);
  }

  static Future<void> _about(BuildContext context) =>
      Navigator.of(context).push(AboutScreen.route());

  static void _say(ScaffoldMessengerState messenger, String message) {
    assert(messenger.mounted, 'a messenger on screen');
    assert(message.isNotEmpty, 'a message');
    final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _ =
        messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
