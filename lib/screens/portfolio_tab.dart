import 'package:flutter/material.dart';
import '../models/skin_market_models.dart';
import '../services/market_service.dart';
import '../theme/app_colors.dart';
import '../widgets/candlestick_chart.dart';

class PortfolioTab extends StatefulWidget {
  final VoidCallback? onNavigateToMarket;
  final VoidCallback? onNavigateToCrates;

  const PortfolioTab({
    super.key,
    this.onNavigateToMarket,
    this.onNavigateToCrates,
  });

  @override
  State<PortfolioTab> createState() => _PortfolioTabState();
}

class _PortfolioTabState extends State<PortfolioTab> {
  final MarketService _marketService = MarketService();
  String _searchQuery = '';
  String _selectedRarity = 'Tümü';
  String _sortBy = 'Varsayılan'; // Varsayılan, FiyatAzalan, FiyatArtan, Enderlik, Isim

  @override
  void initState() {
    super.initState();
    _marketService.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _marketService.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  int _rarityRank(PortfolioItem item, MarketSkin? marketSkin) {
    final hex = (marketSkin?.rarityColor ?? item.rarityColor ?? '').toLowerCase();
    final rName = (marketSkin?.rarityName ?? '').toLowerCase();
    if (hex.contains('ffd700') || hex.contains('e4ae39') || rName.contains('contraband') || rName.contains('nadir') || rName.contains('özel')) {
      return 6; // Altın / Özel Nadir / Kaçak
    }
    if (hex.contains('eb4b4b') || rName.contains('covert') || rName.contains('gizli')) {
      return 5; // Kırmızı (Gizli)
    }
    if (hex.contains('d32ce6') || rName.contains('classified') || rName.contains('pembe')) {
      return 4; // Pembe
    }
    if (hex.contains('8847ff') || rName.contains('restricted') || rName.contains('mor')) {
      return 3; // Mor
    }
    if (hex.contains('4b69ff') || rName.contains('mil-spec') || rName.contains('mavi')) {
      return 2; // Mavi
    }
    return 1; // Diğer / Standart
  }

  bool _matchesRarityFilter(PortfolioItem item, MarketSkin? marketSkin) {
    if (_selectedRarity == 'Tümü') return true;
    final rank = _rarityRank(item, marketSkin);
    switch (_selectedRarity) {
      case 'Özel / Altın':
        return rank == 6;
      case 'Gizli (Kırmızı)':
        return rank == 5;
      case 'Pembe':
        return rank == 4;
      case 'Mor':
        return rank == 3;
      case 'Mavi':
        return rank <= 2;
      default:
        return true;
    }
  }

  String _sortLabel() {
    switch (_sortBy) {
      case 'FiyatAzalan':
        return 'Fiyat: Yüksek → Düşük';
      case 'FiyatArtan':
        return 'Fiyat: Düşük → Yüksek';
      case 'Enderlik':
        return 'Enderlik: En Nadir';
      case 'Isim':
        return 'İsim: A → Z';
      default:
        return 'Sırala';
    }
  }

  @override
  Widget build(BuildContext context) {
    final portfolioItems = _marketService.portfolio.values.toList();
    final balance = _marketService.balance;
    final portfolioValue = _marketService.totalPortfolioValue;

    double totalCostBasis = 0.0;
    for (final item in portfolioItems) {
      totalCostBasis += item.totalCost;
    }
    final totalProfit = portfolioValue - totalCostBasis;
    final totalWealth = balance + portfolioValue;
    final isProfitable = totalProfit >= 0;

    // Filtreleme ve Sıralama
    final filteredItems = portfolioItems.where((item) {
      final marketSkin = _marketService.getSkinById(item.skinId);
      if (_searchQuery.isNotEmpty &&
          !item.skinName.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      return _matchesRarityFilter(item, marketSkin);
    }).toList();

    if (_sortBy != 'Varsayılan') {
      filteredItems.sort((a, b) {
        final skinA = _marketService.getSkinById(a.skinId);
        final skinB = _marketService.getSkinById(b.skinId);
        final priceA = skinA?.currentPrice ?? a.averageCost;
        final priceB = skinB?.currentPrice ?? b.averageCost;

        switch (_sortBy) {
          case 'FiyatAzalan':
            return priceB.compareTo(priceA);
          case 'FiyatArtan':
            return priceA.compareTo(priceB);
          case 'Enderlik':
            final rankDiff = _rarityRank(b, skinB).compareTo(_rarityRank(a, skinA));
            return rankDiff != 0 ? rankDiff : priceB.compareTo(priceA);
          case 'Isim':
            return a.skinName.toLowerCase().compareTo(b.skinName.toLowerCase());
          default:
            return 0;
        }
      });
    }

    final topPadding = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'ENVANTER & CÜZDAN',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            letterSpacing: 0.5,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: IgnorePointer(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.bgDark,
                  AppColors.bgDark.withAlpha(240),
                  AppColors.bgDark.withAlpha(160),
                  AppColors.bgDark.withAlpha(0),
                ],
                stops: const [0.0, 0.45, 0.78, 1.0],
              ),
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(height: topPadding),
          ),
          // Finansal Özet Kartı (Sade & Gerçekçi Renk Geçişli)
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF1E2738),
                    Color(0xFF141B29),
                    Color(0xFF0E131E),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(110),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Üst satır: TOPLAM SERVET + Kâr/Zarar etiketi
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOPLAM SERVET',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (isProfitable ? AppColors.green : AppColors.red).withAlpha(22),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: (isProfitable ? AppColors.green : AppColors.red).withAlpha(70),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '${isProfitable ? '+' : ''}\$${totalProfit.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: isProfitable ? AppColors.green : AppColors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Ana bakiye
                  Text(
                    '\$${totalWealth.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 1,
                    color: Colors.white.withAlpha(16),
                  ),
                  const SizedBox(height: 12),
                  // Alt bilgi satırı (arka plan rengi olmadan sade)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Cüzdan Nakit', style: TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                          const SizedBox(height: 2),
                          Text('\$${balance.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.bold, fontSize: 13.5)),
                        ],
                      ),
                      Container(width: 1, height: 24, color: Colors.white12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Skin Değeri', style: TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                          const SizedBox(height: 2),
                          Text('\$${portfolioValue.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 13.5)),
                        ],
                      ),
                      Container(width: 1, height: 24, color: Colors.white12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Envanter', style: TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                          const SizedBox(height: 2),
                          Text('${portfolioItems.length} Eşya', style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13.5)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Envanter Başlığı ve Sıralama (Yukarı kayar)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ENVANTERDEKİ SKİNLER (${filteredItems.length})',
                    style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  if (portfolioItems.isNotEmpty)
                    PopupMenuButton<String>(
                      color: const Color(0xFF181D27),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onSelected: (val) => setState(() => _sortBy = val),
                      itemBuilder: (ctx) => const [
                        PopupMenuItem(value: 'Varsayılan', child: Text('Varsayılan Sıra', style: TextStyle(fontSize: 13))),
                        PopupMenuItem(value: 'FiyatAzalan', child: Text('Fiyat: Yüksekten Düşüğe', style: TextStyle(fontSize: 13))),
                        PopupMenuItem(value: 'FiyatArtan', child: Text('Fiyat: Düşükten Yükseğe', style: TextStyle(fontSize: 13))),
                        PopupMenuItem(value: 'Enderlik', child: Text('Enderlik: En Nadir Önce', style: TextStyle(fontSize: 13))),
                        PopupMenuItem(value: 'Isim', child: Text('İsim: A → Z', style: TextStyle(fontSize: 13))),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sort, size: 14, color: AppColors.gold),
                            const SizedBox(width: 5),
                            Text(
                              _sortLabel(),
                              style: const TextStyle(color: AppColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.arrow_drop_down, size: 16, color: AppColors.textSecondary),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Envanter Arama & Enderlik Filtreleri
          if (portfolioItems.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Column(
                  children: [
                    TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Envanterde skin ara...',
                        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                        prefixIcon: const Icon(Icons.search, color: AppColors.textMuted, size: 18),
                        isDense: true,
                        filled: true,
                        fillColor: AppColors.cardDark,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          'Tümü',
                          'Özel / Altın',
                          'Gizli (Kırmızı)',
                          'Pembe',
                          'Mor',
                          'Mavi',
                        ].map((rarity) {
                          final isSelected = _selectedRarity == rarity;
                          Color chipColor = AppColors.gold;
                          if (rarity == 'Gizli (Kırmızı)') chipColor = const Color(0xFFEB4B4B);
                          if (rarity == 'Pembe') chipColor = const Color(0xFFD32CE6);
                          if (rarity == 'Mor') chipColor = const Color(0xFF8847FF);
                          if (rarity == 'Mavi') chipColor = const Color(0xFF4B69FF);

                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                rarity,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected ? Colors.black : AppColors.textSecondary,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: chipColor,
                              backgroundColor: AppColors.cardDark,
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(() => _selectedRarity = rarity),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Envanter Listesi (Boş Durum, Filtre Boş Durumu veya 2'li Izgara)
          if (portfolioItems.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 64, color: AppColors.textMuted),
                      const SizedBox(height: 12),
                      const Text(
                        'Henüz hiç skininiz yok!',
                        style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Borsadan değerleneceğini düşündüğünüz skinleri satın alabilir veya kasa açarak şansınızı deneyebilirsiniz.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.onNavigateToMarket != null)
                            ElevatedButton.icon(
                              onPressed: widget.onNavigateToMarket,
                              icon: const Icon(Icons.show_chart),
                              label: const Text('Borsaya Git'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: Colors.black,
                              ),
                            ),
                          const SizedBox(width: 10),
                          if (widget.onNavigateToCrates != null)
                            ElevatedButton.icon(
                              onPressed: widget.onNavigateToCrates,
                              icon: const Icon(Icons.lock_open),
                              label: const Text('Kasa Aç'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: Colors.black,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (filteredItems.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.filter_list_off, size: 48, color: AppColors.textMuted),
                      const SizedBox(height: 10),
                      const Text(
                        'Bu filtreye uygun skin bulunamadı.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _searchQuery = '';
                            _selectedRarity = 'Tümü';
                            _sortBy = 'Varsayılan';
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.gold,
                          side: const BorderSide(color: AppColors.gold),
                        ),
                        child: const Text('Filtreyi Temizle'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.76,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                      final item = filteredItems[index];
                      final marketSkin = _marketService.getSkinById(item.skinId);
                      final currentPrice = marketSkin?.currentPrice ?? item.averageCost;
                      final rarityColor = marketSkin?.getRarityColor() ?? AppColors.gold;

                      // CS2 İsim Ayrıştırma (Örn: "AK-47 | Redline" -> Silah: "AK-47", Skin: "Redline")
                      String weaponPart = '';
                      String skinPart = item.skinName;
                      if (item.skinName.contains('|')) {
                        final parts = item.skinName.split('|');
                        weaponPart = parts[0].trim();
                        skinPart = parts.sublist(1).join('|').trim();
                      }

                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: rarityColor.withAlpha(75),
                            width: 1.8,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              _showSkinChartBottomSheet(context, item, marketSkin, currentPrice);
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Üst Bölüm: Adet Rozeti (Sol üstteki nokta kaldırıldı)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                                  child: Align(
                                    alignment: Alignment.topRight,
                                    child: item.quantity > 1
                                        ? Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.bgDark,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: AppColors.gold.withAlpha(80), width: 0.8),
                                            ),
                                            child: Text(
                                              'x${item.quantity}',
                                              style: const TextStyle(
                                                color: AppColors.gold,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                              ),
                                            ),
                                          )
                                        : const SizedBox(height: 14),
                                  ),
                                ),

                                // Orta Bölüm: Skin Görseli (Etraftaki yuvarlak/radial halka kaldırıldı, tertemiz)
                                Expanded(
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      child: item.displayImageUrl.isNotEmpty
                                          ? Image.network(
                                              item.displayImageUrl,
                                              fit: BoxFit.contain,
                                              cacheWidth: 180,
                                              errorBuilder: (_, _, _) => Icon(Icons.shield, color: rarityColor, size: 36),
                                            )
                                          : Icon(Icons.shield, color: rarityColor, size: 36),
                                    ),
                                  ),
                                ),

                                // Alt Bilgi Bölümü: Silah İsmi, Skin İsmi ve Alış Fiyatı
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (weaponPart.isNotEmpty)
                                        Text(
                                          weaponPart,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      Text(
                                        skinPart,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: AppColors.textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          const Text(
                                            'Alış: ',
                                            style: TextStyle(color: AppColors.textSecondary, fontSize: 10),
                                          ),
                                          Text(
                                            '\$${item.averageCost.toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              color: AppColors.green,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 6),

                                // Sat Butonu
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: SizedBox(
                                    height: 26,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        _showQuickSellDialog(context, item, marketSkin, currentPrice);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.gold,
                                        foregroundColor: Colors.black,
                                        elevation: 0,
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                      child: const Text(
                                        'Sat',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 6),

                                // CS2 Nadirlik Çizgisi (Taban Çizgisi)
                                Container(
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: rarityColor,
                                    boxShadow: [
                                      BoxShadow(
                                        color: rarityColor.withAlpha(120),
                                        blurRadius: 4,
                                        spreadRadius: 0.5,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: filteredItems.length,
                  ),
                ),
              ),
          ],
        ),
    );
  }

  void _showSkinChartBottomSheet(
    BuildContext context,
    PortfolioItem item,
    MarketSkin? marketSkin,
    double currentPrice,
  ) {
    final isPos = marketSkin?.isPositive ?? true;
    final totalValue = currentPrice * item.quantity;
    final totalProfit = totalValue - item.totalCost;
    final isProfit = totalProfit >= 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16191D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.94,
        maxChildSize: 0.98,
        minChildSize: 0.6,
        expand: false,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.paddingOf(ctx).bottom + 28),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 60,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: item.displayImageUrl.isNotEmpty
                      ? Image.network(
                          item.displayImageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(Icons.shield, color: Colors.orange),
                        )
                      : const Icon(Icons.shield, color: Colors.orange),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.skinName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: marketSkin?.getRarityColor() ?? const Color(0xFFFF9800),
                        ),
                      ),
                      Text(
                        '${marketSkin?.weaponName ?? item.weaponName ?? 'Silah'} • ${marketSkin?.rarityName ?? 'Özel Skin'}',
                        style: const TextStyle(fontSize: 12, color: Colors.white54),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '\$${currentPrice.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    if (marketSkin != null)
                      Text(
                        '${marketSkin.isPositive ? '+' : ''}${marketSkin.changePercent24h.toStringAsFixed(2)}%',
                        style: TextStyle(
                          color: marketSkin.isPositive ? const Color(0xFF00E676) : const Color(0xFFFF5252),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Canlı Borsa Mum Grafiği (Kullanıcının fotoğrafındaki profesyonel grafik)
            CandlestickChart(
              candles: marketSkin?.candleHistory ?? MarketSkin.generateInitialCandles(currentPrice, 0.025),
              currentPrice: currentPrice,
              isPositive: isPos,
              height: 230,
            ),
            const SizedBox(height: 16),

            // Portföy Pozisyon Detayları
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF121417),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Sahip Olduğunuz Adet:', style: TextStyle(color: Colors.white60, fontSize: 13)),
                      Text('${item.quantity} Adet', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Ortalama Alış Maliyeti:', style: TextStyle(color: Colors.white60, fontSize: 13)),
                      Text('\$${item.averageCost.toStringAsFixed(2)}', style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Toplam Güncel Değer:', style: TextStyle(color: Colors.white60, fontSize: 13)),
                      Text('\$${totalValue.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Net Kâr / Zarar:', style: TextStyle(color: Colors.white60, fontSize: 13)),
                      Text(
                        '${isProfit ? '+' : ''}\$${totalProfit.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: isProfit ? const Color(0xFF00E676) : const Color(0xFFFF5252),
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Aksiyon Butonları
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showQuickSellDialog(context, item, marketSkin, currentPrice);
                    },
                    icon: const Icon(Icons.sell),
                    label: const Text('Fiyat Belirle / Sat', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showQuickSellDialog(
    BuildContext context,
    PortfolioItem item,
    MarketSkin? marketSkin,
    double unitPrice,
  ) {
    final priceController = TextEditingController(text: unitPrice.toStringAsFixed(2));
    final rarityColor = marketSkin?.getRarityColor() ?? AppColors.gold;
    final candles = (marketSkin != null && marketSkin.candleHistory.isNotEmpty)
        ? marketSkin.candleHistory
        : MarketSkin.generateInitialCandles(unitPrice > 0 ? unitPrice : 5.0, 0.025);
    final isChartPositive = marketSkin?.isPositive ?? (candles.isNotEmpty ? candles.last.close >= candles.first.open : true);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF10141C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.90,
        maxChildSize: 0.96,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollController) => StatefulBuilder(
          builder: (context, setModalState) {
            final currentInputPrice = double.tryParse(priceController.text.replaceAll(',', '.')) ?? unitPrice;
            final diff = currentInputPrice - item.averageCost;
            final diffPercent = item.averageCost > 0 ? (diff / item.averageCost) * 100 : 0.0;
            final isProfit = diff >= 0;

            return ListView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.paddingOf(ctx).bottom + 28,
              ),
              children: [
                // Sürükleme Tutamacı
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Başlık & Kapat İkonu
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.storefront, color: AppColors.gold, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'PAZAR İLANI OLUŞTUR & SAT',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Skin Önizleme Kartı
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cardDark,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: rarityColor.withAlpha(70), width: 1.2),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 58,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A0D14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: item.displayImageUrl.isNotEmpty
                            ? Image.network(
                                item.displayImageUrl,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Icon(Icons.shield, color: rarityColor, size: 24),
                              )
                            : Icon(Icons.shield, color: rarityColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.skinName,
                              style: TextStyle(
                                color: rarityColor,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  'Alış Maliyeti: \$${item.averageCost.toStringAsFixed(2)}',
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                ),
                                const Text('  •  ', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                                Text(
                                  'Piyasa: \$${unitPrice.toStringAsFixed(2)}',
                                  style: const TextStyle(color: AppColors.gold, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Canlı Borsa Mum Grafiği (Diğer modallarla aynı tarzda)
                CandlestickChart(
                  candles: candles,
                  currentPrice: unitPrice,
                  isPositive: isChartPositive,
                  height: 210,
                ),
                const SizedBox(height: 14),

                // Fiyat Giriş Alanı
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardDark,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.surfaceElevated),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'İSTEDİĞİNİZ SATIŞ FİYATI',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                        decoration: InputDecoration(
                          prefixText: '\$ ',
                          prefixStyle: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                          filled: true,
                          fillColor: const Color(0xFF0A0D14),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      const SizedBox(height: 10),
                      // Canlı Kâr / Zarar Hesaplama
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Tahmini Net Kazanç / Kâr:',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                          ),
                          Text(
                            '${isProfit ? '+' : ''}\$${diff.toStringAsFixed(2)} (${diffPercent >= 0 ? '+' : ''}${diffPercent.toStringAsFixed(1)}%)',
                            style: TextStyle(
                              color: isProfit ? AppColors.green : AppColors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Hızlı Yüzde Butonları
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildQuickPresetChip('-5% (Hızlı)', unitPrice * 0.95, priceController, setModalState),
                    _buildQuickPresetChip('Piyasa', unitPrice, priceController, setModalState),
                    _buildQuickPresetChip('+5%', unitPrice * 1.05, priceController, setModalState),
                    _buildQuickPresetChip('+15%', unitPrice * 1.15, priceController, setModalState),
                    _buildQuickPresetChip('+30%', unitPrice * 1.30, priceController, setModalState),
                  ],
                ),
                const SizedBox(height: 14),

                // Bot Bilgi Notu
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withAlpha(15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.gold.withAlpha(40)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.bolt, color: AppColors.gold, size: 16),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Piyasa fiyatına yakın ilanlar yapay bot oyuncular tarafından saniyeler içinde otomatik satın alınır.',
                          style: TextStyle(color: AppColors.goldLight, fontSize: 11, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Butonlar: Anında Sat & İlana Koy
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () {
                            if (marketSkin != null) {
                              _marketService.sellSkin(marketSkin, 1);
                            } else {
                              _marketService.sellCaseSkinDirectly(unitPrice);
                              item.quantity -= 1;
                              if (item.quantity <= 0) {
                                _marketService.portfolio.remove(item.skinId);
                              }
                            }
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('\$${unitPrice.toStringAsFixed(2)} karşılığında hemen satıldı.'),
                                backgroundColor: AppColors.gold,
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            side: const BorderSide(color: AppColors.surfaceLight),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Anında Sat', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final customP = double.tryParse(priceController.text.replaceAll(',', '.'));
                            if (customP != null && customP > 0) {
                              _marketService.listSkinForSale(item: item, customPrice: customP);
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('İlan açıldı: \$${customP.toStringAsFixed(2)}. Alıcı bekleniyor.'),
                                  backgroundColor: AppColors.gold,
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.add_shopping_cart, size: 18),
                          label: Text(
                            'İLAN AÇ (\$${currentInputPrice.toStringAsFixed(2)})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.gold,
                            foregroundColor: Colors.black,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildQuickPresetChip(
    String label,
    double targetPrice,
    TextEditingController controller,
    StateSetter setModalState,
  ) {
    return InkWell(
      onTap: () {
        setModalState(() {
          controller.text = targetPrice.toStringAsFixed(2);
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.surfaceLight.withAlpha(50)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
