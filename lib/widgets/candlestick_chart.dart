import 'dart:math';
import 'package:flutter/material.dart';
import '../models/skin_market_models.dart';
import '../theme/app_colors.dart';

enum LineType { horizontal, trend }

class UserChartLine {
  final String id;
  final LineType type;
  final double price; // Yatay çizgi için kilitli fiyat
  final Offset startPercent; // Trend çizgisi için bağıl başlangıç (0..1)
  final Offset endPercent; // Trend çizgisi için bağıl bitiş (0..1)
  final Color color;

  UserChartLine({
    required this.id,
    required this.type,
    required this.price,
    this.startPercent = Offset.zero,
    this.endPercent = Offset.zero,
    this.color = AppColors.gold,
  });
}

class CandlestickChart extends StatefulWidget {
  final List<CandleData> candles;
  final double currentPrice;
  final bool isPositive;
  final double height;

  const CandlestickChart({
    super.key,
    required this.candles,
    required this.currentPrice,
    this.isPositive = true,
    this.height = 260,
  });

  @override
  State<CandlestickChart> createState() => _CandlestickChartState();
}

class _CandlestickChartState extends State<CandlestickChart> {
  int? _hoveredIndex;
  bool _isDrawingMode = false;
  LineType _selectedLineType = LineType.horizontal;
  Color _selectedColor = AppColors.gold; // Varsayılan Altın Sarısı / Vurgu Rengi

  final List<UserChartLine> _customLines = [];
  Offset? _dragStart;
  Offset? _currentDrag;

  @override
  Widget build(BuildContext context) {
    if (widget.candles.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: Text(
            'Veri bekleniyor...',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
      );
    }

    final activeCandle = (_hoveredIndex != null &&
            _hoveredIndex! >= 0 &&
            _hoveredIndex! < widget.candles.length)
        ? widget.candles[_hoveredIndex!]
        : widget.candles.last;

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF070F22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF142445), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // 1. Üst Bilgi Satırı (O, H, L, C + Çizim Modu Butonları)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: const Color(0xFF0B1733),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: activeCandle.isBullish
                        ? const Color(0xFF00E676)
                        : const Color(0xFFFF3D57),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildStat('O:', activeCandle.open),
                        const SizedBox(width: 10),
                        _buildStat('High:', activeCandle.high),
                        const SizedBox(width: 10),
                        _buildStat('Low:', activeCandle.low),
                        const SizedBox(width: 10),
                        _buildStat('Close:', activeCandle.close,
                            isHighlighted: true,
                            isBullish: activeCandle.isBullish),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Çizim Modu Aç / Kapat Butonu
                InkWell(
                  onTap: () {
                    setState(() {
                      _isDrawingMode = !_isDrawingMode;
                    });
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isDrawingMode
                          ? AppColors.gold
                          : const Color(0xFF142445),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.draw,
                          size: 13,
                          color: _isDrawingMode ? Colors.black : AppColors.gold,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isDrawingMode ? 'ÇİZİM AÇIK' : 'ÇİZGİ EKLE',
                          style: TextStyle(
                            color: _isDrawingMode ? Colors.black : Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Çizim Araç Çubuğu (Çizim Modu Aktifken Gözükür)
          if (_isDrawingMode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              color: const Color(0xFF101C38),
              child: Row(
                children: [
                  // Yatay Çizgi Seçeneği
                  _buildToolButton(
                    label: 'Yatay Çizgi',
                    icon: Icons.horizontal_rule,
                    isSelected: _selectedLineType == LineType.horizontal,
                    onTap: () => setState(() => _selectedLineType = LineType.horizontal),
                  ),
                  const SizedBox(width: 6),
                  // Trend Çizgisi Seçeneği
                  _buildToolButton(
                    label: 'Trend',
                    icon: Icons.trending_up,
                    isSelected: _selectedLineType == LineType.trend,
                    onTap: () => setState(() => _selectedLineType = LineType.trend),
                  ),
                  const SizedBox(width: 8),
                  // Renk Seçiciler
                  _buildColorDot(const Color(0xFFFFD700)), // Sarı
                  _buildColorDot(const Color(0xFF00E676)), // Yeşil
                  _buildColorDot(const Color(0xFFFF3D57)), // Kırmızı
                  _buildColorDot(const Color(0xFF29B6F6)), // Mavi
                  const Spacer(),
                  // Geri Al Butonu
                  if (_customLines.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.undo, size: 16, color: Colors.white70),
                      tooltip: 'Son çizgiyi geri al',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() {
                          _customLines.removeLast();
                        });
                      },
                    ),
                  // Temizle Butonu
                  if (_customLines.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.delete_sweep, size: 16, color: Colors.redAccent),
                      tooltip: 'Tüm çizgileri temizle',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() {
                          _customLines.clear();
                        });
                      },
                    ),
                ],
              ),
            ),

          // 3. Bilgilendirme İpucu (Çizim Modunda)
          if (_isDrawingMode)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              color: const Color(0xFF142445),
              child: Text(
                _selectedLineType == LineType.horizontal
                    ? '💡 Grafikte istediğiniz seviyeye dokunun: Otomatik yatay fiyat çizgisi eklenir.'
                    : '💡 Parmağınızla basılı tutup sürükleyin: Serbest trend çizgisi çizilir.',
                style: const TextStyle(color: AppColors.gold, fontSize: 10),
              ),
            ),

          // 4. Çizim Alanı (Mum Grafiği + Kullanıcı Çizgileri - Sütun çizgileri kaldırıldı)
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, constraints.maxHeight);
                return GestureDetector(
                  onTapDown: (details) {
                    if (_isDrawingMode) {
                      _handleDrawTap(details.localPosition, size);
                    } else {
                      _handleTouch(details.localPosition.dx, size.width);
                    }
                  },
                  onTapUp: (_) {
                    if (!_isDrawingMode) {
                      setState(() => _hoveredIndex = null);
                    }
                  },
                  onHorizontalDragStart: (details) {
                    if (_isDrawingMode && _selectedLineType == LineType.trend) {
                      setState(() {
                        _dragStart = details.localPosition;
                        _currentDrag = details.localPosition;
                      });
                    }
                  },
                  onHorizontalDragUpdate: (details) {
                    if (_isDrawingMode && _selectedLineType == LineType.trend) {
                      setState(() {
                        _currentDrag = details.localPosition;
                      });
                    } else if (!_isDrawingMode) {
                      _handleTouch(details.localPosition.dx, size.width);
                    }
                  },
                  onHorizontalDragEnd: (_) {
                    if (_isDrawingMode && _selectedLineType == LineType.trend) {
                      _finishTrendLine(size);
                    } else if (!_isDrawingMode) {
                      setState(() => _hoveredIndex = null);
                    }
                  },
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _CandlestickPainter(
                      candles: widget.candles,
                      hoveredIndex: _hoveredIndex,
                      customLines: _customLines,
                      dragStart: _dragStart,
                      currentDrag: _currentDrag,
                      dragColor: _selectedColor,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _handleTouch(double dx, double width) {
    if (widget.candles.isEmpty || width <= 0) return;
    final count = widget.candles.length;
    final index = (dx / width * count).floor().clamp(0, count - 1);
    setState(() {
      _hoveredIndex = index;
    });
  }

  void _handleDrawTap(Offset localPos, Size size) {
    if (widget.candles.isEmpty || size.height <= 0) return;

    // Yatay Çizgi Modu: Dokunulan Y koordinatının denk geldiği fiyatı hesapla
    if (_selectedLineType == LineType.horizontal) {
      double minPrice = double.infinity;
      double maxPrice = -double.infinity;
      for (final c in widget.candles) {
        if (c.low < minPrice) minPrice = c.low;
        if (c.high > maxPrice) maxPrice = c.high;
      }
      final priceRange = maxPrice - minPrice;
      final chartMin = max(0.01, minPrice - priceRange * 0.10);
      final chartMax = maxPrice + priceRange * 0.10;
      final effectiveRange = chartMax - chartMin;

      final yRatio = (1.0 - (localPos.dy / size.height)).clamp(0.0, 1.0);
      final clickedPrice = chartMin + (yRatio * effectiveRange);

      setState(() {
        _customLines.add(
          UserChartLine(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            type: LineType.horizontal,
            price: double.parse(clickedPrice.toStringAsFixed(2)),
            color: _selectedColor,
          ),
        );
      });
    }
  }

  void _finishTrendLine(Size size) {
    if (_dragStart != null && _currentDrag != null && size.width > 0 && size.height > 0) {
      final p1 = Offset(
        (_dragStart!.dx / size.width).clamp(0.0, 1.0),
        (_dragStart!.dy / size.height).clamp(0.0, 1.0),
      );
      final p2 = Offset(
        (_currentDrag!.dx / size.width).clamp(0.0, 1.0),
        (_currentDrag!.dy / size.height).clamp(0.0, 1.0),
      );

      // Çok küçük tıklamalar yerine belli bir uzunluğu olan sürüklemeleri çizgi kabul et
      final dist = (_currentDrag! - _dragStart!).distance;
      if (dist > 15) {
        setState(() {
          _customLines.add(
            UserChartLine(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              type: LineType.trend,
              price: 0,
              startPercent: p1,
              endPercent: p2,
              color: _selectedColor,
            ),
          );
        });
      }
    }
    setState(() {
      _dragStart = null;
      _currentDrag = null;
    });
  }

  Widget _buildToolButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.gold : const Color(0xFF1B2A4A),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected ? Colors.black : Colors.white70,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorDot(Color color) {
    final isSelected = _selectedColor == color;
    return GestureDetector(
      onTap: () => setState(() => _selectedColor = color),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? Colors.white : Colors.transparent,
            width: 1.8,
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String label, double value,
      {bool isHighlighted = false, bool isBullish = true}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8B9CB8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 3),
        Text(
          '\$${value.toStringAsFixed(2)}',
          style: TextStyle(
            color: isHighlighted
                ? (isBullish ? const Color(0xFF00E676) : const Color(0xFFFF3D57))
                : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _CandlestickPainter extends CustomPainter {
  final List<CandleData> candles;
  final int? hoveredIndex;
  final List<UserChartLine> customLines;
  final Offset? dragStart;
  final Offset? currentDrag;
  final Color dragColor;

  _CandlestickPainter({
    required this.candles,
    required this.hoveredIndex,
    required this.customLines,
    this.dragStart,
    this.currentDrag,
    this.dragColor = const Color(0xFFFFD700),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    final width = size.width;
    final height = size.height;

    // 1. Arka Plan Izgara Çizgileri (Grid Lines)
    final gridPaint = Paint()
      ..color = const Color(0xFF132247)
      ..strokeWidth = 1.0;

    // Yatay grid çizgileri
    const horizSteps = 5;
    for (int i = 1; i <= horizSteps; i++) {
      final y = height * (i / (horizSteps + 1));
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // Dikey grid çizgileri
    const vertSteps = 6;
    for (int i = 1; i <= vertSteps; i++) {
      final x = width * (i / (vertSteps + 1));
      canvas.drawLine(Offset(x, 0), Offset(x, height), gridPaint);
    }

    // 2. Destek / Direnç ve Orta Referans Çizgileri
    final resistanceLinePaint = Paint()
      ..color = const Color(0xFF4A6588).withAlpha(153)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(0, height * 0.15),
      Offset(width, height * 0.15),
      resistanceLinePaint,
    );

    final supportLinePaint = Paint()
      ..color = const Color(0xFF4A6588).withAlpha(153)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(0, height * 0.85),
      Offset(width, height * 0.85),
      supportLinePaint,
    );

    // Kırmızı yatay referans çizgisi
    final centerTrendPaint = Paint()
      ..color = const Color(0xFFFF3355).withAlpha(216)
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(0, height * 0.50),
      Offset(width, height * 0.50),
      centerTrendPaint,
    );

    // 3. Min/Max Hesaplama (Tüm yükseklik mum grafiğine ayrıldı)
    double minPrice = double.infinity;
    double maxPrice = -double.infinity;

    for (final c in candles) {
      if (c.low < minPrice) minPrice = c.low;
      if (c.high > maxPrice) maxPrice = c.high;
    }

    if (minPrice == maxPrice) {
      minPrice *= 0.95;
      maxPrice *= 1.05;
    }
    // Rahat görünüm için nefes payı
    final priceRange = (maxPrice - minPrice);
    final chartMin = max(0.01, minPrice - priceRange * 0.10);
    final chartMax = maxPrice + priceRange * 0.10;
    final effectiveRange = chartMax - chartMin;

    final n = candles.length;
    final slotWidth = width / n;
    final candleWidth = max(2.5, slotWidth * 0.65);

    const greenColor = Color(0xFF00E676);
    const redColor = Color(0xFFFF3D57);

    final greenPaint = Paint()
      ..color = greenColor
      ..style = PaintingStyle.fill;

    final redPaint = Paint()
      ..color = redColor
      ..style = PaintingStyle.fill;

    final wickPaint = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < n; i++) {
      final c = candles[i];
      final isBull = c.isBullish;
      final xCenter = (i * slotWidth) + (slotWidth / 2);

      final yHigh = height - ((c.high - chartMin) / effectiveRange * height);
      final yLow = height - ((c.low - chartMin) / effectiveRange * height);
      final yOpen = height - ((c.open - chartMin) / effectiveRange * height);
      final yClose = height - ((c.close - chartMin) / effectiveRange * height);

      final candleTop = min(yOpen, yClose);
      final candleBottom = max(yOpen, yClose);
      final candleHeight = max(2.0, candleBottom - candleTop);

      // Fitil
      wickPaint.color = isBull ? greenColor : redColor;
      canvas.drawLine(Offset(xCenter, yHigh), Offset(xCenter, yLow), wickPaint);

      // Gövde
      final bodyRect = Rect.fromCenter(
        center: Offset(xCenter, candleTop + candleHeight / 2),
        width: candleWidth,
        height: candleHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bodyRect, const Radius.circular(1.0)),
        isBull ? greenPaint : redPaint,
      );
    }

    // 5. KULLANICININ EKLEDİĞİ ÇİZGİLER (Yatay Seviyeler & Trend Çizgileri)
    for (final line in customLines) {
      final linePaint = Paint()
        ..color = line.color
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;

      if (line.type == LineType.horizontal) {
        // Yatay Fiyat Çizgisi
        final yPos = height - ((line.price - chartMin) / effectiveRange * height);

        // Kesikli / çizgi efekti
        _drawDashedHorizontalLine(canvas, 0, width, yPos, linePaint);

        // Sağ kenara şık fiyat etiketi rozeti
        final priceText = '\$${line.price.toStringAsFixed(2)}';
        _drawPriceBadge(canvas, width, yPos, priceText, line.color);
      } else {
        // Trend Çizgisi
        final p1 = Offset(line.startPercent.dx * width, line.startPercent.dy * height);
        final p2 = Offset(line.endPercent.dx * width, line.endPercent.dy * height);
        canvas.drawLine(p1, p2, linePaint);

        // Uç noktalarına küçük parıltı noktaları
        canvas.drawCircle(p1, 3.0, Paint()..color = line.color);
        canvas.drawCircle(p2, 3.0, Paint()..color = line.color);
      }
    }

    // 6. Canlı Sürükleme Çizgisi Önizlemesi (Trend Çizgisi çizilirken)
    if (dragStart != null && currentDrag != null) {
      final previewPaint = Paint()
        ..color = dragColor.withAlpha(200)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(dragStart!, currentDrag!, previewPaint);
      canvas.drawCircle(dragStart!, 3.5, previewPaint);
      canvas.drawCircle(currentDrag!, 3.5, previewPaint);
    }

    // 7. Dokunulan / İncelenen Mum Crosshair & Bilgi
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < n) {
      final xTouch = (hoveredIndex! * slotWidth) + (slotWidth / 2);
      final crosshairPaint = Paint()
        ..color = const Color(0xFFFFD700).withAlpha(180)
        ..strokeWidth = 1.0;

      canvas.drawLine(Offset(xTouch, 0), Offset(xTouch, height), crosshairPaint);
    }
  }

  void _drawDashedHorizontalLine(
      Canvas canvas, double xStart, double xEnd, double y, Paint paint) {
    const dashWidth = 6.0;
    const dashSpace = 4.0;
    double currentX = xStart;
    while (currentX < xEnd - 55) {
      canvas.drawLine(Offset(currentX, y), Offset(currentX + dashWidth, y), paint);
      currentX += dashWidth + dashSpace;
    }
  }

  void _drawPriceBadge(
      Canvas canvas, double width, double y, String text, Color color) {
    final textSpan = TextSpan(
      text: text,
      style: const TextStyle(
        color: Colors.black,
        fontSize: 9.5,
        fontWeight: FontWeight.bold,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final badgeWidth = textPainter.width + 10;
    final badgeHeight = textPainter.height + 4;
    final badgeRect = Rect.fromLTWH(
      width - badgeWidth - 2,
      y - (badgeHeight / 2),
      badgeWidth,
      badgeHeight,
    );

    final badgePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(4)),
      badgePaint,
    );

    textPainter.paint(
      canvas,
      Offset(badgeRect.left + 5, badgeRect.top + 2),
    );
  }

  @override
  bool shouldRepaint(covariant _CandlestickPainter oldDelegate) {
    return oldDelegate.candles != candles ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.customLines != customLines ||
        oldDelegate.dragStart != dragStart ||
        oldDelegate.currentDrag != currentDrag;
  }
}
