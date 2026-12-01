import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';

enum _BgCategory { heritage, vip, modern, classic }

enum _BgArtStyle {
  none,
  angkorSunset,
  khmerRoyalGold,
  phnomPenhNight,
  kohRongTurquoise,
  obsidianGold,
  carbonFiber,
  darkMarble,
  cosmicStarlight,
  cyberNeonMesh,
  goldenSilkWaves,
}

class _BgPreset {
  final String id;
  final String nameKm;
  final String nameEn;
  final List<Color> colors;
  final _BgArtStyle artStyle;
  final _BgCategory category;

  const _BgPreset({
    required this.id,
    required this.nameKm,
    required this.nameEn,
    required this.colors,
    this.artStyle = _BgArtStyle.none,
    this.category = _BgCategory.classic,
  });
}

const List<_BgPreset> _bgPresets = [
  // ១. រចនាបថកម្ពុជា & ប្រណីត (Cambodia & Heritage)
  _BgPreset(
    id: 'angkor_sunset',
    nameKm: 'អង្គរវត្តថ្ងៃលិច',
    nameEn: 'Angkor Golden Sunset',
    colors: [
      Color(0xFF3B0D16),
      Color(0xFF9A3412),
      Color(0xFFEA580C),
      Color(0xFFF59E0B),
    ],
    artStyle: _BgArtStyle.angkorSunset,
    category: _BgCategory.heritage,
  ),
  _BgPreset(
    id: 'khmer_royal_gold',
    nameKm: 'ក្បាច់ខ្មែរខៀវមាស',
    nameEn: 'Khmer Royal Gold',
    colors: [Color(0xFF051127), Color(0xFF0B2545), Color(0xFF133B6B)],
    artStyle: _BgArtStyle.khmerRoyalGold,
    category: _BgCategory.heritage,
  ),
  _BgPreset(
    id: 'phnom_penh_night',
    nameKm: 'ភ្នំពេញពេលរាត្រី',
    nameEn: 'Phnom Penh Night',
    colors: [
      Color(0xFF040814),
      Color(0xFF0F172A),
      Color(0xFF1E1B4B),
      Color(0xFF0C4A6E),
    ],
    artStyle: _BgArtStyle.phnomPenhNight,
    category: _BgCategory.heritage,
  ),
  _BgPreset(
    id: 'koh_rong_turquoise',
    nameKm: 'សមុទ្រកោះរ៉ុង',
    nameEn: 'Koh Rong Turquoise',
    colors: [
      Color(0xFF0369A1),
      Color(0xFF06B6D4),
      Color(0xFF14B8A6),
      Color(0xFF0F766E),
    ],
    artStyle: _BgArtStyle.kohRongTurquoise,
    category: _BgCategory.heritage,
  ),

  // ២. រចនាបថ VIP & Luxury
  _BgPreset(
    id: 'obsidian_gold',
    nameKm: 'ខ្មៅមាស VIP',
    nameEn: 'Obsidian Gold',
    colors: [Color(0xFF09090B), Color(0xFF18181B), Color(0xFF0C0A09)],
    artStyle: _BgArtStyle.obsidianGold,
    category: _BgCategory.vip,
  ),
  _BgPreset(
    id: 'carbon_fiber',
    nameKm: 'កាបូនស្ព័រ',
    nameEn: 'Carbon Fiber',
    colors: [Color(0xFF111317), Color(0xFF1B1E24), Color(0xFF0D0F12)],
    artStyle: _BgArtStyle.carbonFiber,
    category: _BgCategory.vip,
  ),
  _BgPreset(
    id: 'dark_marble',
    nameKm: 'ថ្មម៉ាបខ្មៅ',
    nameEn: 'Dark Marble',
    colors: [Color(0xFF0A0A0D), Color(0xFF1C1C22), Color(0xFF0F1014)],
    artStyle: _BgArtStyle.darkMarble,
    category: _BgCategory.vip,
  ),

  // ៣. រចនាបថទំនើប 3D & លំហ (Modern Abstract)
  _BgPreset(
    id: 'cosmic_starlight',
    nameKm: 'លំហផ្កាយរាត្រី',
    nameEn: 'Cosmic Starlight',
    colors: [Color(0xFF050714), Color(0xFF131138), Color(0xFF1E1B4B)],
    artStyle: _BgArtStyle.cosmicStarlight,
    category: _BgCategory.modern,
  ),
  _BgPreset(
    id: 'cyber_neon_mesh',
    nameKm: 'ពន្លឺ 3D Neon',
    nameEn: 'Cyber Neon Mesh',
    colors: [Color(0xFF090B1A), Color(0xFF151236), Color(0xFF0D1B2A)],
    artStyle: _BgArtStyle.cyberNeonMesh,
    category: _BgCategory.modern,
  ),
  _BgPreset(
    id: 'golden_silk_waves',
    nameKm: 'រលកសូត្រមាស',
    nameEn: 'Golden Silk Waves',
    colors: [Color(0xFF140F0A), Color(0xFF23190F), Color(0xFF0F0C08)],
    artStyle: _BgArtStyle.goldenSilkWaves,
    category: _BgCategory.modern,
  ),

  // ៤. ពណ៌បែបសាមញ្ញ (Classic Themes)
  _BgPreset(
    id: 'ocean_wave',
    nameKm: 'មហាសមុទ្រខៀវ',
    nameEn: 'Ocean Blue',
    colors: [Color(0xFF002B5B), Color(0xFF0077B6), Color(0xFF90E0EF)],
  ),
  _BgPreset(
    id: 'midnight_aurora',
    nameKm: 'រាត្រីអូរ៉ូរ៉ា',
    nameEn: 'Midnight Aurora',
    colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF0EA5E9)],
  ),
  _BgPreset(
    id: 'sunset_gold',
    nameKm: 'ថ្ងៃលិចពណ៌មាស',
    nameEn: 'Golden Sunset',
    colors: [Color(0xFF7C2D12), Color(0xFFEA580C), Color(0xFFFDE047)],
  ),
  _BgPreset(
    id: 'emerald_forest',
    nameKm: 'ព្រៃបៃតងមរកត',
    nameEn: 'Emerald Mist',
    colors: [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF6EE7B7)],
  ),
  _BgPreset(
    id: 'royal_violet',
    nameKm: 'ស្វាយរាជវង្ស',
    nameEn: 'Royal Violet',
    colors: [Color(0xFF2E1065), Color(0xFF7C3AED), Color(0xFFE879F9)],
  ),
  _BgPreset(
    id: 'sakura_mist',
    nameKm: 'ផ្កាសាគូរ៉ា',
    nameEn: 'Sakura Rose',
    colors: [Color(0xFF831843), Color(0xFFEC4899), Color(0xFFFBCFE8)],
  ),
];

class _PresetArtworkCanvas extends StatelessWidget {
  final _BgPreset preset;

  const _PresetArtworkCanvas({required this.preset});

  CustomPainter? _buildPainter() {
    switch (preset.artStyle) {
      case _BgArtStyle.angkorSunset:
        return _AngkorSunsetPainter();
      case _BgArtStyle.khmerRoyalGold:
        return _KhmerRoyalGoldPainter();
      case _BgArtStyle.phnomPenhNight:
        return _PhnomPenhNightPainter();
      case _BgArtStyle.kohRongTurquoise:
        return _KohRongTurquoisePainter();
      case _BgArtStyle.obsidianGold:
        return _ObsidianGoldPainter();
      case _BgArtStyle.carbonFiber:
        return _CarbonFiberPainter();
      case _BgArtStyle.darkMarble:
        return _DarkMarblePainter();
      case _BgArtStyle.cosmicStarlight:
        return _CosmicStarlightPainter();
      case _BgArtStyle.cyberNeonMesh:
        return _CyberNeonMeshPainter();
      case _BgArtStyle.goldenSilkWaves:
        return _GoldenSilkWavesPainter();
      case _BgArtStyle.none:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final painter = _buildPainter();
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: preset.colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        if (painter != null) CustomPaint(painter: painter),
      ],
    );
  }
}

// ============================================================================
// ១. រចនាបថកម្ពុជា & ប្រណីត (Cambodia & Heritage)
// ============================================================================

class _AngkorSunsetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final horizonY = h * 0.72;

    final sunCenter = Offset(w * 0.5, horizonY - h * 0.14);
    final sunGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFF7AE).withValues(alpha: 0.78),
          const Color(0xFFFBBF24).withValues(alpha: 0.36),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: sunCenter, radius: w * 0.48));
    canvas.drawCircle(sunCenter, w * 0.48, sunGlow);

    canvas.drawCircle(
      sunCenter,
      math.min(w, h) * 0.14,
      Paint()..color = const Color(0xFFFFF3B0).withValues(alpha: 0.65),
    );

    final cloudPaint = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.14);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.24, h * 0.24),
        width: w * 0.42,
        height: h * 0.05,
      ),
      cloudPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.78, h * 0.30),
        width: w * 0.38,
        height: h * 0.045,
      ),
      cloudPaint,
    );

    final templePaint = Paint()
      ..color = const Color(0xFF28080E).withValues(alpha: 0.88);
    final templePath = Path();

    void addLotusTower(double cx, double baseWidth, double towerHeight) {
      final half = baseWidth / 2;
      final topY = horizonY - towerHeight;
      templePath.moveTo(cx - half, horizonY);
      templePath.lineTo(cx - half * 0.84, horizonY - towerHeight * 0.24);
      templePath.lineTo(cx - half * 0.68, horizonY - towerHeight * 0.46);
      templePath.lineTo(cx - half * 0.50, horizonY - towerHeight * 0.68);
      templePath.quadraticBezierTo(
        cx - half * 0.28,
        horizonY - towerHeight * 0.88,
        cx,
        topY,
      );
      templePath.quadraticBezierTo(
        cx + half * 0.28,
        horizonY - towerHeight * 0.88,
        cx + half * 0.50,
        horizonY - towerHeight * 0.68,
      );
      templePath.lineTo(cx + half * 0.68, horizonY - towerHeight * 0.46);
      templePath.lineTo(cx + half * 0.84, horizonY - towerHeight * 0.24);
      templePath.lineTo(cx + half, horizonY);
      templePath.close();
    }

    templePath.addRect(
      Rect.fromLTRB(w * 0.10, horizonY - h * 0.075, w * 0.90, horizonY),
    );
    templePath.addRect(
      Rect.fromLTRB(w * 0.20, horizonY - h * 0.115, w * 0.80, horizonY),
    );

    addLotusTower(w * 0.50, w * 0.16, h * 0.30);
    addLotusTower(w * 0.35, w * 0.13, h * 0.22);
    addLotusTower(w * 0.65, w * 0.13, h * 0.22);
    addLotusTower(w * 0.20, w * 0.10, h * 0.15);
    addLotusTower(w * 0.80, w * 0.10, h * 0.15);

    canvas.drawPath(templePath, templePaint);

    final waterPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF28080E).withValues(alpha: 0.72),
          const Color(0xFF45121B).withValues(alpha: 0.88),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTRB(0, horizonY, w, h));
    canvas.drawRect(Rect.fromLTRB(0, horizonY, w, h), waterPaint);

    final shimmerPaint = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.32)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 6; i++) {
      final y = horizonY + (h - horizonY) * (0.14 + i * 0.14);
      final halfSpan = w * (0.24 - i * 0.025).clamp(0.06, 0.24);
      canvas.drawLine(
        Offset(w * 0.5 - halfSpan, y),
        Offset(w * 0.5 + halfSpan, y),
        shimmerPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _KhmerRoyalGoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final glowPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFF5C542).withValues(alpha: 0.20),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.5, h * 0.28),
              radius: w * 0.65,
            ),
          );
    canvas.drawCircle(Offset(w * 0.5, h * 0.28), w * 0.65, glowPaint);

    final linePaint = Paint()
      ..color = const Color(0xFFEAB308).withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final innerPaint = Paint()
      ..color = const Color(0xFFFDE047).withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    final dotPaint = Paint()
      ..color = const Color(0xFFF5C542).withValues(alpha: 0.26);

    final step = (math.min(w, h) / 5.5).clamp(32.0, 62.0);
    final half = step / 2;

    for (double y = -step; y < h + step; y += step) {
      for (double x = -step; x < w + step; x += step) {
        final cx = x + half;
        final cy = y + half;

        final outer = Path()
          ..moveTo(cx, cy - half)
          ..lineTo(cx + half, cy)
          ..lineTo(cx, cy + half)
          ..lineTo(cx - half, cy)
          ..close();
        canvas.drawPath(outer, linePaint);

        final innerRadius = half * 0.48;
        final inner = Path()
          ..moveTo(cx, cy - innerRadius)
          ..quadraticBezierTo(
            cx + innerRadius * 0.35,
            cy - innerRadius * 0.35,
            cx + innerRadius,
            cy,
          )
          ..quadraticBezierTo(
            cx + innerRadius * 0.35,
            cy + innerRadius * 0.35,
            cx,
            cy + innerRadius,
          )
          ..quadraticBezierTo(
            cx - innerRadius * 0.35,
            cy + innerRadius * 0.35,
            cx - innerRadius,
            cy,
          )
          ..quadraticBezierTo(
            cx - innerRadius * 0.35,
            cy - innerRadius * 0.35,
            cx,
            cy - innerRadius,
          )
          ..close();
        canvas.drawPath(inner, innerPaint);

        canvas.drawCircle(Offset(cx, cy), 1.6, dotPaint);
      }
    }

    canvas.drawRect(
      Rect.fromLTRB(12, 12, w - 12, h - 12),
      Paint()
        ..color = const Color(0xFFF5C542).withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PhnomPenhNightPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final riverY = h * 0.78;

    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    const stars = [
      (0.12, 0.12, 1.4),
      (0.28, 0.08, 1.1),
      (0.42, 0.18, 1.6),
      (0.64, 0.11, 1.3),
      (0.82, 0.16, 1.8),
      (0.18, 0.28, 1.0),
      (0.74, 0.26, 1.2),
      (0.90, 0.24, 1.4),
      (0.54, 0.07, 1.1),
      (0.35, 0.30, 1.2),
    ];
    for (final s in stars) {
      canvas.drawCircle(Offset(w * s.$1, h * s.$2), s.$3, starPaint);
    }

    final cityGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFF38BDF8).withValues(alpha: 0.30),
              const Color(0xFF818CF8).withValues(alpha: 0.14),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: Offset(w * 0.52, riverY), radius: w * 0.6),
          );
    canvas.drawCircle(Offset(w * 0.52, riverY), w * 0.6, cityGlow);

    final buildingPaint = Paint()..color = const Color(0xFF060B19);
    final windowAmber = Paint()
      ..color = const Color(0xFFFDE047).withValues(alpha: 0.65);
    final windowCyan = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.60);

    const towers = [
      (0.02, 0.11, 0.22),
      (0.14, 0.10, 0.31),
      (0.26, 0.09, 0.25),
      (0.37, 0.12, 0.39),
      (0.64, 0.11, 0.34),
      (0.76, 0.10, 0.26),
      (0.87, 0.12, 0.20),
    ];

    for (int t = 0; t < towers.length; t++) {
      final bx = w * towers[t].$1;
      final bw = w * towers[t].$2;
      final bh = h * towers[t].$3;
      canvas.drawRect(Rect.fromLTWH(bx, riverY - bh, bw, bh), buildingPaint);

      const cols = 3;
      final rows = (bh / 14).floor().clamp(2, 10);
      for (int r = 1; r < rows; r++) {
        for (int c = 0; c < cols; c++) {
          if ((r + c + t) % 3 == 0) continue;
          final wx = bx + bw * (0.20 + c * 0.26);
          final wy = riverY - bh + (r * (bh / (rows + 1)));
          canvas.drawRect(
            Rect.fromLTWH(wx, wy, bw * 0.12, 2.2),
            (r + t) % 2 == 0 ? windowAmber : windowCyan,
          );
        }
      }
    }

    final vPath = Path()
      ..moveTo(w * 0.50, riverY)
      ..lineTo(w * 0.50, riverY - h * 0.45)
      ..quadraticBezierTo(
        w * 0.54,
        riverY - h * 0.50,
        w * 0.62,
        riverY - h * 0.43,
      )
      ..lineTo(w * 0.61, riverY)
      ..close();
    canvas.drawPath(vPath, buildingPaint);

    final vLightPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawLine(
      Offset(w * 0.535, riverY - h * 0.42),
      Offset(w * 0.535, riverY - h * 0.04),
      vLightPaint,
    );
    canvas.drawLine(
      Offset(w * 0.575, riverY - h * 0.40),
      Offset(w * 0.575, riverY - h * 0.04),
      vLightPaint,
    );

    final riverPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF071426).withValues(alpha: 0.90),
          const Color(0xFF020617),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTRB(0, riverY, w, h));
    canvas.drawRect(Rect.fromLTRB(0, riverY, w, h), riverPaint);

    final reflectCyan = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.35)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final reflectGold = Paint()
      ..color = const Color(0xFFFDE047).withValues(alpha: 0.30)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 6; i++) {
      final y = riverY + (h - riverY) * (0.16 + i * 0.14);
      canvas.drawLine(
        Offset(w * (0.18 + i * 0.04), y),
        Offset(w * (0.42 + i * 0.02), y),
        i.isEven ? reflectGold : reflectCyan,
      );
      canvas.drawLine(
        Offset(w * (0.54 - i * 0.02), y + 2),
        Offset(w * (0.82 - i * 0.03), y + 2),
        i.isEven ? reflectCyan : reflectGold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _KohRongTurquoisePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final sunGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFE0F2FE).withValues(alpha: 0.65),
              const Color(0xFF67E8F9).withValues(alpha: 0.25),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.80, h * 0.18),
              radius: w * 0.45,
            ),
          );
    canvas.drawCircle(Offset(w * 0.80, h * 0.18), w * 0.45, sunGlow);

    final islandY = h * 0.56;
    final islandPath = Path()
      ..moveTo(w * 0.06, islandY)
      ..quadraticBezierTo(w * 0.22, islandY - h * 0.08, w * 0.42, islandY)
      ..close();
    canvas.drawPath(
      islandPath,
      Paint()..color = const Color(0xFF0F766E).withValues(alpha: 0.45),
    );

    void drawWave({
      required double yStart,
      required double amplitude,
      required Color color,
      bool drawFoam = false,
    }) {
      final path = Path()..moveTo(0, yStart);
      path.cubicTo(
        w * 0.28,
        yStart - amplitude,
        w * 0.65,
        yStart + amplitude,
        w,
        yStart - amplitude * 0.35,
      );
      path.lineTo(w, h);
      path.lineTo(0, h);
      path.close();

      canvas.drawPath(path, Paint()..color = color);

      if (drawFoam) {
        final foam = Path()..moveTo(0, yStart);
        foam.cubicTo(
          w * 0.28,
          yStart - amplitude,
          w * 0.65,
          yStart + amplitude,
          w,
          yStart - amplitude * 0.35,
        );
        canvas.drawPath(
          foam,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
    }

    drawWave(
      yStart: h * 0.56,
      amplitude: h * 0.05,
      color: const Color(0xFF06B6D4).withValues(alpha: 0.45),
      drawFoam: true,
    );
    drawWave(
      yStart: h * 0.68,
      amplitude: h * 0.06,
      color: const Color(0xFF0D9488).withValues(alpha: 0.55),
      drawFoam: true,
    );
    drawWave(
      yStart: h * 0.80,
      amplitude: h * 0.055,
      color: const Color(0xFF115E59).withValues(alpha: 0.72),
      drawFoam: true,
    );

    final sparklePaint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    canvas.drawCircle(Offset(w * 0.72, h * 0.64), 2.0, sparklePaint);
    canvas.drawCircle(Offset(w * 0.80, h * 0.71), 1.6, sparklePaint);
    canvas.drawCircle(Offset(w * 0.64, h * 0.75), 1.8, sparklePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// ២. រចនាបថ VIP & Luxury (Obsidian Gold, Carbon Fiber, Dark Marble)
// ============================================================================

/// ៥. ខ្មៅមាស VIP (ផ្ទៃខ្មៅគ្រើមលាយខ្សែបន្ទាត់ធរណីមាត្រពណ៌មាសស្ដើងៗ)
class _ObsidianGoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ពន្លឺមាសស្រាលៗនៅជ្រុងលើស្តាំ និងជ្រុងក្រោមឆ្វេង
    final topRightGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFD4AF37).withValues(alpha: 0.22),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.88, h * 0.14),
              radius: w * 0.62,
            ),
          );
    canvas.drawCircle(Offset(w * 0.88, h * 0.14), w * 0.62, topRightGlow);

    final bottomLeftGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFB45309).withValues(alpha: 0.18),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.12, h * 0.86),
              radius: w * 0.58,
            ),
          );
    canvas.drawCircle(Offset(w * 0.12, h * 0.86), w * 0.58, bottomLeftGlow);

    // ខ្សែបន្ទាត់បញ្ឆិតពណ៌មាសឆ្មារៗបែប VIP Art-Deco
    final goldLine = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          const Color(0xFFF5D061).withValues(alpha: 0.55),
          const Color(0xFFD4AF37).withValues(alpha: 0.28),
          Colors.transparent,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final thinGoldLine = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (int i = -2; i <= 5; i++) {
      final offset = i * (w * 0.26);
      canvas.drawLine(
        Offset(offset, 0),
        Offset(offset + h * 0.58, h),
        i.isEven ? goldLine : thinGoldLine,
      );
    }

    // ខ្សែកាត់ទ្រូងមាសប្រសព្វគ្នា
    canvas.drawLine(Offset(w * 0.15, h), Offset(w, h * 0.18), goldLine);
    canvas.drawLine(Offset(0, h * 0.72), Offset(w * 0.78, 0), thinGoldLine);

    // ចតុកោណពេជ្រមាសនៅចំកណ្តាល
    final cx = w * 0.5;
    final cy = h * 0.5;
    final rx = w * 0.36;
    final ry = h * 0.24;
    final diamond = Path()
      ..moveTo(cx, cy - ry)
      ..lineTo(cx + rx, cy)
      ..lineTo(cx, cy + ry)
      ..lineTo(cx - rx, cy)
      ..close();
    canvas.drawPath(diamond, thinGoldLine);

    // ស៊ុមមាសជុំវិញ
    canvas.drawRect(
      Rect.fromLTRB(10, 10, w - 10, h - 10),
      Paint()
        ..color = const Color(0xFFD4AF37).withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// ៦. កាបូនស្ព័រ (លំនាំត្បាញ Carbon Fiber ពណ៌ខ្មៅងងឹតមាំទាំ)
class _CarbonFiberPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final cell = (math.min(w, h) / 14).clamp(12.0, 20.0);
    final half = cell / 2;

    final darkWeave = Paint()..color = const Color(0xFF0A0C0F);
    final lightWeave = Paint()
      ..color = const Color(0xFF2D333D).withValues(alpha: 0.72);
    final sheenLine = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    int rowIndex = 0;
    for (double y = 0; y < h + cell; y += half) {
      final isShifted = rowIndex.isOdd;
      for (double x = isShifted ? -half : 0; x < w + cell; x += cell) {
        final tileRect = Rect.fromLTWH(x + 1, y + 1, half - 2, half - 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(tileRect, const Radius.circular(2)),
          lightWeave,
        );
        canvas.drawLine(
          Offset(tileRect.left + 1, tileRect.top + 1),
          Offset(tileRect.right - 1, tileRect.top + 1),
          sheenLine,
        );

        final darkRect = Rect.fromLTWH(x + half + 1, y + 1, half - 2, half - 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(darkRect, const Radius.circular(2)),
          darkWeave,
        );
      }
      rowIndex++;
    }

    // ពន្លឺចាំងបញ្ឆិតស្រាលៗលើផ្ទៃកាបូន
    final diagonalSheen = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.08),
          Colors.transparent,
          Colors.black.withValues(alpha: 0.45),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), diagonalSheen);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// ៧. ថ្មម៉ាបខ្មៅ (ផ្ទៃថ្មម៉ាបខ្មៅមានសរសៃឆ្នូតពណ៌ប្រាក់ និងមាស)
class _DarkMarblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ផ្សែងពណ៌ប្រផេះចាស់បែបផ្ទៃថ្មម៉ាបធម្មជាតិ
    final smokeSpots = [
      (Offset(w * 0.22, h * 0.25), w * 0.45, const Color(0xFF334155)),
      (Offset(w * 0.78, h * 0.62), w * 0.50, const Color(0xFF27272A)),
      (Offset(w * 0.45, h * 0.85), w * 0.42, const Color(0xFF3F3F46)),
    ];
    for (final spot in smokeSpots) {
      final p = Paint()
        ..shader = RadialGradient(
          colors: [spot.$3.withValues(alpha: 0.30), Colors.transparent],
        ).createShader(Rect.fromCircle(center: spot.$1, radius: spot.$2));
      canvas.drawCircle(spot.$1, spot.$2, p);
    }

    void drawVein(Path path, Color color, double width) {
      // ស្រទាប់ព្រិលខាងក្រៅ
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 4.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      // សរសៃច្បាស់ខាងក្នុង
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.58)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    // សរសៃមាសចម្បងទី ១
    final goldVein1 = Path()
      ..moveTo(-w * 0.05, h * 0.18)
      ..cubicTo(w * 0.22, h * 0.28, w * 0.34, h * 0.16, w * 0.56, h * 0.42)
      ..cubicTo(w * 0.72, h * 0.60, w * 0.82, h * 0.54, w * 1.06, h * 0.74);
    drawVein(goldVein1, const Color(0xFFE5C158), 1.4);

    // សរសៃមាសបែកមែក
    final goldBranch = Path()
      ..moveTo(w * 0.48, h * 0.34)
      ..quadraticBezierTo(w * 0.64, h * 0.26, w * 0.86, h * 0.12);
    drawVein(goldBranch, const Color(0xFFD4AF37), 0.9);

    // សរសៃប្រាក់ទី ២
    final silverVein1 = Path()
      ..moveTo(w * 0.12, -h * 0.05)
      ..cubicTo(w * 0.26, h * 0.22, w * 0.16, h * 0.48, w * 0.42, h * 0.66)
      ..cubicTo(w * 0.60, h * 0.78, w * 0.56, h * 0.90, w * 0.76, h * 1.05);
    drawVein(silverVein1, const Color(0xFFE2E8F0), 1.2);

    // សរសៃប្រាក់ឆ្មារទី ៣
    final silverVein2 = Path()
      ..moveTo(-w * 0.04, h * 0.72)
      ..cubicTo(w * 0.24, h * 0.64, w * 0.46, h * 0.82, w * 0.94, h * 0.44);
    drawVein(silverVein2, const Color(0xFFCBD5E1), 0.85);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// ៣. រចនាបថទំនើប 3D & លំហ (Cosmic Starlight, Cyber Neon Mesh, Golden Silk Waves)
// ============================================================================

/// ៨. លំហផ្កាយរាត្រី (ពពក Nebula ពណ៌ស្វាយខៀវ + ផ្កាយភ្លឺផ្លេកៗ + អាចម៍ផ្កាយ)
class _CosmicStarlightPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ពពកលំហ Nebula ពណ៌ស្វាយ និងខៀវ
    final nebulae = [
      (Offset(w * 0.24, h * 0.28), w * 0.58, const Color(0xFF7C3AED), 0.34),
      (Offset(w * 0.78, h * 0.64), w * 0.62, const Color(0xFF2563EB), 0.32),
      (Offset(w * 0.56, h * 0.36), w * 0.44, const Color(0xFF06B6D4), 0.20),
      (Offset(w * 0.20, h * 0.82), w * 0.48, const Color(0xFFC026D3), 0.22),
    ];
    for (final n in nebulae) {
      final p = Paint()
        ..shader = RadialGradient(
          colors: [
            n.$3.withValues(alpha: n.$4),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: n.$1, radius: n.$2));
      canvas.drawCircle(n.$1, n.$2, p);
    }

    // ផ្កាយតូចៗរាយប៉ាយពេញមេឃ
    const stars = [
      (0.08, 0.10, 1.3, 0.85),
      (0.18, 0.22, 1.0, 0.60),
      (0.27, 0.08, 1.8, 0.95),
      (0.36, 0.30, 1.1, 0.70),
      (0.45, 0.14, 1.4, 0.80),
      (0.58, 0.09, 1.2, 0.65),
      (0.67, 0.24, 2.0, 0.95),
      (0.79, 0.12, 1.3, 0.75),
      (0.89, 0.28, 1.5, 0.85),
      (0.14, 0.46, 1.2, 0.70),
      (0.32, 0.54, 1.9, 0.90),
      (0.52, 0.44, 1.0, 0.55),
      (0.72, 0.48, 1.4, 0.80),
      (0.86, 0.56, 1.1, 0.65),
      (0.10, 0.72, 1.6, 0.85),
      (0.26, 0.78, 1.2, 0.70),
      (0.48, 0.68, 1.5, 0.80),
      (0.64, 0.80, 1.9, 0.92),
      (0.82, 0.76, 1.2, 0.70),
      (0.92, 0.88, 1.4, 0.80),
      (0.38, 0.90, 1.1, 0.65),
      (0.19, 0.92, 1.3, 0.75),
    ];

    for (final s in stars) {
      final center = Offset(w * s.$1, h * s.$2);
      canvas.drawCircle(
        center,
        s.$3,
        Paint()..color = Colors.white.withValues(alpha: s.$4),
      );
      // ពន្លឺជ្រុង ៤ ជុំវិញផ្កាយធំៗ
      if (s.$3 >= 1.8) {
        final crossPaint = Paint()
          ..color = const Color(0xFFE0F2FE).withValues(alpha: 0.70)
          ..strokeWidth = 0.9
          ..strokeCap = StrokeCap.round;
        final arm = s.$3 * 3.4;
        canvas.drawLine(
          Offset(center.dx - arm, center.dy),
          Offset(center.dx + arm, center.dy),
          crossPaint,
        );
        canvas.drawLine(
          Offset(center.dx, center.dy - arm),
          Offset(center.dx, center.dy + arm),
          crossPaint,
        );
      }
    }

    // ពន្លឺអាចម៍ផ្កាយធ្លាក់ស្រាលៗ
    final meteorStart = Offset(w * 0.74, h * 0.16);
    final meteorEnd = Offset(w * 0.54, h * 0.28);
    final meteorPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.80),
          const Color(0xFF38BDF8).withValues(alpha: 0.35),
          Colors.transparent,
        ],
      ).createShader(Rect.fromPoints(meteorStart, meteorEnd))
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(meteorStart, meteorEnd, meteorPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// ៩. ពន្លឺ 3D Neon (Mesh Gradient មូលៗភ្លឺព្រិលៗ ខៀវ Cyan + ស្វាយ + ផ្កាឈូក)
class _CyberNeonMeshPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final orbs = [
      (Offset(w * 0.18, h * 0.22), w * 0.62, const Color(0xFF06B6D4), 0.62),
      (Offset(w * 0.85, h * 0.26), w * 0.58, const Color(0xFF8B5CF6), 0.64),
      (Offset(w * 0.74, h * 0.78), w * 0.66, const Color(0xFFEC4899), 0.55),
      (Offset(w * 0.22, h * 0.82), w * 0.56, const Color(0xFF3B82F6), 0.54),
      (Offset(w * 0.52, h * 0.50), w * 0.42, const Color(0xFF22D3EE), 0.24),
    ];

    for (final orb in orbs) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            orb.$3.withValues(alpha: orb.$4),
            orb.$3.withValues(alpha: orb.$4 * 0.35),
            Colors.transparent,
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromCircle(center: orb.$1, radius: orb.$2));
      canvas.drawCircle(orb.$1, orb.$2, paint);
    }

    // រង្វង់កញ្ចក់ 3D ស្តើងៗបន្ថែមជម្រៅបែប Fintech
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(Offset(w * 0.82, h * 0.22), w * 0.22, ringPaint);
    canvas.drawCircle(Offset(w * 0.16, h * 0.78), w * 0.26, ringPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// ១០. រលកសូត្រមាស (ខ្សែរលកកោងៗទន់ភ្លន់ លាយពន្លឺមាសស្រាលៗ មិនរំខានអក្សរ)
class _GoldenSilkWavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ពន្លឺមាសកក់ក្តៅនៅពីក្រោយរលកសូត្រ
    final warmGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFF59E0B).withValues(alpha: 0.24),
              const Color(0xFFB45309).withValues(alpha: 0.10),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.52, h * 0.46),
              radius: w * 0.72,
            ),
          );
    canvas.drawCircle(Offset(w * 0.52, h * 0.46), w * 0.72, warmGlow);

    // ខ្សែរលកសូត្រ ១២ ស្រទាប់កោងទន់ភ្លន់
    for (int i = 0; i < 12; i++) {
      final t = i / 11.0;
      final baseY = h * (0.24 + t * 0.46);
      final shift = (t - 0.5) * h * 0.14;

      final path = Path()..moveTo(-w * 0.05, baseY + shift * 0.4);
      path.cubicTo(
        w * 0.28,
        baseY - h * 0.14 + shift,
        w * 0.64,
        baseY + h * 0.16 - shift * 0.6,
        w * 1.05,
        baseY - h * 0.04 + shift * 0.3,
      );

      final alpha = (0.12 + (1.0 - (t - 0.5).abs() * 2) * 0.34).clamp(
        0.10,
        0.48,
      );

      final wavePaint = Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFB45309).withValues(alpha: alpha * 0.4),
            const Color(0xFFFDE047).withValues(alpha: alpha),
            const Color(0xFFD97706).withValues(alpha: alpha * 0.85),
            const Color(0xFFF59E0B).withValues(alpha: alpha * 0.35),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 + (1.0 - (t - 0.5).abs() * 2) * 1.1;

      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// Widget បង្ហាញផ្ទៃខាងក្រោយលើកម្មវិធីទាំងមូល និងអេក្រង់ជ្រើសរើសផ្ទៃខាងក្រោយ
// ============================================================================

class AppBackgroundLayer extends StatelessWidget {
  final String bgType;
  final String bgPresetId;
  final String bgCustomBase64;
  final bool isDark;
  final bool isGlobal;

  const AppBackgroundLayer({
    super.key,
    required this.bgType,
    required this.bgPresetId,
    required this.bgCustomBase64,
    required this.isDark,
    this.isGlobal = false,
  });

  @override
  Widget build(BuildContext context) {
    if (bgType == 'preset' && bgPresetId.isNotEmpty) {
      final preset = _bgPresets.firstWhere(
        (p) => p.id == bgPresetId,
        orElse: () => _bgPresets.first,
      );
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _PresetArtworkCanvas(preset: preset),
            Container(
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: isDark ? 0.28 : 0.08,
              ),
            ),
          ],
        ),
      );
    }

    if (bgType == 'custom' && bgCustomBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(bgCustomBase64);
        return Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(bytes, fit: BoxFit.cover),
            Container(
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: isDark ? 0.42 : 0.16,
              ),
            ),
          ],
        );
      } catch (_) {}
    }

    return const SizedBox.shrink();
  }
}

class BackgroundPickerScreen extends StatefulWidget {
  const BackgroundPickerScreen({super.key});

  @override
  State<BackgroundPickerScreen> createState() => _BackgroundPickerScreenState();
}

class _BackgroundPickerScreenState extends State<BackgroundPickerScreen> {
  bool _isSaving = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _showMsg(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _applyBackground({
    required String bgType,
    String bgPresetId = '',
    String bgCustomBase64 = '',
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final isEn = AppSettings.isEnglish;

    setState(() => _isSaving = true);
    try {
      AppSettings.setBackground(
        bgType: bgType,
        bgPresetId: bgPresetId,
        bgCustomBase64: bgCustomBase64,
      );
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'bgType': bgType,
        'bgPresetId': bgPresetId,
        'bgCustomBase64': bgCustomBase64,
      }, SetOptions(merge: true));

      _showMsg(
        _txt(
          isEn,
          'បានផ្លាស់ប្តូររូបភាពផ្ទៃខាងក្រោយរួចរាល់!',
          'Wallpaper updated!',
        ),
      );
    } catch (e) {
      _showMsg('${_txt(isEn, 'មានបញ្ហា៖', 'Error:')} $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickCustomWallpaper() async {
    final isEn = AppSettings.isEnglish;
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 70,
      );
      if (file == null) return;

      setState(() => _isSaving = true);
      final rawBytes = await file.readAsBytes();
      String encoded;

      try {
        final codec = await ui.instantiateImageCodec(
          rawBytes,
          targetWidth: 720,
        );
        final frame = await codec.getNextFrame();
        final byteData = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        frame.image.dispose();
        codec.dispose();
        encoded = byteData != null
            ? base64Encode(byteData.buffer.asUint8List())
            : base64Encode(rawBytes);
      } catch (_) {
        encoded = base64Encode(rawBytes);
      }

      if (encoded.length > 850000) {
        encoded = base64Encode(rawBytes);
      }
      if (encoded.length > 900000) {
        throw Exception(
          _txt(
            isEn,
            'រូបភាពធំពេក សូមជ្រើសរើសរូបភាពតូចជាងនេះ',
            'Image too large, please choose a smaller photo',
          ),
        );
      }

      await _applyBackground(bgType: 'custom', bgCustomBase64: encoded);
    } catch (e) {
      _showMsg(e.toString().replaceFirst('Exception: ', ''), isError: true);
      if (mounted) setState(() => _isSaving = false);
    }
  }

  (String, Color)? _badgeForCategory(_BgCategory cat) {
    switch (cat) {
      case _BgCategory.heritage:
        return ('KH', Colors.amberAccent);
      case _BgCategory.vip:
        return ('VIP', const Color(0xFFF5D061));
      case _BgCategory.modern:
        return ('3D', const Color(0xFF38BDF8));
      case _BgCategory.classic:
        return null;
    }
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required Color iconColor,
    required String title,
  }) {
    return Row(
      children: [
        Icon(icon, size: 19, color: iconColor),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildPresetGrid({
    required List<_BgPreset> presets,
    required AppBackgroundState currentBg,
    required bool isEn,
    double aspectRatio = 1.28,
  }) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: presets.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: aspectRatio,
      ),
      itemBuilder: (context, index) {
        final preset = presets[index];
        final selected =
            currentBg.bgType == 'preset' && currentBg.bgPresetId == preset.id;
        final badge = _badgeForCategory(preset.category);

        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _isSaving
              ? null
              : () => _applyBackground(bgType: 'preset', bgPresetId: preset.id),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: selected
                  ? Border.all(color: Colors.amberAccent, width: 3)
                  : Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                      width: 1,
                    ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(selected ? 15 : 17),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _PresetArtworkCanvas(preset: preset),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.62),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.45, 1.0],
                      ),
                    ),
                  ),
                  if (badge != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.52),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: badge.$2.withValues(alpha: 0.65),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          badge.$1,
                          style: TextStyle(
                            color: badge.$2,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                  if (selected)
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.amberAccent,
                        size: 22,
                      ),
                    ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Text(
                      isEn ? preset.nameEn : preset.nameKm,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        shadows: [
                          Shadow(
                            color: Colors.black54,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    final heritagePresets = _bgPresets
        .where((p) => p.category == _BgCategory.heritage)
        .toList();
    final vipPresets = _bgPresets
        .where((p) => p.category == _BgCategory.vip)
        .toList();
    final modernPresets = _bgPresets
        .where((p) => p.category == _BgCategory.modern)
        .toList();
    final classicPresets = _bgPresets
        .where((p) => p.category == _BgCategory.classic)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'កែអេក្រង់ដើម (Wallpaper)', 'Edit Home Screen')),
      ),
      body: ValueListenableBuilder<AppBackgroundState>(
        valueListenable: AppSettings.background,
        builder: (context, bg, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _isSaving ? null : _pickCustomWallpaper,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.photo_library_rounded),
                            label: Text(
                              _txt(isEn, 'រើសរូបពីទូរស័ព្ទ', 'From Gallery'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isSaving
                                ? null
                                : () => _applyBackground(bgType: 'none'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: cardColor,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.restore_rounded),
                            label: Text(_txt(isEn, 'ផ្ទៃដើម', 'Default')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ក្រុមទី ១៖ រចនាបថកម្ពុជា & ប្រណីត
                    _buildSectionHeader(
                      icon: Icons.temple_buddhist_rounded,
                      iconColor: const Color(0xFFD97706),
                      title: _txt(
                        isEn,
                        'រចនាបថកម្ពុជា & ប្រណីត',
                        'Cambodia & Heritage',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildPresetGrid(
                      presets: heritagePresets,
                      currentBg: bg,
                      isEn: isEn,
                      aspectRatio: 1.25,
                    ),
                    const SizedBox(height: 22),

                    // ក្រុមទី ២៖ រចនាបថ VIP & Luxury
                    _buildSectionHeader(
                      icon: Icons.workspace_premium_rounded,
                      iconColor: const Color(0xFFEAB308),
                      title: _txt(isEn, 'រចនាបថ VIP & Luxury', 'VIP & Luxury'),
                    ),
                    const SizedBox(height: 10),
                    _buildPresetGrid(
                      presets: vipPresets,
                      currentBg: bg,
                      isEn: isEn,
                      aspectRatio: 1.25,
                    ),
                    const SizedBox(height: 22),

                    // ក្រុមទី ៣៖ រចនាបថទំនើប 3D & លំហ
                    _buildSectionHeader(
                      icon: Icons.auto_awesome_rounded,
                      iconColor: const Color(0xFF0EA5E9),
                      title: _txt(
                        isEn,
                        'រចនាបថទំនើប 3D & លំហ',
                        'Modern 3D & Space',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildPresetGrid(
                      presets: modernPresets,
                      currentBg: bg,
                      isEn: isEn,
                      aspectRatio: 1.25,
                    ),
                    const SizedBox(height: 22),

                    // ក្រុមទី ៤៖ ពណ៌បែបសាមញ្ញ
                    _buildSectionHeader(
                      icon: Icons.palette_outlined,
                      iconColor: const Color(0xFF0077B6),
                      title: _txt(
                        isEn,
                        'ផ្ទៃខាងក្រោយស្រាប់ (Classic)',
                        'Classic Wallpapers',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildPresetGrid(
                      presets: classicPresets,
                      currentBg: bg,
                      isEn: isEn,
                      aspectRatio: 1.45,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
