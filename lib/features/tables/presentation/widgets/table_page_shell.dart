import '../../../../core/widgets/game_navigation_footer.dart';
import 'package:flutter/material.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_viewport.dart';
import 'table_top_bar.dart';

class TablePageShell extends StatelessWidget {
  const TablePageShell({
    super.key,
    required this.title,
    required this.child,
    this.backgroundAsset,
    this.titlePlateAsset,
    this.bottomRight,
  });

  final Widget? bottomRight;
  final String title;
  final Widget child;
  final String? backgroundAsset;
  final String? titlePlateAsset;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        overlayOpacity: .19,
        imageAsset: backgroundAsset,
        child: SizedBox.expand(
          child: GameViewport(
            child: SizedBox(
              child: Stack(
                children: [
                  Positioned(
                    left: 26,
                    top: 24,
                    child: titlePlateAsset != null
                        ? Image.asset(
                            titlePlateAsset!,
                            width: 140,
                            height: 48,
                            fit: BoxFit.contain,
                            semanticLabel: title,
                          )
                        : Row(children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontFamily: 'Dirty Brush',
                                fontSize: 18,
                                height: 1,
                              ),
                            ),
                          ]),
                  ),
                  Positioned(
                      right: 18,
                      top: 18,
                      child: IconButton(
                        tooltip: 'Close tables',
                        icon: const Icon(Icons.close_rounded, size: 28),
                        onPressed: () {
                          final navigator = Navigator.of(context);
                          if (navigator.canPop()) {
                            navigator.pop();
                          } else {
                            navigator.pushNamedAndRemoveUntil(
                                AppRoutes.home, (_) => false);
                          }
                        },
                      )),
                  const Positioned(right: 84, top: 32, child: TableTopBar()),
                  Positioned(
                      left: 0, right: 0, top: 80, bottom: 64, child: child),
                  const GameNavigationFooter(),
                  if (bottomRight != null)
                    Positioned(right: 18, bottom: 18, child: bottomRight!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
