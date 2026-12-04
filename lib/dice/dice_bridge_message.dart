import 'dart:convert';

enum DiceBridgeEvent { rollCompleted, rendererUnavailable }

class DiceBridgeMessage {
  DiceBridgeMessage._({
    required this.event,
    required this.requestId,
    required List<int> results,
    this.rendererTimedOut = false,
    this.finalFrameRendered = true,
  }) : results = List.unmodifiable(results);

  final DiceBridgeEvent event;
  final String requestId;
  final List<int> results;
  final bool rendererTimedOut;
  final bool finalFrameRendered;

  bool get rendererUnavailable =>
      event == DiceBridgeEvent.rendererUnavailable || !finalFrameRendered;

  static DiceBridgeMessage? parse(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final requestId = decoded['requestId'];
      if (requestId is! String || requestId.isEmpty) {
        return null;
      }

      if (decoded['type'] == 'error') {
        return DiceBridgeMessage._(
          event: DiceBridgeEvent.rendererUnavailable,
          requestId: requestId,
          results: const [],
          finalFrameRendered: false,
        );
      }

      if (decoded['event'] != 'rollCompleted') return null;
      final rawResults = decoded['results'];
      if (rawResults is! List || rawResults.any((value) => value is! int)) {
        return null;
      }
      final rendererTimedOut = decoded['rendererTimedOut'];
      if (rendererTimedOut != null && rendererTimedOut is! bool) return null;
      final rendererUnavailable = decoded['rendererUnavailable'];
      if (rendererUnavailable != null && rendererUnavailable is! bool) {
        return null;
      }
      final finalFrameRendered = rendererUnavailable != true;

      return DiceBridgeMessage._(
        event: !finalFrameRendered
            ? DiceBridgeEvent.rendererUnavailable
            : DiceBridgeEvent.rollCompleted,
        requestId: requestId,
        results: rawResults.cast<int>(),
        rendererTimedOut: rendererTimedOut == true,
        finalFrameRendered: finalFrameRendered,
      );
    } on FormatException {
      return null;
    }
  }
}
