import 'package:flutter/material.dart';

import '../../core/engine/insight.dart';
import '../../core/engine/turn_result.dart';

/// The pop-up after each turn: what happened by luck, and what it teaches.
/// [noEventsText] is shown when nothing happened by luck (e.g. "A quiet night").
Future<void> showTurnResultSheet(
  BuildContext context,
  TurnResult result, {
  required String title,
  String noEventsText = 'Nothing unexpected happened',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _TurnResultSheet(result: result, title: title, noEventsText: noEventsText),
  );
}

class _TurnResultSheet extends StatelessWidget {
  const _TurnResultSheet({required this.result, required this.title, required this.noEventsText});

  final TurnResult result;
  final String title;
  final String noEventsText;

  static IconData _icon(InsightKind k) => switch (k) {
    InsightKind.info => Icons.info_outline,
    InsightKind.good => Icons.thumb_up_alt_outlined,
    InsightKind.warning => Icons.warning_amber,
    InsightKind.concept => Icons.lightbulb_outline,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // Keep the Continue button above the phone's gesture bar / nav buttons.
    // A bottom sheet draws behind the system bar on edge-to-edge Android, so
    // we add the bar's height (plus a little gap) to the bottom padding.
    final media = MediaQuery.of(context);
    final bottomBar = [media.viewPadding.bottom, media.systemGestureInsets.bottom].reduce((a, b) => a > b ? a : b);
    return SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomBar),
          children: [
            Text(title, style: text.titleLarge),
            const SizedBox(height: 12),
            if (result.events.isEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.check_circle_outline),
                title: Text(noEventsText),
              ),
            for (final e in result.events)
              Card(
                color: scheme.tertiaryContainer,
                child: ListTile(
                  leading: Icon(Icons.bolt, color: scheme.onTertiaryContainer),
                  title: Text(e.title, style: TextStyle(color: scheme.onTertiaryContainer)),
                  subtitle: Text(e.description, style: TextStyle(color: scheme.onTertiaryContainer)),
                ),
              ),
            for (final i in result.insights) ...[
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_icon(i.kind)),
                title: Text(i.title),
                subtitle: Text(i.body),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Continue')),
          ],
        ),
      ),
    );
  }
}
