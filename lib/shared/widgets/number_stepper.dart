import 'package:flutter/material.dart';

/// A row with a label and − / + buttons to pick a whole number,
/// e.g. "Fishing  [−] 3 [+]". Buttons are 48 dp for easy tapping.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 100,
    this.subtitle,
    this.icon,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  /// Small hint under the label, e.g. "2 food per hour".
  final String? subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$label: $value',
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon), const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: text.titleSmall),
                if (subtitle != null) Text(subtitle!, style: text.bodySmall),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Less $label',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40),
            child: Text('$value', textAlign: TextAlign.center, style: text.titleLarge, maxLines: 1, softWrap: false),
          ),
          IconButton.filledTonal(
            tooltip: 'More $label',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
