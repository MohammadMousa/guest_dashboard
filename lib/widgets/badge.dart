import 'package:flutter/material.dart';

/// Colour is never the only signal: each badge also has an icon and a word.
class StatusBadge extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const StatusBadge({
    super.key,
    required this.color,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

const badgeGreen = Color(0xFF245C3F);
const badgeAmber = Color(0xFF855C1C);
const badgeRed = Color(0xFF94402B);
const badgeBlue = Color(0xFF2B4C6F);
const badgeGrey = Color(0xFF55594F);
