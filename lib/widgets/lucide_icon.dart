import 'package:flutter/material.dart';

/// Stroke icons matching lucide (24×24, stroke 1.5, round caps/joins).
enum LucideIconKind {
  folder,
  gitBranch,
  ellipsis,
  panelRightOpen,
  panelRightClose,
  copy,
  thumbsUp,
  thumbsDown,
  trendingUpDown,
  check,
}

class LucideIcon extends StatelessWidget {
  const LucideIcon(
    this.kind, {
    super.key,
    this.size = 16,
    this.color,
  });

  final LucideIconKind kind;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).iconTheme.color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _LucideIconPainter(kind: kind, color: c, size: size),
    );
  }
}

class _LucideIconPainter extends CustomPainter {
  const _LucideIconPainter({
    required this.kind,
    required this.color,
    required this.size,
  });

  final LucideIconKind kind;
  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final scale = size / 24;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    Offset o(double x, double y) => Offset(x * scale, y * scale);

    switch (kind) {
      case LucideIconKind.folder:
        canvas.drawPath(_folderPath(scale), stroke);
      case LucideIconKind.gitBranch:
        canvas.drawPath(_gitBranchPath(scale), stroke);
        canvas.drawCircle(o(18, 6), 3 * scale, stroke);
        canvas.drawCircle(o(6, 18), 3 * scale, stroke);
      case LucideIconKind.ellipsis:
        for (final cx in [12.0, 19.0, 5.0]) {
          canvas.drawCircle(o(cx, 12), 1 * scale, fill);
        }
      case LucideIconKind.panelRightOpen:
        _drawPanel(canvas, stroke, scale, chevronLeft: true);
      case LucideIconKind.panelRightClose:
        _drawPanel(canvas, stroke, scale, chevronLeft: false);
      case LucideIconKind.copy:
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(8 * scale, 8 * scale, 14 * scale, 14 * scale),
          Radius.circular(2 * scale),
        );
        canvas.drawRRect(rrect, stroke);
        canvas.drawPath(_copyBackPath(scale), stroke);
      case LucideIconKind.thumbsUp:
        canvas.drawPath(_thumbsUpPath(scale), stroke);
        canvas.drawLine(
          Offset(7 * scale, 10 * scale),
          Offset(7 * scale, 22 * scale),
          stroke,
        );
      case LucideIconKind.thumbsDown:
        canvas.drawPath(_thumbsDownPath(scale), stroke);
        canvas.drawLine(
          Offset(17 * scale, 14 * scale),
          Offset(17 * scale, 2 * scale),
          stroke,
        );
      case LucideIconKind.trendingUpDown:
        canvas.drawPath(_trendingUpDownPath(scale), stroke);
      case LucideIconKind.check:
        canvas.drawPath(_checkPath(scale), stroke);
    }
  }

  Path _copyBackPath(double scale) {
    return _parseSvgPath(
      'M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2',
      scale,
    );
  }

  Path _thumbsUpPath(double scale) {
    return _parseSvgPath(
      'M15 5.88 14 10h5.83a2 2 0 0 1 1.92 2.56l-2.33 8A2 2 0 0 1 17.5 22H4a2 2 0 0 1-2-2v-8a2 2 0 0 1 2-2h2.76a2 2 0 0 0 1.79-1.11L12 2a3.13 3.13 0 0 1 3 3.88Z',
      scale,
    );
  }

  Path _thumbsDownPath(double scale) {
    return _parseSvgPath(
      'M9 18.12 10 14H4.17a2 2 0 0 1-1.92-2.56l2.33-8A2 2 0 0 1 6.5 2H20a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2h-2.76a2 2 0 0 0-1.79 1.11L12 22a3.13 3.13 0 0 1-3-3.88Z',
      scale,
    );
  }

  Path _trendingUpDownPath(double scale) {
    final path = _parseSvgPath('M14.828 14.828 21 21', scale);
    path.moveTo(21 * scale, 16 * scale);
    path.lineTo(21 * scale, 21 * scale);
    path.lineTo(16 * scale, 21 * scale);
    path.moveTo(21 * scale, 3 * scale);
    path.lineTo(12 * scale, 12 * scale);
    path.lineTo(8 * scale, 8 * scale);
    path.lineTo(2 * scale, 14 * scale);
    path.moveTo(21 * scale, 8 * scale);
    path.lineTo(21 * scale, 3 * scale);
    path.lineTo(16 * scale, 3 * scale);
    return path;
  }

  Path _checkPath(double scale) {
    return _parseSvgPath('M20 6 9 17l-5-5', scale);
  }

  Path _folderPath(double scale) {
    return _parseSvgPath(
      'M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z',
      scale,
    );
  }

  Path _gitBranchPath(double scale) {
    return _parseSvgPath('M15 6a9 9 0 0 0-9 9V3', scale);
  }

  void _drawPanel(Canvas canvas, Paint paint, double scale,
      {required bool chevronLeft}) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(3 * scale, 3 * scale, 18 * scale, 18 * scale),
      Radius.circular(2 * scale),
    );
    canvas.drawRRect(rrect, paint);
    canvas.drawLine(
      Offset(15 * scale, 3 * scale),
      Offset(15 * scale, 21 * scale),
      paint,
    );
    final path = Path();
    if (chevronLeft) {
      path
        ..moveTo(10 * scale, 15 * scale)
        ..lineTo(7 * scale, 12 * scale)
        ..lineTo(10 * scale, 9 * scale);
    } else {
      path
        ..moveTo(8 * scale, 9 * scale)
        ..lineTo(11 * scale, 12 * scale)
        ..lineTo(8 * scale, 15 * scale);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LucideIconPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.size != size;
}

Path _parseSvgPath(String d, double scale) {
  final path = Path();
  final tokens = <String>[];
  final re = RegExp(r'([MLHVCSQTAZmlhvcsqtaz])|(-?\d*\.?\d+)');
  for (final m in re.allMatches(d)) {
    tokens.add(m.group(0)!);
  }

  var i = 0;
  var cmd = '';
  var cx = 0.0;
  var cy = 0.0;
  var sx = 0.0;
  var sy = 0.0;

  double num() => double.parse(tokens[i++]);

  bool isCmd(String t) => t.length == 1 && RegExp(r'[A-Za-z]').hasMatch(t);

  while (i < tokens.length) {
    if (isCmd(tokens[i])) {
      cmd = tokens[i++];
    }

    if (cmd == 'M') {
      cx = num();
      cy = num();
      sx = cx;
      sy = cy;
      path.moveTo(cx * scale, cy * scale);
      cmd = 'L';
    } else if (cmd == 'L') {
      while (i < tokens.length && !isCmd(tokens[i])) {
        cx = num();
        cy = num();
        path.lineTo(cx * scale, cy * scale);
      }
    } else if (cmd == 'H') {
      while (i < tokens.length && !isCmd(tokens[i])) {
        cx = num();
        path.lineTo(cx * scale, cy * scale);
      }
    } else if (cmd == 'V') {
      while (i < tokens.length && !isCmd(tokens[i])) {
        cy = num();
        path.lineTo(cx * scale, cy * scale);
      }
    } else if (cmd == 'A') {
      while (i < tokens.length && !isCmd(tokens[i])) {
        final rx = num();
        num(); // ry — unused; lucide icons here use circular arcs
        final rot = num();
        final large = num() != 0;
        final sweep = num() != 0;
        final x = num();
        final y = num();
        path.arcToPoint(
          Offset(x * scale, y * scale),
          radius: Radius.circular(rx * scale),
          rotation: rot,
          largeArc: large,
          clockwise: sweep,
        );
        cx = x;
        cy = y;
      }
    } else if (cmd == 'Z' || cmd == 'z') {
      path.close();
      cx = sx;
      cy = sy;
    } else {
      i++;
    }
  }
  return path;
}
