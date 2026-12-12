import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../art.dart';
import 'theme.dart';

/// Chunky button with a drop shadow; sinks when pressed.
class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color shadow;
  final double radius;
  final EdgeInsets padding;
  final double minHeight;
  final String? label;
  final Border? border;
  final bool selected;
  const Press({
    super.key,
    required this.child,
    required this.onTap,
    required this.color,
    required this.shadow,
    this.radius = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    this.minHeight = 44,
    this.label,
    this.border,
    this.selected = false,
  });
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false, focus = false;
  @override
  Widget build(BuildContext context) {
    final depth = widget.shadow.a == 0 ? 0.0 : 3.0;
    final d = down ? depth - 1 : depth;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: FocusableActionDetector(
        onShowFocusHighlight: (v) => setState(() => focus = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap?.call())},
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        mouseCursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => down = true),
          onTapCancel: () => setState(() => down = false),
          onTapUp: (_) => setState(() => down = false),
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.only(top: depth - d, bottom: d),
            child: Container(
              constraints: BoxConstraints(minHeight: widget.minHeight),
              padding: widget.padding,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(widget.radius),
                border: widget.border,
                boxShadow: [
                  if (d > 0) BoxShadow(color: widget.shadow, offset: Offset(0, d)),
                  if (focus) const BoxShadow(color: accent, spreadRadius: 3),
                ],
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class Btn extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool hot;
  final double fontSize;
  final double minHeight;
  const Btn(this.text, {super.key, this.onTap, this.hot = false, this.fontSize = 17, this.minHeight = 46});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Press(
      onTap: onTap,
      color: hot ? accent : p.surf,
      shadow: p.line,
      minHeight: minHeight,
      child: Center(
        widthFactor: 1,
        child: Text(text, textAlign: TextAlign.center, style: fredoka(fontSize, hot ? const Color(0xFFFFFFFF) : p.ink)),
      ),
    );
  }
}

class IcoBtn extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  const IcoBtn(this.icon, {super.key, required this.label, required this.onTap, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Press(
      onTap: onTap,
      color: p.surf,
      shadow: p.line,
      label: label,
      minHeight: size,
      padding: EdgeInsets.zero,
      child: SizedBox(
        width: size,
        height: size,
        child: Center(child: LineIcon(icon, color: p.ink, size: 22)),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final Widget child;
  final bool dark;
  const Pill({super.key, required this.child, this.dark = false});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(color: dark ? p.ink : p.surf, borderRadius: BorderRadius.circular(999)),
      child: DefaultTextStyle(style: nunito(15, dark ? p.bg : p.ink, weight: 800, height: 1.3), child: child),
    );
  }
}

/// A row with a title, a small description and a switch.
class Toggle extends StatelessWidget {
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const Toggle(this.title, this.sub, {super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Semantics(
      toggled: value,
      label: title,
      hint: sub,
      button: true,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
            decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: nunito(16, p.ink, weight: 700)),
                  Text(sub, style: nunito(13.5, p.soft, weight: 400, height: 1.35)),
                ]),
              ),
              const SizedBox(width: 12),
              _Switch(value),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  final bool on;
  const _Switch(this.on);
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 46,
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: on ? accent : p.soft.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(99),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(color: Color(0xFFFFFFFF), shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// Mascot that hops (or shakes) whenever [pulse] changes.
class Bouncy extends StatefulWidget {
  final Widget child;
  final int pulse;
  final bool shake;
  const Bouncy({super.key, required this.child, required this.pulse, this.shake = false});
  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  @override
  void didUpdateWidget(covariant Bouncy old) {
    super.didUpdateWidget(old);
    if (old.pulse != widget.pulse) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        child: widget.child,
        builder: (_, child) {
          final t = c.value;
          if (widget.shake) {
            final x = (t < .25 ? t / .25 : t < .75 ? 1 - (t - .25) / .25 : -1 + (t - .75) / .25) * 6;
            return Transform.translate(offset: Offset(t == 0 || t == 1 ? 0 : x, 0), child: child);
          }
          final k = t < .4 ? t / .4 : 1 - (t - .4) / .6;
          return Transform.translate(
            offset: Offset(0, -10 * k),
            child: Transform.rotate(angle: -0.1 * k, child: child),
          );
        },
      );
}

/// Something that bobs gently forever (title screen).
class Bob extends StatefulWidget {
  final Widget child;
  final double phase;
  final double seconds;
  final double lift;
  const Bob({super.key, required this.child, this.phase = 0, this.seconds = 2.4, this.lift = 8});
  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: Duration(milliseconds: (widget.seconds * 1000).round()))
    ..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) {
        final t = (c.value + widget.phase) % 1;
        final k = Curves.easeInOut.transform(t < .5 ? t * 2 : 2 - t * 2);
        return Transform.translate(
            offset: Offset(0, -widget.lift * k), child: Transform.rotate(angle: -0.06 * k, child: child));
      },
    );
  }
}

/// A small left-pointing chevron, painted so no font glyph is needed.
class Chevron extends StatelessWidget {
  final Color color;
  final double size;
  const Chevron({super.key, required this.color, this.size = 14});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _ChevronPainter(color));
}

class _ChevronPainter extends CustomPainter {
  final Color color;
  _ChevronPainter(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(s.width * .68, s.height * .14)
      ..lineTo(s.width * .3, s.height * .5)
      ..lineTo(s.width * .68, s.height * .86);
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width * .2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => old.color != color;
}

/// Pill-shaped back button: painted chevron plus a short label ("All games", "Menu").
class BackPill extends StatelessWidget {
  final String text;
  final String label;
  final VoidCallback onTap;
  const BackPill(this.text, {super.key, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Press(
      onTap: onTap,
      color: p.surf,
      shadow: p.line,
      radius: 999,
      label: label,
      minHeight: 44,
      padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Chevron(color: p.ink, size: 16),
          const SizedBox(width: 4),
          Text(text, style: fredoka(16, p.ink, height: 1.1)),
        ]),
      ),
    );
  }
}
