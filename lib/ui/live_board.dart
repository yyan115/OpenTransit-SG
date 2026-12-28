import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'board_model.dart';
import 'services.dart';

/// Shows the arrivals of a stop and asks for new ones only while the screen is
/// visible and the app is in front.
class LiveBoard extends StatefulWidget {
  /// Creates a [LiveBoard].
  const new({
    required this.stopCode,
    required this.builder,
    this.active = true,
    super.key,
  });

  /// Code of the stop.
  final String stopCode;

  /// Draws the arrivals.
  final Widget Function(BuildContext context, BoardModel model) builder;

  /// Whether the arrivals are on screen.
  final bool active;

  @override
  State<LiveBoard> createState() => _LiveBoardState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('stopCode', stopCode))
      ..add(
        ObjectFlagProperty<
          Widget Function(BuildContext context, BoardModel model)
        >.has('builder', builder),
      )
      ..add(DiagnosticsProperty<bool>('active', active));
  }
}

class _LiveBoardState extends State<LiveBoard> {
  late BoardModel _model = _create();
  late final AppLifecycleListener _lifecycle;
  var _foreground = true;

  @override
  void initState() {
    assert(widget.stopCode.isNotEmpty, 'a stop');
    assert(_foreground, 'starts in front');
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _setForeground(shown: false),
      onShow: () => _setForeground(shown: true),
    );
  }

  @override
  void didChangeDependencies() {
    assert(context.mounted, 'on screen');
    assert(widget.stopCode.isNotEmpty, 'a stop');
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LiveBoard oldWidget) {
    assert(oldWidget.stopCode.isNotEmpty, 'a stop');
    assert(widget.stopCode.isNotEmpty, 'a stop');
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stopCode != widget.stopCode) {
      _model.dispose();
      _model = _create();
    }
    _sync();
  }

  BoardModel _create() {
    assert(context.mounted, 'on screen');
    assert(widget.stopCode.isNotEmpty, 'a stop');
    final AppServices services = AppScope.of(context).services;
    return BoardModel(
      services.data.arrivals,
      widget.stopCode,
      report: services.info.report,
    );
  }

  void _setForeground({required bool shown}) {
    assert(mounted, 'on screen');
    assert(widget.stopCode.isNotEmpty, 'a stop');
    _foreground = shown;
    _sync();
  }

  void _sync() {
    assert(mounted, 'on screen');
    assert(_model.stopCode == widget.stopCode, 'the model of the stop');
    final BoardModel model = _model;
    final bool current = ModalRoute.of(context)?.isCurrent ?? true;
    if (widget.active && current && _foreground) {
      model.start();
    } else {
      model.stop();
    }
  }

  @override
  void dispose() {
    assert(mounted, 'still on screen');
    assert(_model.stopCode == widget.stopCode, 'the model of the stop');
    _lifecycle.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(mounted, 'on screen');
    assert(_model.stopCode == widget.stopCode, 'the model of the stop');
    final BoardModel model = _model;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) => widget.builder(context, model),
    );
  }
}
