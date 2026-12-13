import 'package:flutter/material.dart';

/// Cards float directly on the screen; the centered selection grows smoothly
/// while its neighbors remain visible to make horizontal browsing apparent.
class FocusedCardCarousel extends StatefulWidget {
  const FocusedCardCarousel(
      {super.key,
      required this.itemCount,
      required this.itemBuilder,
      required this.pageKey,
      required this.label,
      this.visibleCards,
      this.looping = true,
      this.leadingCard,
      this.initialIndex = 0,
      this.selectedItem});
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final Key pageKey;
  final String label;
  final int? visibleCards;
  final bool looping;
  final Widget? leadingCard;
  final int initialIndex;
  final int? selectedItem;

  @override
  State<FocusedCardCarousel> createState() => _FocusedCardCarouselState();
}

class _FocusedCardCarouselState extends State<FocusedCardCarousel> {
  late PageController _controller;
  int _selected = 0;
  int get _positions => widget.looping
      ? widget.itemCount
      : (widget.itemCount - (widget.visibleCards ?? 1) + 1)
          .clamp(1, widget.itemCount);
  int get _focusOffset => !widget.looping && widget.visibleCards != null
      ? (widget.visibleCards! - 1) ~/ 2
      : 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialIndex.clamp(0, _positions - 1);
    _controller = _newController();
  }

  PageController _newController() => PageController(
        viewportFraction:
            widget.visibleCards == null ? .23 : 1 / widget.visibleCards!,
        initialPage:
            widget.looping ? widget.itemCount * 1000 + _selected : _selected,
      );

  @override
  void didUpdateWidget(FocusedCardCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount ||
        oldWidget.visibleCards != widget.visibleCards ||
        oldWidget.looping != widget.looping) {
      _controller.dispose();
      _controller = _newController();
      _selected = 0;
    } else if (oldWidget.initialIndex != widget.initialIndex) {
      _selected = widget.initialIndex.clamp(0, _positions - 1);
      if (_controller.hasClients) {
        _controller.jumpToPage(
            widget.looping ? widget.itemCount * 1000 + _selected : _selected);
      }
    }
  }

  void _go(int index) {
    final current = _controller.page?.round() ?? _controller.initialPage;
    var delta = index - _selected;
    if (widget.looping) {
      if (delta > widget.itemCount / 2) delta -= widget.itemCount;
      if (delta < -widget.itemCount / 2) delta += widget.itemCount;
    }
    _controller.animateToPage(current + delta,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _pages() => PageView.builder(
        key: widget.pageKey,
        controller: _controller,
        padEnds: widget.looping || widget.visibleCards == null,
        itemCount: widget.looping ? null : widget.itemCount,
        onPageChanged: (index) => setState(() => _selected = widget.looping
            ? index % widget.itemCount
            : index.clamp(0, _positions - 1)),
        itemBuilder: (context, index) => AnimatedBuilder(
          animation: _controller,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: widget.itemBuilder(context, index % widget.itemCount)),
          builder: (context, child) {
            final page =
                _controller.hasClients && _controller.position.haveDimensions
                    ? _controller.page ?? 0
                    : _controller.initialPage.toDouble();
            final focus = widget.selectedItem?.toDouble() ?? page + _focusOffset;
            final distance = (focus - index).abs().clamp(0.0, 1.0);
            return Transform(
              key:
                  ValueKey('${widget.label}-scale-${index % widget.itemCount}'),
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(1 - .04 * distance,
                  1 - (widget.visibleCards == null ? .16 : .10) * distance, 1),
              child: CardCarouselSelection(
                selected: index == focus.round(),
                child: child!,
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
            child: widget.leadingCard == null
                ? _pages()
                : LayoutBuilder(
                    builder: (context, constraints) => Row(children: [
                          SizedBox(
                              width: constraints.maxWidth /
                                  ((widget.visibleCards ?? 3) + 1),
                              child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 4),
                                  child: widget.leadingCard)),
                          Expanded(child: ClipRect(child: _pages())),
                        ]))),
        SizedBox(
            height: 24,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (widget.label != 'Cities') ...[
                Text(widget.label.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFFE9D1A0))),
                const SizedBox(width: 8),
              ],
              for (var i = 0; i < _positions; i++)
                Semantics(
                    button: true,
                    selected: i == _selected,
                    label: '${widget.label} ${i + 1}',
                    child: InkWell(
                        onTap: () => _go(i),
                        child: SizedBox(
                            width: 16,
                            height: 24,
                            child: Center(
                                child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOut,
                                    width: i == _selected ? 12 : 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                        color: i == _selected
                                            ? const Color(0xFFFF9800)
                                            : Colors.white54,
                                        borderRadius:
                                            BorderRadius.circular(5))))))),
              if (widget.label != 'Cities') ...[
                const SizedBox(width: 8),
                Text('${_selected + 1} / $_positions',
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFFE9D1A0))),
              ],
            ])),
      ]);
}

/// Selection belongs to a visible carousel position, including repeated cards.
class CardCarouselSelection extends InheritedWidget {
  const CardCarouselSelection(
      {super.key, required this.selected, required super.child});
  final bool selected;
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CardCarouselSelection>()
          ?.selected ??
      false;
  @override
  bool updateShouldNotify(CardCarouselSelection oldWidget) =>
      selected != oldWidget.selected;
}
