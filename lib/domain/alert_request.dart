import 'dart:convert';

import 'json.dart';

/// Longest request text.
const int maxRequestLength = 1000;
const int _fields = 5;
const int _ends = 2;

/// An alert that keeps running after the screen is closed.
sealed class AlertRequest {
  /// Creates an [AlertRequest].
  const new();

  /// The request as JSON.
  Map<String, Object> toJson();

  /// The request as text.
  String encode() => jsonEncode(toJson());

  /// Null when the text is not a request.
  static AlertRequest? decode(String text) {
    if (text.length > maxRequestLength) {
      return null;
    }
    final Object? json = tryDecodeJson(text);
    if (json is! Map<String, Object?>) {
      return null;
    }
    final AlertRequest? request = _read(json);
    assert(text.length <= maxRequestLength, 'a short request');
    assert(request == null || request.toJson().isNotEmpty, 'readable');
    return request;
  }

  static AlertRequest? _read(Map<String, Object?> json) {
    assert(json.keys.every((k) => k.isNotEmpty), 'named fields');
    assert(json.length <= _fields, 'no unknown fields');
    final Object? stop = json['stop'];
    final Object? service = json['service'];
    final Object? number = json['number'];
    final Object? extra = json['extra'];
    return switch (json['type']) {
      'arrival' when stop is String && service is String && number is int =>
        ArrivalRequest(stop, service, number),
      'leave' when stop is String && service is String && number is int =>
        LeaveRequest(stop, service, number),
      'ride' when service is String && number is int && extra is List =>
        RideRequest._read(service, number, extra),
      'widget' when stop is String => WidgetRequest(stop),
      _ => null,
    };
  }
}

/// Tell the rider when a bus is [leadMinutes] away.
class ArrivalRequest extends AlertRequest {
  /// Creates an [ArrivalRequest].
  const new(this.stopCode, this.service, this.leadMinutes)
    : assert(stopCode.length > 0, 'stopCode is given'),
      assert(leadMinutes > 0, 'leadMinutes is positive');

  /// Code of the stop.
  final String stopCode;

  /// Service number.
  final String service;

  /// Minutes before arrival.
  final int leadMinutes;

  @override
  Map<String, Object> toJson() => {
    'type': 'arrival',
    'stop': stopCode,
    'service': service,
    'number': leadMinutes,
  };
}

/// Tell the rider when to set off, given the walking time to the stop.
class LeaveRequest extends AlertRequest {
  /// Creates a [LeaveRequest].
  const new(this.stopCode, this.service, this.walkSeconds)
    : assert(stopCode.length > 0, 'stopCode is given'),
      assert(walkSeconds >= 0, 'walkSeconds is not negative');

  /// Code of the stop.
  final String stopCode;

  /// Service number.
  final String service;

  /// Walking time to the stop.
  final int walkSeconds;

  @override
  Map<String, Object> toJson() => {
    'type': 'leave',
    'stop': stopCode,
    'service': service,
    'number': walkSeconds,
  };
}

/// Tell the rider when to get off.
class RideRequest extends AlertRequest {
  /// Creates a [RideRequest].
  const new(
    this.service,
    this.direction,
    this.boardIndex,
    this.alightIndex,
  ) : assert(direction > 0, 'direction is positive'),
      assert(boardIndex >= 0, 'boardIndex is not negative'),
      assert(alightIndex > boardIndex, 'alightIndex is after boardIndex');

  static RideRequest? _read(
    String service,
    int direction,
    List<Object?> stops,
  ) {
    assert(service != '', 'a service');
    assert(stops.length <= _ends, 'two positions');
    final Object? board = stops.firstOrNull;
    final Object? alight = stops.lastOrNull;
    if (board is! int || alight is! int || direction < 1) {
      return null;
    }
    if (board < 0 || alight <= board) {
      return null;
    }
    return RideRequest(service, direction, board, alight);
  }

  /// Service number.
  final String service;

  /// Direction of the service.
  final int direction;

  /// Position of the boarding stop.
  final int boardIndex;

  /// Position of the stop to get off.
  final int alightIndex;

  @override
  Map<String, Object> toJson() => {
    'type': 'ride',
    'service': service,
    'number': direction,
    'extra': [boardIndex, alightIndex],
  };
}

/// Refresh the home screen widget once.
class WidgetRequest extends AlertRequest {
  /// Creates a [WidgetRequest].
  const new(this.stopCode) : assert(stopCode.length > 0, 'stopCode is given');

  /// Code of the stop.
  final String stopCode;

  @override
  Map<String, Object> toJson() => {'type': 'widget', 'stop': stopCode};
}
