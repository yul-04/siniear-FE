import 'package:flutter/material.dart';
import '../tokens.dart';

/// A single row of filters that remains swipeable as labels and text size grow.
class SiniearFilterRow extends StatelessWidget {
  const SiniearFilterRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) const SizedBox(width: SiniearSpacing.small),
          children[index],
        ],
      ],
    ),
  );
}
