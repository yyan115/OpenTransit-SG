import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'services.dart';

const double _spacing = 16;

/// Data sources, their licences and what the app does with data.
class AboutScreen extends StatelessWidget {
  /// Creates an [AboutScreen].
  const new({super.key});

  /// The route to this screen.
  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const AboutScreen());

  @override
  Widget build(BuildContext context) {
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final String today = DateFormat.yMMMd().format(app.services.info.clock());
    final List<String> notices = [
      text.independent,
      text.privacy,
      if (!app.services.info.isDemo) text.ltaNotice(today),
      text.osmNotice(app.mapDataDate),
      text.tileNotice,
    ];
    assert(notices.isNotEmpty, 'sources are named');
    assert(today.isNotEmpty, 'a date');
    return Scaffold(
      appBar: AppBar(title: Text(text.about)),
      body: ListView(
        padding: const EdgeInsets.all(_spacing),
        children: [
          Text(text.dataSources, style: Theme.of(context).textTheme.titleLarge),
          for (final notice in notices)
            Padding(
              padding: const EdgeInsets.only(top: _spacing),
              child: Text(notice),
            ),
          ListTile(
            title: Text(text.licences),
            onTap: () => showLicensePage(
              context: context,
              applicationName: text.appName,
            ),
          ),
        ],
      ),
    );
  }
}
