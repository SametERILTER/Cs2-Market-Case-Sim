import 'dart:async';
import 'dart:math';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../services/market_service.dart';
import '../main.dart' show CsgoCrate, CsgoCrateItem;

class Cs2CaseOpeningDialog extends StatefulWidget {
  final CsgoCrate crate;
  final MarketService marketService;
  final double Function(CsgoCrateItem item) calculateEstimatedValue;
  final void Function(BuildContext context, CsgoCrateItem wonItem, double estimatedValue)? onPromptListCustomPrice;

  const Cs2CaseOpeningDialog({
    super.key,
    required this.crate,
    required this.marketService,
    required this.calculateEstimatedValue,
    this.onPromptListCustomPrice,
  });

  @override
  State<Cs2CaseOpeningDialog> createState() => _Cs2CaseOpeningDialogState();
}

class _CaseSpinCurve extends Curve {
  const _CaseSpinCurve();

  @override
  double transformInternal(double t) {
    // Başta hızlı tık tık, son 2 saniyede sesle uyumlu 5-6 kart geçişi ve en sonda yavaş duruş
    return 1.0 - pow(1.0 - t, 2.4).toDouble();
  }
}

class _Cs2CaseOpeningDialogState extends State<Cs2CaseOpeningDialog>
    with SingleTickerProviderStateMixin {
  static const int _targetIndex = 48;
  static const int _totalItems = 60;
  static const double _cardWidth = 132.0;
  static const double _cardMargin = 8.0;
  static const double _itemExtent = _cardWidth + _cardMargin; // 140.0

  late CsgoCrateItem _wonItem;
  late double _estimatedValue;
  late List<CsgoCrateItem> _reelItems;

  final ScrollController _scrollController = ScrollController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  AnimationController? _animController;
  late CurvedAnimation _curvedAnimation;
  Timer? _revealTimer;

  double _targetScrollOffset = 0.0;
  double _viewportWidth = 360.0;
  bool _showCelebration = false;
  bool _itemHandled = false;
  bool _audioLoaded = false;
  int _lastTickIndex = -1;
  int _lastHapticMs = 0;

  @override
  void initState() {
    super.initState();
    _initSpin();
  }

  Future<void> _startSoundAndSpin({bool isReopen = false}) async {
    try {
      if (isReopen) {
        await _audioPlayer.pause();
        await _audioPlayer.seek(Duration.zero);
      } else if (!_audioLoaded) {
        await _audioPlayer.setAsset('assets/sounds/case_opening.mp3');
        await _audioPlayer.setVolume(1.0);
        _audioLoaded = true;
      }
      if (!mounted || _showCelebration) return;
      // Ses ve rulet animasyonunu aynı anda başlat (başlangıçtaki kilit açılma gecikmesi kaldırıldı)
      unawaited(_audioPlayer.play());
      _animController?.forward(from: 0.0);
    } catch (e) {
      debugPrint('Kasa sesi çalma hatası: $e');
      if (mounted && !_showCelebration) {
        _animController?.forward(from: 0.0);
      }
    }
  }

  void _precacheCrateImages() {
    final urls = <String>{
      ...widget.crate.contains.map((e) => e.imageUrl).whereType<String>(),
      ...widget.crate.containsRare.map((e) => e.imageUrl).whereType<String>(),
    };
    for (final url in urls) {
      if (url.isNotEmpty) {
        precacheImage(NetworkImage(url), context).catchError((_) {});
      }
    }
  }

  void _initSpin({bool isReopen = false}) {
    _revealTimer?.cancel();

    _wonItem = _selectWinningItem(widget.crate);
    _estimatedValue = widget.calculateEstimatedValue(_wonItem);
    _reelItems = _generateReel(widget.crate, _wonItem, _targetIndex);
    _showCelebration = false;
    _itemHandled = false;
    _lastTickIndex = -1;
    _lastHapticMs = 0;

    _animController?.dispose();
    // Giriş efekti kaldırıldığı için sesin tık ritmiyle aynı anda ~5.65s dönüş
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5650),
    );

    _curvedAnimation = CurvedAnimation(
      parent: _animController!,
      curve: const _CaseSpinCurve(),
    );

    _curvedAnimation.addListener(() {
      if (!_scrollController.hasClients) return;
      final offset = _curvedAnimation.value * _targetScrollOffset;
      _scrollController.jumpTo(offset);

      // Kart geçişlerinde hafif dokunsal tık (ilk hızlı patlamada Android titresim kuyruğunu boğmamak için 32ms sınır)
      final currentTick = (offset + (_viewportWidth / 2)) ~/ _itemExtent;
      if (currentTick != _lastTickIndex) {
        _lastTickIndex = currentTick;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - _lastHapticMs >= 32) {
          _lastHapticMs = nowMs;
          HapticFeedback.selectionClick();
        }
      }
    });

    _animController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
        // Duruştan ~750 ms sonra açılma sesiyle birlikte sonuç kartını göster
        _revealTimer?.cancel();
        _revealTimer = Timer(const Duration(milliseconds: 750), () {
          if (mounted) {
            setState(() {
              _showCelebration = true;
            });
          }
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _viewportWidth = MediaQuery.of(context).size.width - 44;
      final targetItemCenter = (_targetIndex * _itemExtent) + (_cardWidth / 2) + (_cardMargin / 2);
      final jitter = (Random().nextDouble() - 0.5) * (_cardWidth * 0.65);
      _targetScrollOffset = targetItemCenter - (_viewportWidth / 2) + jitter;
      if (_targetScrollOffset < 0) _targetScrollOffset = 0;

      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }

      if (!isReopen) {
        _precacheCrateImages();
      }
      _startSoundAndSpin(isReopen: isReopen);
    });
  }

  CsgoCrateItem _selectWinningItem(CsgoCrate crate) {
    final random = Random();
    final roll = random.nextDouble() * 100;

    // CS2 Authentic Case Odds:
    // Rare Special (Gold Knife/Gloves): 0.26%
    // Covert (Red): 0.64% (roll 0.26 .. 0.90)
    // Classified (Pink): 3.20% (roll 0.90 .. 4.10)
    // Restricted (Purple): 15.98% (roll 4.10 .. 20.08)
    // Mil-Spec (Blue): 79.92% (roll 20.08 .. 100.0)

    final rares = crate.containsRare;
    final coverts = crate.contains.where((i) {
      final r = (i.rarityName ?? '').toLowerCase();
      return r.contains('covert') || r.contains('gizli') || (i.rarityColor?.toLowerCase().contains('eb4b4b') ?? false);
    }).toList();
    final classifieds = crate.contains.where((i) {
      final r = (i.rarityName ?? '').toLowerCase();
      return r.contains('classified') || r.contains('pembe') || (i.rarityColor?.toLowerCase().contains('d32ce6') ?? false);
    }).toList();
    final restricteds = crate.contains.where((i) {
      final r = (i.rarityName ?? '').toLowerCase();
      return r.contains('restricted') || r.contains('mor') || (i.rarityColor?.toLowerCase().contains('8847ff') ?? false);
    }).toList();
    final milSpecs = crate.contains.where((i) =>
      !coverts.contains(i) && !classifieds.contains(i) && !restricteds.contains(i)
    ).toList();

    if (roll < 0.26 && rares.isNotEmpty) {
      return rares[random.nextInt(rares.length)];
    } else if (roll < 0.90 && coverts.isNotEmpty) {
      return coverts[random.nextInt(coverts.length)];
    } else if (roll < 4.10 && classifieds.isNotEmpty) {
      return classifieds[random.nextInt(classifieds.length)];
    } else if (roll < 20.08 && restricteds.isNotEmpty) {
      return restricteds[random.nextInt(restricteds.length)];
    } else if (milSpecs.isNotEmpty) {
      return milSpecs[random.nextInt(milSpecs.length)];
    } else if (crate.contains.isNotEmpty) {
      return crate.contains[random.nextInt(crate.contains.length)];
    } else if (rares.isNotEmpty) {
      return rares[random.nextInt(rares.length)];
    } else {
      return CsgoCrateItem(id: 'unknown', name: 'Bilinmeyen Skin');
    }
  }

  List<CsgoCrateItem> _generateReel(CsgoCrate crate, CsgoCrateItem wonItem, int targetIndex) {
    final random = Random();
    final list = <CsgoCrateItem>[];
    final allItems = <CsgoCrateItem>[...crate.contains];
    if (allItems.isEmpty) {
      allItems.addAll(crate.containsRare);
    }

    for (int i = 0; i < _totalItems; i++) {
      if (i == targetIndex) {
        list.add(wonItem);
      } else if ((i == targetIndex - 1 || i == targetIndex + 1) && crate.containsRare.isNotEmpty && random.nextDouble() < 0.35) {
        // High suspense CS2 near-miss: place knife/glove adjacent to target
        list.add(crate.containsRare[random.nextInt(crate.containsRare.length)]);
      } else {
        if (crate.containsRare.isNotEmpty && random.nextDouble() < 0.08) {
          list.add(crate.containsRare[random.nextInt(crate.containsRare.length)]);
        } else if (allItems.isNotEmpty) {
          list.add(allItems[random.nextInt(allItems.length)]);
        } else {
          list.add(wonItem);
        }
      }
    }
    return list;
  }

  void _skipAnimation() {
    if (_showCelebration) return;
    _revealTimer?.cancel();
    _animController?.stop();
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_targetScrollOffset);
    }
    _audioPlayer.seek(const Duration(milliseconds: 6400)).catchError((_) {});
    HapticFeedback.heavyImpact();
    setState(() {
      _showCelebration = true;
    });
  }

  void _reopenCase() {
    final totalCost = widget.crate.getTotalOpeningCost();
    if (!widget.marketService.payForCrate(totalCost)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Yetersiz Bakiye! Kasa açmak için bakiyeniz yetersiz.'),
          backgroundColor: AppColors.red,
        ),
      );
      return;
    }

    _autoSaveItemIfNeeded();

    setState(() {
      _showCelebration = false;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });

    _initSpin(isReopen: true);
  }

  void _autoSaveItemIfNeeded({bool deferNotify = false}) {
    if (!_itemHandled) {
      _itemHandled = true;
      void save() {
        widget.marketService.addSkinToPortfolioFromCrate(
          skinName: _wonItem.name,
          weaponName: null,
          imageUrl: _wonItem.imageUrl,
          rarityColor: _wonItem.rarityColor,
          estimatedValue: _estimatedValue,
        );
      }

      if (deferNotify) {
        WidgetsBinding.instance.addPostFrameCallback((_) => save());
      } else {
        save();
      }
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _audioPlayer.stop();
    _audioPlayer.dispose();
    _autoSaveItemIfNeeded(deferNotify: true);
    _animController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rarityColor = _wonItem.getRarityColor();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        decoration: BoxDecoration(
          color: const Color(0xFF0F131D),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(220),
              blurRadius: 32,
              spreadRadius: 8,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Header Bar
            _buildTopHeader(),

            // Body: Spinner or Celebration
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.95, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: _showCelebration
                  ? _buildCelebrationView(rarityColor)
                  : _buildSpinnerView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF141926),
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(6),
            ),
            child: widget.crate.imageUrl != null
                ? Image.network(
                    widget.crate.imageUrl!,
                    fit: BoxFit.contain,
                    cacheWidth: 64,
                    errorBuilder: (_, _, _) => const Icon(Icons.inventory_2, color: AppColors.gold, size: 18),
                  )
                : const Icon(Icons.inventory_2, color: AppColors.gold, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.crate.name.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _showCelebration ? 'Kasa Açıldı' : 'Kasa Açılıyor',
                  style: const TextStyle(color: AppColors.gold, fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSpinnerView() {
    return Padding(
      key: const ValueKey('spinner_view'),
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Roulette container
          Container(
            height: 215,
            decoration: BoxDecoration(
              color: const Color(0xFF0A0D14),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(160),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // Reel items list
                ListView.builder(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  itemExtent: _itemExtent,
                  itemCount: _reelItems.length,
                  itemBuilder: (ctx, index) => RepaintBoundary(
                    child: _buildReelCard(_reelItems[index]),
                  ),
                ),

                // Left Dark Fade Overlay
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 48,
                  child: IgnorePointer(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [Color(0xFF0A0D14), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),

                // Right Dark Fade Overlay
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 48,
                  child: IgnorePointer(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [Color(0xFF0A0D14), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),

                // Center Gold Indicator Needle
                Center(
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 24,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Top Downward Needle
                          CustomPaint(
                            size: const Size(20, 14),
                            painter: _NeedleTrianglePainter(isTop: true),
                          ),
                          // Vertical Needle Line (Sade & Düz Altın Çizgi)
                          Expanded(
                            child: Container(
                              width: 2.0,
                              color: const Color(0xFFFFD700),
                            ),
                          ),
                          // Bottom Upward Needle
                          CustomPaint(
                            size: const Size(20, 14),
                            painter: _NeedleTrianglePainter(isTop: false),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Skip Button
          OutlinedButton.icon(
            onPressed: _skipAnimation,
            icon: const Icon(Icons.fast_forward_rounded, size: 16),
            label: const Text('Hemen Gör / Sonucu Aç'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              side: const BorderSide(color: Colors.white24),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReelCard(CsgoCrateItem item) {
    final rarityColor = item.getRarityColor();

    return Container(
      width: _cardWidth,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF131722),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white12,
          width: 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Skin Image
          Expanded(
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.all(8),
              child: item.imageUrl != null
                  ? Image.network(
                      item.imageUrl!,
                      fit: BoxFit.contain,
                      cacheWidth: 150,
                      errorBuilder: (_, _, _) => Icon(Icons.shield, color: rarityColor, size: 36),
                    )
                  : Icon(Icons.shield, color: rarityColor, size: 36),
            ),
          ),

          // Name and Bottom Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            color: const Color(0xFF0C0F17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    color: rarityColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 2),
                Text(
                  item.rarityName ?? (item.isRare ? 'Özel Nadir Eşya' : ''),
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 9,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          // Rarity Colored Line
          Container(
            height: 4,
            color: rarityColor,
          ),
        ],
      ),
    );
  }

  Widget _buildCelebrationView(Color rarityColor) {
    return Padding(
      key: const ValueKey('celebration_view'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Weapon Presentation Showcase
          Container(
            height: 175,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  rarityColor.withAlpha(42),
                  rarityColor.withAlpha(10),
                  Colors.transparent,
                ],
                radius: 0.72,
              ),
            ),
            alignment: Alignment.center,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.8, end: 1.0),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) {
                return Transform.scale(
                  scale: scale,
                  child: child,
                );
              },
              child: _wonItem.imageUrl != null
                  ? Image.network(
                      _wonItem.imageUrl!,
                      height: 155,
                      fit: BoxFit.contain,
                      cacheWidth: 360,
                      errorBuilder: (_, _, _) => Icon(Icons.shield, size: 84, color: rarityColor),
                    )
                  : Icon(Icons.shield, size: 84, color: rarityColor),
            ),
          ),

          const SizedBox(height: 12),

          // Skin Name
          Text(
            _wonItem.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: rarityColor,
            ),
          ),

          const SizedBox(height: 8),

          // Rarity Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: rarityColor.withAlpha(25),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: rarityColor.withAlpha(110)),
            ),
            child: Text(
              _wonItem.rarityName ?? (_wonItem.isRare ? 'Özel Nadir Eşya' : 'Standart Eşya'),
              style: TextStyle(
                color: rarityColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Estimated Market Value
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF00E676).withAlpha(25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF00E676).withAlpha(120)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.attach_money, color: Color(0xFF00E676), size: 18),
                Text(
                  'Piyasa Değeri: ~\$${_estimatedValue.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFF00E676),
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Instant Sell Button (Gold prominent)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                _itemHandled = true;
                widget.marketService.sellCaseSkinDirectly(_estimatedValue);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${_wonItem.name} \$${_estimatedValue.toStringAsFixed(2)} karşılığında anında satıldı.'),
                    backgroundColor: AppColors.gold,
                  ),
                );
              },
              icon: const Icon(Icons.monetization_on, size: 20, color: Colors.black),
              label: Text(
                'Anında Sat (\$${_estimatedValue.toStringAsFixed(2)})',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 14),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Keep in Portfolio & List on Market Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    _itemHandled = true;
                    widget.marketService.addSkinToPortfolioFromCrate(
                      skinName: _wonItem.name,
                      weaponName: null,
                      imageUrl: _wonItem.imageUrl,
                      rarityColor: _wonItem.rarityColor,
                      estimatedValue: _estimatedValue,
                    );
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${_wonItem.name} envantere eklendi.'),
                        backgroundColor: AppColors.green,
                      ),
                    );
                  },
                  icon: const Icon(Icons.account_balance_wallet, size: 16),
                  label: const Text('Envantere Sakla', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.surfaceElevated,
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    _itemHandled = true;
                    Navigator.pop(context);
                    widget.onPromptListCustomPrice?.call(context, _wonItem, _estimatedValue);
                  },
                  icon: const Icon(Icons.sell, size: 16),
                  label: const Text('İlana Koy', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.surfaceElevated,
                    foregroundColor: AppColors.gold,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Bottom Reopen & Close Row
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _reopenCase,
                  icon: const Icon(Icons.refresh, size: 17),
                  label: Text(
                    'Tekrar Aç (\$${widget.crate.getTotalOpeningCost().toStringAsFixed(2)})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B2232),
                    foregroundColor: AppColors.gold,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                      side: BorderSide(color: AppColors.gold.withAlpha(80), width: 1),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                ),
                child: const Text('Kapat', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NeedleTrianglePainter extends CustomPainter {
  final bool isTop;
  _NeedleTrianglePainter({required this.isTop});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.fill;

    final shadowPaint = Paint()
      ..color = Colors.black.withAlpha(200)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final path = Path();
    if (isTop) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width / 2, size.height);
    } else {
      path.moveTo(0, size.height);
      path.lineTo(size.width, size.height);
      path.lineTo(size.width / 2, 0);
    }
    path.close();

    canvas.drawPath(path, paint);
    canvas.drawPath(path, shadowPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
