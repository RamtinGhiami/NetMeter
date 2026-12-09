import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'theme.dart';
import 'i18n.dart';

/// A rounded card with a small header (icon and title) like the dashboard tiles of a modern desktop app.
class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.child, this.title, this.icon, this.trailing, this.onTap, this.padding = const EdgeInsets.all(14), this.background, this.backdrop});

  final Widget child;
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? background;

  /// Drawn behind everything, top right, and cut only by the card's own rounded edge (a soft glow, for example).
  final Widget? backdrop;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                if (icon != null) ...[Icon(icon, size: 16, color: Palette.muted), const SizedBox(width: 8)],
                Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Palette.muted, fontWeight: FontWeight.w600))),
                ?trailing,
                if (onTap != null && trailing == null) Icon(Icons.chevron_right_rounded, size: 20, color: Palette.muted),
              ]),
            ),
          child,
        ],
      ),
    );
    return Material(
      color: background ?? Palette.card,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Stack(clipBehavior: Clip.none, children: [
        if (backdrop != null) Positioned(right: -50, top: -70, child: IgnorePointer(child: backdrop!)),
        onTap == null ? content : InkWell(onTap: onTap, child: content),
      ]),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, Color? color}) : _color = color;
  final String text;
  final Color? _color;
  Color get color => _color ?? Palette.muted;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
        child: Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
      );
}

/// The big round button of the status card: a soft glow while the device is ready, a slow pulse while it works.
class PowerButton extends StatefulWidget {
  const PowerButton({super.key, required this.on, required this.busy, required this.onPressed, this.size = 112});
  final bool on;
  final bool busy;
  final VoidCallback onPressed;
  final double size;

  @override
  State<PowerButton> createState() => _PowerButtonState();
}

class _PowerButtonState extends State<PowerButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.on ? Palette.accent : Palette.cardHigh;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final glow = widget.on ? (widget.busy ? 0.25 + 0.35 * _pulse.value : 0.30) : 0.0;
        return GestureDetector(
          onTap: widget.onPressed,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: [if (glow > 0) BoxShadow(color: Palette.accent.withValues(alpha: glow), blurRadius: 36, spreadRadius: 4)],
              ),
              child: Icon(widget.on ? Icons.pause_rounded : Icons.play_arrow_rounded, size: widget.size * 0.5, color: widget.on ? Colors.white : Palette.muted),
            ),
          ),
        );
      },
    );
  }
}

/// A row of pill-shaped choices (like an "outbound mode" selector).
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.value, required this.options, required this.onChanged});
  final T value;
  final List<(T, String, IconData)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              selected: o.$1 == value,
              onSelected: (_) => onChanged(o.$1),
              avatar: Icon(o.$3, size: 18, color: o.$1 == value ? Colors.white : Palette.muted),
              label: Text(o.$2),
              labelStyle: TextStyle(fontWeight: FontWeight.w600, color: o.$1 == value ? Colors.white : Palette.muted),
              backgroundColor: Palette.cardHigh,
              selectedColor: Palette.accent,
              side: BorderSide.none,
              showCheckmark: false,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
        ],
      );
}

/// A label with a short explanation and a switch, for the settings lists.
class ToggleTile extends StatelessWidget {
  const ToggleTile({super.key, required this.title, this.subtitle, required this.value, required this.onChanged, this.icon, this.compact = false});
  /// Stacked (icon and switch on one line, the words under them) for a narrow card.
  final bool compact;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) Icon(icon, size: 22, color: value ? Palette.accent : Palette.muted),
          const Spacer(),
          Transform.scale(scale: 0.85, alignment: Alignment.centerRight, child: Switch(value: value, onChanged: onChanged)),
        ]),
        const SizedBox(height: 2),
        Text(title, style: Theme.of(context).textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (subtitle != null) Text(subtitle!, style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
      ]);
    }
    return _row(context);
  }

  Widget _row(BuildContext context) => Row(children: [
        if (icon != null)
          Container(
            width: 44,
            height: 44,
            margin: const EdgeInsetsDirectional.only(end: 14),
            decoration: BoxDecoration(color: Palette.cardHigh, borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, size: 22, color: value ? Palette.accent : Palette.muted),
          ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        Switch(value: value, onChanged: onChanged),
      ]);
}

/// A thin bar for VRAM and similar meters.
class MeterBar extends StatelessWidget {
  const MeterBar({super.key, required this.fraction, Color? color}) : _color = color;
  final double fraction;
  final Color? _color;
  Color get color => _color ?? Palette.accent;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: fraction.clamp(0.0, 1.0), minHeight: 8, color: color, backgroundColor: Palette.cardHigh),
      );
}

/// A soft blurred blob drawn behind the status card, like the shapes in a modern dashboard.
class Blob extends StatelessWidget {
  const Blob({super.key, required this.color, this.size = 220});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _BlobPainter(color));
}

class _BlobPainter extends CustomPainter {
  _BlobPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70);
    final path = Path();
    const points = 9;
    for (var i = 0; i <= points; i++) {
      final angle = i / points * math.pi * 2;
      final radius = size.width / 2 * (0.78 + 0.16 * math.sin(angle * 3 + 1.2));
      final p = Offset(size.width / 2 + radius * math.cos(angle), size.height / 2 + radius * math.sin(angle));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path..close(), paint);
  }

  @override
  bool shouldRepaint(covariant _BlobPainter old) => old.color != color;
}

String formatDuration(Duration d) {
  if (d.inSeconds < 1) return '${d.inMilliseconds} ms';
  if (d.inMinutes < 1) return '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
  return '${d.inMinutes} min ${d.inSeconds % 60} s';
}

String formatAgo(DateTime? t, DateTime now) {
  if (t == null) return tr('never');
  final d = now.difference(t);
  if (d.inSeconds < 5) return tr('just now');
  if (d.inSeconds < 60) return '${d.inSeconds} ${tr('s ago')}';
  if (d.inMinutes < 60) return '${d.inMinutes} ${tr('min ago')}';
  return '${d.inHours} ${tr('h ago')}';
}

/// A list that scrolls smoothly with the mouse wheel: each wheel step glides to its target with an ease-out curve (and steps that
/// arrive while gliding add up) instead of jumping by a fixed amount.
class SmoothList extends StatefulWidget {
  const SmoothList({super.key, required this.children, this.padding = EdgeInsets.zero});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  State<SmoothList> createState() => _SmoothListState();
}

class _SmoothListState extends State<SmoothList> {
  final ScrollController _controller = ScrollController();
  double? _target;
  int _token = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _wheel(PointerScrollEvent event) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final from = _target ?? position.pixels;
    final to = (from + event.scrollDelta.dy * 1.4).clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if (to == position.pixels && _target == null) return;
    _target = to;
    final mine = ++_token;
    _controller
        .animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic)
        .whenComplete(() {
      if (mine == _token) _target = null;
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) {
            GestureBinding.instance.pointerSignalResolver.register(event, (e) => _wheel(e as PointerScrollEvent));
          }
        },
        // no scrollbar: the mouse wheel scrolls
        child: ListView(
          controller: _controller,
          physics: const NeverScrollableScrollPhysics(),
          padding: widget.padding,
          children: widget.children,
        ),
      );
}

/// A fixed-height scrolling box inside a page. The mouse wheel scrolls it only while it can still move in that
/// direction; at either end the wheel goes on to the page, so the page never gets stuck behind it.
class WheelScrollBox extends StatefulWidget {
  const WheelScrollBox({super.key, required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  State<WheelScrollBox> createState() => _WheelScrollBoxState();
}

class _WheelScrollBoxState extends State<WheelScrollBox> {
  final ScrollController _controller = ScrollController();
  double? _target;
  int _token = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _canMove(double dy) {
    if (!_controller.hasClients) return false;
    final p = _controller.position;
    final at = _target ?? p.pixels;
    return (dy > 0 && at < p.maxScrollExtent - 0.5) || (dy < 0 && at > p.minScrollExtent + 0.5);
  }

  void _wheel(PointerScrollEvent event) {
    final p = _controller.position;
    final to = ((_target ?? p.pixels) + event.scrollDelta.dy * 1.4).clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
    _target = to;
    final mine = ++_token;
    _controller.animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic).whenComplete(() {
      if (mine == _token) _target = null;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.height,
        child: Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent && _canMove(event.scrollDelta.dy)) {
              GestureBinding.instance.pointerSignalResolver.register(event, (e) => _wheel(e as PointerScrollEvent));
            }
          },
          child: Scrollbar(
            controller: _controller,
            child: SingleChildScrollView(controller: _controller, physics: const NeverScrollableScrollPhysics(), child: widget.child),
          ),
        ),
      );
}

/// A small (i) icon; hovering or tapping it explains how something works, so the page stays short.
class HintIcon extends StatelessWidget {
  const HintIcon(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: message,
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.all(12),
        waitDuration: const Duration(milliseconds: 150),
        showDuration: const Duration(seconds: 20),
        triggerMode: TooltipTriggerMode.tap,
        child: Padding(
          padding: EdgeInsets.all(6),
          child: Icon(Icons.help_outline_rounded, size: 19, color: Palette.muted),
        ),
      );
}

/// Wraps a bar-chart painter (equal-width slots): every bar eases towards "grown" while the mouse is over it and
/// back when it leaves, each on its own, so moving across bars stays smooth. [painter] receives the grow value (0..1)
/// of every bar. A small tooltip with [tip] fades in for the hovered bar.
class HoverBars extends StatefulWidget {
  const HoverBars({super.key, required this.count, required this.tip, required this.painter, required this.height});
  final int count;
  final String Function(int index) tip;
  final CustomPainter Function(List<double> grow) painter;
  final double height;

  @override
  State<HoverBars> createState() => _HoverBarsState();
}

class _HoverBarsState extends State<HoverBars> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  List<double> _v = [];
  int? _hover; // bar under the mouse right now
  int? _last; // last hovered bar, for the tooltip while it fades out
  Duration _prev = Duration.zero;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _prev = now;
    final k = 1 - math.exp(-dt * 14); // frame-rate independent easing
    var moving = false;
    setState(() {
      for (var i = 0; i < _v.length; i++) {
        final target = i == _hover ? 1.0 : 0.0;
        final d = target - _v[i];
        if (d.abs() < .002) {
          _v[i] = target;
        } else {
          _v[i] += d * k;
          moving = true;
        }
      }
    });
    if (!moving) _ticker.stop();
  }

  void _go() {
    if (!_ticker.isActive) {
      _prev = Duration.zero;
      _ticker.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_v.length != widget.count) _v = List.filled(widget.count, 0.0);
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(builder: (context, c) {
        final slot = c.maxWidth / math.max(1, widget.count);
        final l = _last != null && _last! < widget.count ? _last : null;
        final t = l == null ? 0.0 : _v[l];
        return MouseRegion(
          onHover: (e) {
            final i = (e.localPosition.dx / slot).floor().clamp(0, widget.count - 1);
            if (i != _hover) {
              _hover = i;
              _last = i;
              _go();
            }
          },
          onExit: (_) {
            _hover = null;
            _go();
          },
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: widget.painter(List.of(_v)), size: Size.infinite)),
            if (l != null && t > 0.01)
              Positioned(
                left: (l * slot + slot / 2 - 60).clamp(0.0, math.max(0.0, c.maxWidth - 120)),
                top: -2 - 4 * (1 - t),
                width: 120,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: t,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Palette.cardHigh,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Palette.accent.withValues(alpha: .5)),
                        ),
                        child: Text(widget.tip(l), maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        );
      }),
    );
  }
}
