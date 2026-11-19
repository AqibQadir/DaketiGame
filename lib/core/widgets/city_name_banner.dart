import 'package:flutter/material.dart';
import '../constants/app_assets.dart';

/// Supplied red decorative plate belongs to city titles, not player identities.
class CityNameBanner extends StatelessWidget {
  const CityNameBanner({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        return Stack(fit: StackFit.expand, children: [
          Image.asset(AppAssets.cityNameplate, fit: BoxFit.fill),
          Padding(
              padding: EdgeInsets.fromLTRB(
                  bounds.maxWidth * .17,
                  bounds.maxHeight * .34,
                  bounds.maxWidth * .17,
                  bounds.maxHeight * .24),
              child: Center(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(name.toUpperCase(),
                          style: const TextStyle(
                              fontFamily: 'Dirty Brush',
                              fontSize: 20,
                              height: 1,
                              color: Color(0xFFFFE7AC),
                              shadows: [
                                Shadow(
                                    color: Colors.black,
                                    blurRadius: 2,
                                    offset: Offset(0, 1))
                              ]))))),
        ]);
      });
}
