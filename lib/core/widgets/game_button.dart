import 'package:flutter/material.dart';

import '../constants/app_assets.dart';

class GameButton extends StatelessWidget {
  const GameButton({
    super.key,
    required this.text,
    required this.onTap,
    this.width = 155,
    this.isLoading = false,
    this.icon,
    this.backgroundTint,
    this.backgroundAsset = AppAssets.buttonBrush,
    this.splatterColor = const Color(0xFFFF8500),
    this.fontSize = 18,
  });

  final bool isLoading;
  final String text;
  final VoidCallback? onTap;
  final double width;
  final IconData? icon;
  final Color? backgroundTint;
  final String backgroundAsset;
  final Color splatterColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    // Preserve the source artwork's 152:39 aspect ratio at every button width.
    final height = width * 39 / 152;
    return Semantics(
      button: true,
      label: isLoading ? "$text, loading" : text,
      enabled: onTap != null && !isLoading,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onTap,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          borderRadius: BorderRadius.circular(height / 2),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (backgroundAsset == AppAssets.buttonBrush)
                  CustomPaint(
                      painter: _BrushPainter(backgroundTint ?? splatterColor))
                else
                  Image.asset(
                    backgroundAsset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    color: backgroundTint,
                    colorBlendMode:
                        backgroundTint != null ? BlendMode.srcIn : null,
                  ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLoading) ...[
                            const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white)),
                            const SizedBox(width: 6),
                          ],
                          if (!isLoading && icon != null) ...[
                            Icon(icon, size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            text.toUpperCase(),
                            style: TextStyle(
                              color: Colors.white,
                              fontFamily: 'Dirty Brush',
                              fontSize: fontSize,
                              height: 1,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0,
                              shadows: const [
                                Shadow(
                                  color: Color(0x66000000),
                                  offset: Offset(0, 1),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Resolution-independent brush shape, so buttons stay sharp on high-density screens.
class _BrushPainter extends CustomPainter {
  const _BrushPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 152, size.height / 39);
    final path = Path()
      ..moveTo(5, 10)
      ..lineTo(12, 8)
      ..lineTo(9, 5)
      ..lineTo(25, 6)
      ..quadraticBezierTo(36, 2, 48, 3)
      ..lineTo(119, 3)
      ..lineTo(133, 5)
      ..lineTo(145, 8)
      ..lineTo(138, 10)
      ..lineTo(150, 12)
      ..lineTo(143, 15)
      ..lineTo(148, 19)
      ..lineTo(142, 21)
      ..lineTo(149, 25)
      ..lineTo(140, 26)
      ..lineTo(145, 31)
      ..lineTo(134, 30)
      ..lineTo(128, 34)
      ..quadraticBezierTo(112, 37, 99, 36)
      ..lineTo(28, 36)
      ..lineTo(17, 34)
      ..lineTo(8, 31)
      ..lineTo(14, 28)
      ..lineTo(3, 27)
      ..lineTo(10, 23)
      ..lineTo(4, 19)
      ..lineTo(13, 17)
      ..lineTo(3, 14)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BrushPainter oldDelegate) => oldDelegate.color != color;
}
