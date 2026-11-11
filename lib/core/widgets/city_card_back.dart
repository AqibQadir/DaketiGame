import 'package:flutter/material.dart';
import '../constants/app_assets.dart';

/// Keeps hidden cards and deal animations on the selected city's deck design.
class CityCardBack extends InheritedWidget {
  const CityCardBack({super.key, required this.asset, required super.child});
  final String asset;

  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CityCardBack>()?.asset ??
      AppAssets.cardBack;

  @override
  bool updateShouldNotify(CityCardBack oldWidget) => asset != oldWidget.asset;
}
