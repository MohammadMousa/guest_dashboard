import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// The brass key tag that stands for the product.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 38});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _KeyTagPainter());
}

class _KeyTagPainter extends CustomPainter {
  const _KeyTagPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9, 3, 22, 34),
        const Radius.circular(7),
      ),
      Paint()..color = Brand.brass,
    );
    canvas.drawCircle(const Offset(20, 11), 3.4, Paint()..color = Brand.ink);
    final stroke = Paint()
      ..color = Brand.ink
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(15, 22), const Offset(25, 22), stroke);
    canvas.drawLine(const Offset(15, 27), const Offset(21, 27), stroke);
  }

  @override
  bool shouldRepaint(_KeyTagPainter old) => false;
}

/// A serif section title, an optional note, and a hairline to the end of the row.
class SectionHeading extends StatelessWidget {
  final String title;
  final String? note;
  const SectionHeading({super.key, required this.title, this.note});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 32, bottom: 14),
    child: LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.5),
            child: Text(title, style: Brand.display(context, size: 26)),
          ),
          if (note != null) ...[
            const SizedBox(width: 14),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.35),
              child: Text(
                note!,
                style: const TextStyle(color: Brand.muted, fontSize: 13),
              ),
            ),
          ],
          const SizedBox(width: 14),
          const Expanded(child: Divider(height: 1)),
        ],
      ),
    ),
  );
}

/// Children in equal-width columns; those sharing a row also share its height.
class EvenGrid extends StatelessWidget {
  /// How many columns to use at a given width.
  final int Function(double width) columns;
  final List<Widget> children;
  final double gap;
  const EvenGrid({
    super.key,
    required this.columns,
    required this.children,
    this.gap = 14,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final count = columns(box.maxWidth);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var start = 0; start < children.length; start += count) ...[
            if (start > 0) SizedBox(height: gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = start; i < start + count; i++) ...[
                    if (i > start) SizedBox(width: gap),
                    Expanded(
                      child: i < children.length
                          ? children[i]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// "Label ........ value", as on a front-desk folio.
class LedgerLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const LedgerLine({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _DotsPainter())),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                // Covers the dots, so they only show in the gap after the text.
                child: ColoredBox(
                  color: Brand.card,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Text(label, style: const TextStyle(fontSize: 13.5)),
                  ),
                ),
              ),
            ),
            ColoredBox(
              color: Brand.card,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Text(
                  value,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: valueColor ?? Brand.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x4D10291F);
    for (var x = 1.0; x < size.width; x += 5) {
      canvas.drawCircle(Offset(x, size.height - 5), 0.9, paint);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => false;
}
