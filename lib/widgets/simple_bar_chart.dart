import 'package:flutter/material.dart';

/// Minimal bar chart with no external chart package - just enough to show
/// the dashboard's 6-month sales trend.
class SimpleBarChart extends StatelessWidget {
  final List<String> labels;
  final List<double> values;
  final Color color;
  final double height;

  const SimpleBarChart({
    super.key,
    required this.labels,
    required this.values,
    this.color = Colors.blue,
    this.height = 140,
  });

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return SizedBox(height: height, child: const Center(child: Text('No data')));
    }
    final maxValue = values.fold<double>(0, (m, v) => v > m ? v : m);
    final crowded = values.length > 8;
    final hPadding = crowded ? 1.0 : 4.0;
    final fontSize = crowded ? 9.0 : 11.0;

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(values.length, (i) {
          final value = values[i];
          final barHeight = maxValue <= 0 ? 4.0 : ((value / maxValue) * (height - 32)).clamp(4.0, height - 32);
          return Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: hPadding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: value == maxValue ? 1 : 0.55),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    i < labels.length ? labels[i] : '',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(fontSize: fontSize, color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
