import 'package:flutter/material.dart';
import '../routes/game_popup_route.dart';

class GameCloseButton extends StatelessWidget {
  const GameCloseButton({super.key, required this.onTap, this.size = 52});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (ModalRoute.of(context) is GamePopupRoute) {
      return const SizedBox.shrink();
    }
    return Semantics(
      button: true,
      label: 'Close',
      child: Material(
        color: const Color(0xFF30251B),
        shape: const CircleBorder(),
        child: InkWell(
          borderRadius: BorderRadius.circular(size / 2),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Icon(
                Icons.close_rounded,
                size: size * .46,
                color: const Color(0xFFFFD699),
                shadows: const [
                  Shadow(color: Color(0xFFFF8500), blurRadius: 7),
                  Shadow(color: Colors.black, blurRadius: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
