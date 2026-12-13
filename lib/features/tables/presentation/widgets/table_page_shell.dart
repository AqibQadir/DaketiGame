import '../../../../core/widgets/city_name_banner.dart';
import '../../../../core/widgets/daketi_logo.dart';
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
    this.offline = false,
  });

  final Widget? bottomRight;
  final bool offline;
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
                  const Positioned(
                    left: 16,
                    top: 12,
                    child: DaketiLogo(width: 116, height: 45),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 12,
                    child: Center(child: SizedBox(
                        width: 140,
                        height: 48,
                        child: CityNameBanner(name: title))),
                  ),
                  Positioned(
                      right: 18,
                      top: 18,
                      child: IconButton(
                        tooltip: 'Close tables',
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFF30251B), foregroundColor: const Color(0xFFFFD699)),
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
                  if (!offline)
                    const Positioned(right: 84, top: 32, child: TableTopBar()),
                  Positioned(
                      left: 0, right: 0, top: 72, bottom: 38, child: child),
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
