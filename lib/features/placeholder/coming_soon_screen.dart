import 'package:flutter/material.dart';

/// Stand-in for screens built in later sprints (Concept Intro, Data Detective, Glossary).
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.sprint, this.child});

  final String title;
  final String sprint;

  /// Optional extra content, e.g. a "Start game" button on the intro placeholder.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.construction, size: 48),
              const SizedBox(height: 12),
              Text('Coming in sprint $sprint', style: text.titleMedium),
              if (child != null) ...[const SizedBox(height: 24), child!],
            ],
          ),
        ),
      ),
    );
  }
}
