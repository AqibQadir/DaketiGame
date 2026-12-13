import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/game_button.dart';
import 'focused_card_carousel.dart';

class TableCard extends StatelessWidget {
  const TableCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.buyIn,
    required this.reward,
    required this.badge,
    required this.onTap,
    this.imageAsset,
    this.buttonText = 'Enter Match',
    this.rewardLabel = 'REQUIRED XP',
    this.buyInLabel = 'BUY IN',
    this.disabled = false,
    this.wholeCardClickable = false,
    this.locked = false,
    this.purple = false,
    this.showValues = true,
    this.centerIcon,
    this.centerGraphic,
    this.backgroundColor,
    this.onLockedTap,
    this.homeStyle = false,
    this.guestLocked = false,
  });
  final String title, subtitle, buyIn, reward, badge;
  final VoidCallback onTap;
  final VoidCallback? onLockedTap;
  final String? imageAsset;
  final String buttonText;
  final String rewardLabel;
  final String buyInLabel;
  final bool disabled;
  final bool locked, purple;
  final bool wholeCardClickable;
  final bool showValues;
  final IconData? centerIcon;
  final Widget? centerGraphic;
  final Color? backgroundColor;
  final bool homeStyle;
  final bool guestLocked;

  @override
  Widget build(BuildContext context) {
    final highlighted =
        CardCarouselSelection.of(context) && !disabled;
    final frame = highlighted ? AppColors.orange : const Color(0xFF77736A);
    final card = Container(
      height: 226,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xAF080808),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: frame, width: highlighted ? 2 : 1),
        boxShadow: [
          const BoxShadow(
              color: Colors.black87, blurRadius: 8, offset: Offset(0, 4)),
          if (highlighted)
            const BoxShadow(color: Color(0x55FF9800), blurRadius: 12),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(1),
        child: Stack(fit: StackFit.expand, children: [
          if (backgroundColor != null)
            ColoredBox(color: backgroundColor!)
          else
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: guestLocked ? 1.8 : 0, sigmaY: guestLocked ? 1.8 : 0),
              child: Image.asset(
              imageAsset ?? AppAssets.chaiHotelBackground,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Image.asset(AppAssets.chaiHotelBackground, fit: BoxFit.cover),
            )),
          if (backgroundColor == null)
            const DecoratedBox(
                decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x55000000),
                  Color(0x10000000),
                  Color(0x65000000)
                ],
              ),
            )),
          if (homeStyle)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: frame.withValues(alpha: .65)),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ),
          Positioned(
            top: homeStyle ? 13 : (title.contains('\n') ? 30 : 33),
            left: 5,
            right: 5,
            child: Column(children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Dirty Brush',
                      fontSize: homeStyle ? 22 : 18,
                      height: 1.02,
                      color: highlighted ? AppColors.orange : Colors.white)),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(homeStyle ? subtitle.toUpperCase() : subtitle,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: homeStyle ? 11 : 10, color: Colors.white)),
              ),
            ]),
          ),
          if (guestLocked)
            const Center(child: Icon(Icons.lock_rounded, key: ValueKey('guest-multiplayer-lock'), size: 42, color: Color(0xFFFF8500))),
          if (centerGraphic != null) Center(child: centerGraphic),
          if (centerIcon != null && centerGraphic == null)
            Center(
                child:
                    Icon(centerIcon, size: 58, color: const Color(0xFFFFD790))),
          if (showValues)
            Positioned(
              bottom: homeStyle && highlighted
                  ? 43
                  : wholeCardClickable
                      ? 24
                      : 54,
              left: 8,
              right: 8,
              child: Row(children: [
                Expanded(
                    child: _Value(
                        label: buyInLabel,
                        icon: Icons.monetization_on_outlined,
                        value: buyIn)),
                if (rewardLabel.isNotEmpty || reward.isNotEmpty) ...[
                  Container(width: 1, height: 30, color: Colors.white54),
                  Expanded(
                      child: _Value(
                          label: rewardLabel,
                          icon: Icons.style_outlined,
                          value: reward)),
                ],
              ]),
            ),
          if (!wholeCardClickable)
            Positioned(
              bottom: 17,
              left: 10,
              right: 10,
              child: Center(
                  child: IgnorePointer(
                      ignoring: locked || disabled,
                      child: GameButton(
                        text: buttonText,
                        width: 118,
                        fontSize: 10,
                        backgroundAsset: highlighted
                            ? AppAssets.buttonBrush
                            : AppAssets.actionButtonBrush,
                        onTap: onTap,
                      ))),
            ),
          if (homeStyle && highlighted && wholeCardClickable && centerGraphic == null)
            Positioned(
              bottom: 6,
              left: 20,
              right: 20,
              child: Center(
                  child: IgnorePointer(
                      child: GameButton(
                text: 'Khelo!',
                width: 105,
                fontSize: 14,
                onTap: onTap,
              ))),
            ),
          if (locked || disabled) ...[
            const Positioned.fill(
                child:
                    IgnorePointer(child: ColoredBox(color: Color(0x99000000)))),
            if (locked)
              const Center(
                  child: Icon(Icons.lock, color: Color(0xFF8B673B), size: 44)),
          ],
        ]),
      ),
    );
    if (!wholeCardClickable) return card;
    final tap = locked
        ? onLockedTap
        : disabled
            ? null
            : onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: 'Enter $title',
      child: MouseRegion(
        cursor:
            tap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: card,
        ),
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value({required this.label, required this.icon, required this.value});
  final String label, value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 14,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                maxLines: 1,
                style: const TextStyle(fontSize: 9, color: Colors.white70)),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: AppColors.orange),
              const SizedBox(width: 3),
              Text(value,
                  style: const TextStyle(fontSize: 18, color: Colors.white70)),
            ])),
      ]);
}
