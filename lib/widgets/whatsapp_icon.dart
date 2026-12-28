import 'package:flutter/material.dart';

class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({
    super.key,
    this.size = 22,
    this.bubbleColor = Colors.white,
    this.handsetColor = const Color(0xFF168A5B),
  });

  final double size;
  final Color bubbleColor;
  final Color handsetColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WhatsAppIconPainter(
          bubbleColor: bubbleColor,
          handsetColor: handsetColor,
        ),
      ),
    );
  }
}

class _WhatsAppIconPainter extends CustomPainter {
  const _WhatsAppIconPainter({
    required this.bubbleColor,
    required this.handsetColor,
  });

  final Color bubbleColor;
  final Color handsetColor;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    canvas.save();
    canvas.scale(scale);

    final bubblePaint = Paint()..color = bubbleColor;
    final bubble = Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 11), radius: 9))
      ..moveTo(5.5, 16.8)
      ..lineTo(4, 21)
      ..lineTo(9, 18.7)
      ..close();
    canvas.drawPath(bubble, bubblePaint);

    final handsetPaint = Paint()
      ..color = handsetColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final handset = Path()
      ..moveTo(8.1, 6.8)
      ..cubicTo(7.5, 6.5, 6.8, 7.2, 7, 8.1)
      ..cubicTo(7.6, 11.6, 10.4, 14.4, 13.9, 15)
      ..cubicTo(14.8, 15.2, 15.5, 14.5, 15.2, 13.7)
      ..lineTo(14.4, 12.2)
      ..lineTo(12.6, 13)
      ..cubicTo(11.4, 12.5, 10.5, 11.6, 10, 10.4)
      ..lineTo(10.8, 8.6)
      ..close();
    canvas.drawPath(handset, handsetPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WhatsAppIconPainter oldDelegate) =>
      bubbleColor != oldDelegate.bubbleColor ||
      handsetColor != oldDelegate.handsetColor;
}
