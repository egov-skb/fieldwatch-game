import 'package:flutter/material.dart';

import '../logic/flags.dart';

/// FieldWatch's colours, and the ink every outline in the art uses.
abstract final class Palette {
  static const teal = Color(0xFF0B4B66);
  static const orange = Color(0xFFF47738);
  static const ink = Color(0xFF1F1A2E);
  static const paper = Color(0xFFFFFFFF);
  static const mist = Color(0xFFEAF3F6);
  static const grey = Color(0xFF505A5F);
  static const green = Color(0xFF00703C);
  static const amber = Color(0xFF8A4B00);
  static const red = Color(0xFFB3261E);
}

/// Headings, in the art's own letters. Sizes in steps of 6 keep the letters
/// on whole pixels.
TextStyle pixelStyle(double size, {Color color = Palette.ink}) => TextStyle(
  fontFamily: 'FieldWatchPixel',
  fontSize: size,
  height: 1.15,
  color: color,
);

/// Everything longer than a heading.
TextStyle bodyStyle({
  double size = 15,
  Color color = Palette.ink,
  bool bold = false,
}) => TextStyle(
  fontFamily: 'Roboto',
  fontSize: size,
  height: 1.3,
  color: color,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
);

/// A white box with the art's ink outline and a hard shadow.
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.color = Palette.paper,
    this.border = Palette.ink,
    this.padding = const EdgeInsets.all(10),
  });

  final Widget child;
  final Color color;
  final Color border;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: border, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x661F1A2E), offset: Offset(3, 3)),
      ],
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// A big target for a finger, a mouse, or the key named on it.
class PixelButton extends StatelessWidget {
  const PixelButton({
    super.key,
    required this.label,
    required this.onTap,
    this.hint,
    this.selected = false,
    this.primary = false,
    this.expand = false,
  });

  final String label;

  /// The key that does the same.
  final String? hint;
  final VoidCallback? onTap;

  /// Where the keyboard is: marked with an arrow as well as a colour.
  final bool selected;
  final bool primary;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final foreground = primary ? Palette.paper : Palette.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: PixelPanel(
            color: primary
                ? Palette.teal
                : selected
                ? const Color(0xFFFFE9DD)
                : Palette.paper,
            border: selected ? const Color(0xFFC84C0E) : Palette.ink,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (hint != null) ...[KeyCap(hint!), const SizedBox(width: 8)],
                Flexible(
                  fit: expand ? FlexFit.tight : FlexFit.loose,
                  child: Text(
                    label,
                    style: bodyStyle(color: foreground, bold: true),
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.arrow_left,
                    size: 20,
                    color: Color(0xFFC84C0E),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A key's name, on the button it presses.
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(5, 4, 3, 1),
    decoration: BoxDecoration(
      color: Palette.mist,
      border: Border.all(color: Palette.ink),
    ),
    child: Text(label, style: pixelStyle(12)),
  );
}

/// One frame of a character sheet, or its face.
class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.sheet,
    this.row = 0,
    this.column = 0,
    this.face = false,
    this.scale = 2,
  });

  final String sheet;
  final int row;
  final int column;
  final bool face;
  final double scale;

  @override
  Widget build(BuildContext context) {
    // The whole 48x56 frame, or the 32x32 around the head.
    final window = face
        ? Rect.fromLTWH(column * 48 + 8, row * 56 + 2, 32, 32)
        : Rect.fromLTWH(column * 48, row * 56, 48, 56);
    final columns = sheet == 'flag' ? 4 : 6;
    return ExcludeSemantics(
      child: SizedBox(
        width: window.width * scale,
        height: window.height * scale,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: Transform.translate(
              offset: Offset(-window.left * scale, -window.top * scale),
              child: Image.asset(
                'assets/sprites/$sheet.png',
                width: columns * 48 * scale,
                height: 224 * scale,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.none,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Someone walking on the spot, from their sheet's last row.
class WalkingFrame extends StatefulWidget {
  const WalkingFrame({super.key, required this.sheet});

  final String sheet;

  @override
  State<WalkingFrame> createState() => _WalkingFrameState();
}

class _WalkingFrameState extends State<WalkingFrame>
    with SingleTickerProviderStateMixin {
  static const _frames = 6;
  late final AnimationController _step = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110 * _frames),
  )..repeat();

  @override
  void dispose() {
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _step,
    builder: (context, _) => SheetFrame(
      sheet: widget.sheet,
      row: 3,
      column: (_step.value * _frames).floor() % _frames,
    ),
  );
}

/// Rises a little under the mouse, or when [up]. The place that feels the
/// mouse stays where it is, so that it never flickers at the edge.
class HoverLift extends StatefulWidget {
  const HoverLift({
    super.key,
    required this.child,
    this.up = false,
    this.still = false,
    this.onHover,
  });

  final Widget child;
  final bool up;

  /// Without the movement.
  final bool still;
  final ValueChanged<bool>? onHover;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _over = false;

  void _hover(bool over) {
    setState(() => _over = over);
    widget.onHover?.call(over);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _hover(true),
    onExit: (_) => _hover(false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(
        0,
        (_over || widget.up) && !widget.still ? -4 : 0,
        0,
      ),
      child: widget.child,
    ),
  );
}

/// A status, always in words, with a tick once it is settled and a lock once
/// it is read-only.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final FlagStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, back) = switch (status) {
      FlagStatus.fresh => (Palette.red, const Color(0xFFFBE4E2)),
      FlagStatus.inReview ||
      FlagStatus.reported => (Palette.amber, const Color(0xFFFFF1D6)),
      FlagStatus.validated ||
      FlagStatus.action => (Palette.teal, const Color(0xFFDDECF2)),
      FlagStatus.closed => (Palette.green, const Color(0xFFDDF1E5)),
      FlagStatus.dismissed => (Palette.grey, const Color(0xFFE6E9EB)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      color: back,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status.isDone) Icon(Icons.check, size: 14, color: color),
          if (status == FlagStatus.reported)
            Icon(Icons.lock, size: 13, color: color),
          Text(
            status.label,
            style: bodyStyle(size: 13, color: color, bold: true),
          ),
        ],
      ),
    );
  }
}
