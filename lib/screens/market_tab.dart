import 'package:flutter/material.dart';
import '../models/skin_market_models.dart';
import '../services/market_service.dart';
import '../theme/app_colors.dart';
import '../widgets/candlestick_chart.dart';

class MarketTab extends StatefulWidget {
  const MarketTab({super.key});

  @override
  State<MarketTab> createState() => _MarketTabState();
}

class _MarketTabState extends State<MarketTab> with SingleTickerProviderStateMixin {
  final MarketService _marketService = MarketService();
  TabController? _tabController;

  TabController get _effectiveTabController {
    return _tabController ??= TabController(length: 3, vsync: this);
  }

  String _searchQuery = '';
  String _selectedCategory = 'Tümü';
  int _loadedCount = 30;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _marketService.healImages();
    _marketService.addListener(_onMarketUpdate);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _marketService.healImages();
      if (_marketService.lastOfflineSummary != null) {
        _showOfflineSummaryDialog(_marketService.lastOfflineSummary!);
      }
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _marketService.removeListener(_onMarketUpdate);
    super.dispose();
  }

  void _onMarketUpdate() {
    if (!mounted) return;

    // Kullanıcının ilanı satıldıysa SnackBar göster
    if (_marketService.recentSoldNotification != null) {
      final msg = _marketService.recentSoldNotification!;
      _marketService.clearSoldNotification();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: const Color(0xFF00E676),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Cüzdana Bak',
            textColor: Colors.black,
            onPressed: () {},
          ),
        ),
      );
    }

    setState(() {});
  }

  void _showOfflineSummaryDialog(OfflineSummary summary) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'OfflineSummary',
      barrierColor: Colors.black.withAlpha(185),
      transitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (ctx, anim1, anim2) {
        return _AppleOfflineSummaryModal(
          summary: summary,
          elapsedText: _formatDuration(summary.elapsed),
          onClose: () {
            _marketService.clearOfflineSummary();
            Navigator.pop(ctx);
          },
        );
      },
      transitionBuilder: (ctx, anim, secAnim, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  String _formatDuration(Duration d) {
    if (d.inDays > 0) return '${d.inDays} gün ${d.inHours % 24} saat';
    if (d.inHours > 0) return '${d.inHours} saat ${d.inMinutes % 60} dakika';
    return '${d.inMinutes} dakika';
  }

  List<MarketSkin> _getFilteredSkins() {
    var list = _marketService.skins;

    if (_selectedCategory == 'Bıçaklar') {
      list = list.where((s) => s.weaponName.toLowerCase().contains('knife') || s.weaponName.toLowerCase().contains('karambit')).toList();
    } else if (_selectedCategory == 'Tüfekler') {
      list = list.where((s) => s.weaponName.contains('AK-47') || s.weaponName.contains('M4') || s.weaponName.contains('AWP')).toList();
    } else if (_selectedCategory == 'Tabancalar') {
      list = list.where((s) => s.weaponName.contains('Glock') || s.weaponName.contains('USP') || s.weaponName.contains('Eagle')).toList();
    } else if (_selectedCategory == 'En Çok Kazandıranlar') {
      final sorted = List<MarketSkin>.from(list);
      sorted.sort((a, b) => b.changePercent24h.compareTo(a.changePercent24h));
      list = sorted;
    }

    if (_searchQuery.isNotEmpty) {
      list = list.where((s) =>
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.weaponName.toLowerCase().contains(_searchQuery.toLowerCase())).toList();
    }

    return list;
  }

  void _openTradeSheet(MarketSkin skin) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16191D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _TradeSheetModal(skin: skin),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _getFilteredSkins();
    final allListings = [..._marketService.userListings, ..._marketService.botListings];

    final topPadding = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'CANLI BORSA',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            letterSpacing: 0.5,
            color: AppColors.textPrimary,
          ),
        ),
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
      body: NestedScrollView(
        headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
          return <Widget>[
            // AppBar kadar üst boşluk (kayınca camın altına girer)
            SliverToBoxAdapter(
              child: SizedBox(height: topPadding),
            ),

            // 3 Sekme (TabBar) - Artık kaydırınca yukarı doğru kayar
            SliverToBoxAdapter(
              child: TabBar(
                controller: _effectiveTabController,
                dividerColor: Colors.transparent,
                dividerHeight: 0,
                indicatorColor: AppColors.gold,
                indicatorWeight: 2.5,
                labelColor: AppColors.gold,
                unselectedLabelColor: AppColors.textSecondary,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                tabs: [
                  const Tab(text: 'Skin Borsası'),
                  const Tab(text: 'Canlı İlanlar'),
                  Tab(text: 'İlanlarım (${_marketService.userListings.length})'),
                ],
              ),
            ),

            // 2. Kaydırılan Kısım: Bakiye ve Portföy Kartı + Canlı İşlem Akışı (Kaydırınca yukarı kayar)
            SliverToBoxAdapter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Bakiye ve Portföy Kartı
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    color: AppColors.cardDark,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('CÜZDAN NAKİT', style: TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              Text(
                                '\$${_marketService.balance.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: AppColors.green,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 30, color: AppColors.surfaceElevated),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('TOPLAM VARLIK', style: TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              Text(
                                '\$${_marketService.totalNetWorth.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: AppColors.gold,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Canlı Oyuncu İşlem Akışı (Live Ticker Feed)
                  if (_marketService.tradeLogs.isNotEmpty)
                    Container(
                      color: AppColors.bgDark,
                      height: 34,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _marketService.tradeLogs.length,
                        itemBuilder: (context, index) {
                          final trade = _marketService.tradeLogs[index];
                          final isBuy = trade.isBuy;
                          return Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.cardDark,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isBuy ? Icons.arrow_upward : Icons.arrow_downward,
                                  size: 11,
                                  color: isBuy ? AppColors.green : AppColors.red,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${trade.buyerName} -> ${trade.skinName} (\$${trade.price.toStringAsFixed(2)})',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ];
        },
        body: TabBarView(
            controller: _effectiveTabController,
            children: [
              // 1. SEKME: SKİN BORSASI
              _buildSkinsMarketView(filtered),

              // 2. SEKME: CANLI İLANLAR (DİĞER BOTLAR VE KULLANICI İLANLARI)
              _buildLiveListingsView(allListings),

              // 3. SEKME: KULLANICININ KENDİ İLANLARI
              _buildMyListingsView(),
            ],
          ),
        ),
    );
  }

  Widget _buildSkinsMarketView(List<MarketSkin> filtered) {
    final totalCount = filtered.length;
    final displayedCount = _loadedCount.clamp(0, totalCount);
    final displayedSkins = filtered.take(displayedCount).toList();
    final hasMore = displayedCount < totalCount;

    return NotificationListener<ScrollNotification>(
      onNotification: (scrollInfo) {
        if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 300) {
          final total = _getFilteredSkins().length;
          if (_loadedCount < total) {
            setState(() {
              _loadedCount = (_loadedCount + 30).clamp(0, total);
            });
          }
        }
        return false;
      },
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: 1 + (filtered.isEmpty ? 1 : displayedSkins.length + (hasMore ? 1 : 0)),
        itemBuilder: (context, index) {
          // 0. Eleman: Arama & Filtreler (Yukarı kaydırınca listeyle birlikte kayarak listeye tam ekran yer açar!)
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_marketService.isFetchingSkins)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.8, color: AppColors.gold),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Tüm CS2 veritabanı indiriliyor... (${_marketService.skins.length} skin)',
                          style: const TextStyle(color: AppColors.goldLight, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: TextField(
                    onChanged: (val) => setState(() {
                      _searchQuery = val;
                      _loadedCount = 30;
                    }),
                    decoration: InputDecoration(
                      hintText: 'Skin veya silah ara (örn: Dragon Lore, Doppler)...',
                      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.search, color: AppColors.gold),
                      filled: true,
                      fillColor: AppColors.cardDark,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Tümü', 'Bıçaklar', 'Tüfekler', 'Tabancalar', 'En Çok Kazandıranlar'].map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6, bottom: 6),
                        child: FilterChip(
                          label: Text(cat),
                          selected: isSelected,
                          onSelected: (_) => setState(() {
                            _selectedCategory = cat;
                            _loadedCount = 30;
                          }),
                          selectedColor: AppColors.gold,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.black : AppColors.textSecondary,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 12,
                          ),
                          backgroundColor: AppColors.cardDark,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          side: BorderSide.none,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            );
          }

          if (filtered.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text('Aradığınız kriterde skin bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
              ),
            );
          }

          final skinIndex = index - 1;
          if (skinIndex >= displayedSkins.length) {
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 18),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Kaydırdıkça yükleniyor... ($displayedCount / $totalCount)',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            );
          }

          final skin = displayedSkins[skinIndex];
          final isPos = skin.isPositive;

                    final rarityColor = skin.getRarityColor();
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 4.5),
                      decoration: BoxDecoration(
                        color: AppColors.cardDark,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _openTradeSheet(skin),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 58,
                                  height: 48,
                                  child: Image.network(
                                    skin.displayImageUrl,
                                    fit: BoxFit.contain,
                                    cacheWidth: 140,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.shield, color: AppColors.gold, size: 22),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        skin.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: Colors.white,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: rarityColor.withAlpha(28),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          skin.rarityName,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: rarityColor,
                                            fontWeight: FontWeight.w800,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '\$${skin.currentPrice.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isPos
                                            ? const Color(0xFF00E676).withAlpha(35)
                                            : const Color(0xFFFF5252).withAlpha(35),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${isPos ? '+' : ''}${skin.changePercent24h.toStringAsFixed(2)}%',
                                        style: TextStyle(
                                          color: isPos ? const Color(0xFF00E676) : const Color(0xFFFF5252),
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
          },
        ),
    );
  }

  // 2. SEKME: CANLI İLAN PAZARI (DİĞER OYUNCULARIN / BOTLARIN KOYDUĞU İLANLAR)
  Widget _buildLiveListingsView(List<MarketListing> listings) {
    if (listings.isEmpty) {
      return const Center(
        child: Text('Piyasada aktif ilan bulunmuyor.', style: TextStyle(color: Colors.white38)),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: listings.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final item = listings[index];
        final marketSkin = _marketService.getSkinById(item.skinId);
        final currentMarketPrice = marketSkin?.currentPrice ?? item.price;
        final diffPercent = ((item.price - currentMarketPrice) / currentMarketPrice) * 100;
        final isCheaper = item.price < currentMarketPrice;

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 4.5),
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                SizedBox(
                  width: 55,
                  height: 45,
                  child: item.displayImageUrl.isNotEmpty
                      ? Image.network(
                          item.displayImageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(Icons.shield, color: Colors.orangeAccent),
                        )
                      : const Icon(Icons.shield, color: Colors.orangeAccent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.skinName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            item.isUser ? Icons.person : Icons.smart_toy_outlined,
                            size: 13,
                            color: item.isUser ? Colors.orangeAccent : Colors.white54,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.sellerName,
                            style: TextStyle(
                              color: item.isUser ? Colors.orangeAccent : Colors.white60,
                              fontSize: 11,
                              fontWeight: item.isUser ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          const Text(' • ', style: TextStyle(color: Colors.white24)),
                          Text(
                            'Piyasa: \$${currentMarketPrice.toStringAsFixed(2)}',
                            style: const TextStyle(color: Colors.white38, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '\$${item.price.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: isCheaper ? AppColors.green : Colors.white,
                      ),
                    ),
                    Text(
                      '${diffPercent >= 0 ? '+' : ''}${diffPercent.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 10,
                        color: isCheaper ? AppColors.green : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (item.isUser)
                      TextButton(
                        onPressed: () => _marketService.cancelUserListing(item.id),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppColors.red,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                        ),
                        child: const Text('İptal Et', style: TextStyle(fontSize: 11)),
                      )
                    else
                      ElevatedButton(
                        onPressed: () {
                          final success = _marketService.buyMarketListing(item);
                          if (success) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${item.skinName} ${item.sellerName} adlı satıcıdan satın alındı.'),
                                backgroundColor: AppColors.green,
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Yetersiz bakiye!'),
                                backgroundColor: AppColors.red,
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.gold,
                          foregroundColor: Colors.black,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        ),
                        child: const Text('Satın Al', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 3. SEKME: KULLANICININ İLANLARI
  Widget _buildMyListingsView() {
    final myListings = _marketService.userListings;

    if (myListings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.storefront, size: 56, color: Colors.white24),
              SizedBox(height: 12),
              Text(
                'Şu an satışta olan bir ilanınız yok.',
                style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 6),
              Text(
                'Portföyünüzdeki veya kasadan çıkardığınız skinleri istediğiniz fiyattan ilana koyabilirsiniz. Yapay botlar uygun fiyattaki ilanları otomatik satın alır!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: myListings.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final item = myListings[index];
        final marketSkin = _marketService.getSkinById(item.skinId);
        final currentMarketPrice = marketSkin?.currentPrice ?? item.price;

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 4.5),
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: item.displayImageUrl.isNotEmpty
                ? Image.network(
                    item.displayImageUrl,
                    width: 50,
                    height: 40,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.shield, color: AppColors.gold),
                  )
                : const Icon(Icons.shield, color: AppColors.gold),
            title: Text(item.skinName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
            subtitle: Text(
              'İlan Fiyatınız: \$${item.price.toStringAsFixed(2)} • (Piyasa: \$${currentMarketPrice.toStringAsFixed(2)})',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
            trailing: ElevatedButton(
              onPressed: () => _marketService.cancelUserListing(item.id),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.red.withAlpha(40),
                foregroundColor: AppColors.red,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('İptal Et'),
            ),
          ),
        );
      },
    );
  }
}

// ==========================================
// AL / SAT MODAL PENCERESİ (TRADE SHEET)
// ==========================================
class _TradeSheetModal extends StatefulWidget {
  final MarketSkin skin;
  const _TradeSheetModal({required this.skin});

  @override
  State<_TradeSheetModal> createState() => _TradeSheetModalState();
}

class _TradeSheetModalState extends State<_TradeSheetModal> {
  final MarketService _marketService = MarketService();
  int _tradeQuantity = 1;

  @override
  void initState() {
    super.initState();
    _marketService.addListener(_onMarketChange);
  }

  @override
  void dispose() {
    _marketService.removeListener(_onMarketChange);
    super.dispose();
  }

  void _onMarketChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    final ownedItem = _marketService.portfolio[skin.id];
    final ownedQty = ownedItem?.quantity ?? 0;
    final totalCost = skin.currentPrice * _tradeQuantity;
    final canBuy = _marketService.balance >= totalCost;
    final skinListings = _marketService.getListingsForSkin(skin);

    return DraggableScrollableSheet(
      initialChildSize: 0.95,
      maxChildSize: 0.98,
      minChildSize: 0.6,
      expand: false,
      builder: (_, scrollController) => ListView(
        controller: scrollController,
        padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.paddingOf(context).bottom + 28),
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
                child: Image.network(
                  skin.displayImageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(Icons.shield, color: Colors.orange),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      skin.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: skin.getRarityColor(),
                      ),
                    ),
                    Text(
                      '${skin.weaponName} • ${skin.rarityName}',
                      style: const TextStyle(fontSize: 12, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '\$${skin.currentPrice.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Text(
                    '${skin.isPositive ? '+' : ''}${skin.changePercent24h.toStringAsFixed(2)}%',
                    style: TextStyle(
                      color: skin.isPositive ? const Color(0xFF00E676) : const Color(0xFFFF5252),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Canlı Mum Grafiği (Kullanıcının paylaştığı fotoğraftaki derin lacivert mum grafiği)
          CandlestickChart(
            candles: skin.candleHistory,
            currentPrice: skin.currentPrice,
            isPositive: skin.isPositive,
            height: 230,
          ),
          const SizedBox(height: 14),

          // Kullanıcının Mevcut Pozisyonu
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF121417),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sahip Olduğunuz:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    Text('$ownedQty Adet', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
                if (ownedQty > 0)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Ortalama Alış Maliyeti:', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                      Text(
                        '\$${ownedItem!.averageCost.toStringAsFixed(2)}',
                        style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ====================================================
          // BU SKİNİ SATANLAR & AKTİF İLANLAR (xantares_peek vb.)
          // ====================================================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.storefront, color: AppColors.gold, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'PİYASADAKİ SATICILAR & İLANLAR',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.bgDark,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${skinListings.length} Satıcı',
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (skinListings.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('Şu an bu skin için açık satıcı ilanı yok.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  )
                else
                  ...skinListings.map((listing) {
                    final isUser = listing.isUser;
                    final canAfford = _marketService.balance >= listing.price;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isUser ? AppColors.gold.withAlpha(20) : AppColors.cardDark,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: isUser ? AppColors.gold : AppColors.surfaceLight,
                            child: Text(
                              listing.sellerName.isNotEmpty ? listing.sellerName[0].toUpperCase() : 'S',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isUser ? Colors.black : Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      listing.sellerName,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isUser ? AppColors.gold : AppColors.textPrimary,
                                      ),
                                    ),
                                    if (isUser) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: AppColors.gold.withAlpha(35),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text('SENİN İLANIN', style: TextStyle(color: AppColors.gold, fontSize: 8, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Fiyat: \$${listing.price.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: AppColors.green,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isUser)
                            OutlinedButton(
                              onPressed: () {
                                _marketService.cancelUserListing(listing.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('İlanınız iptal edildi ve cüzdanınıza iade edildi.')),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                                side: const BorderSide(color: Colors.redAccent),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('İptal Et', style: TextStyle(fontSize: 11)),
                            )
                          else
                            ElevatedButton(
                              onPressed: canAfford
                                  ? () {
                                      final ok = _marketService.buyMarketListing(listing);
                                      if (ok) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('"${listing.sellerName}" satıcısından ${listing.skinName} satın alındı.'),
                                            backgroundColor: const Color(0xFF00E676),
                                          ),
                                        );
                                      }
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00E676),
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Text('Satın Al', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Miktar Seçici (+ / -)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                onPressed: _tradeQuantity > 1 ? () => setState(() => _tradeQuantity--) : null,
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '$_tradeQuantity Adet',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => setState(() => _tradeQuantity++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Center(
            child: Text(
              'Toplam İşlem Tutarı: \$${totalCost.toStringAsFixed(2)}',
              style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 18),

          // Butonlar
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: canBuy
                      ? () {
                          final success = _marketService.buySkin(skin, _tradeQuantity);
                          if (success) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('$_tradeQuantity adet ${skin.name} satın alındı.'),
                                backgroundColor: AppColors.green,
                              ),
                            );
                          }
                        }
                      : null,
                  icon: const Icon(Icons.shopping_cart),
                  label: const Text('SATIN AL', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              if (ownedQty > 0) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _showCustomPriceListingDialog(context, ownedItem!);
                    },
                    icon: const Icon(Icons.sell),
                    label: const Text('İLAN OLUŞTUR', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _showCustomPriceListingDialog(BuildContext context, PortfolioItem item) {
    final skin = widget.skin;
    final rarityColor = skin.getRarityColor();
    final textController = TextEditingController(text: skin.currentPrice.toStringAsFixed(2));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF10141C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentInputPrice = double.tryParse(textController.text.replaceAll(',', '.')) ?? skin.currentPrice;
          final diff = currentInputPrice - item.averageCost;
          final diffPercent = item.averageCost > 0 ? (diff / item.averageCost) * 100 : 0.0;
          final isProfit = diff >= 0;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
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
                            'PAZAR İLANI OLUŞTUR',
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
                          child: skin.displayImageUrl.isNotEmpty
                              ? Image.network(
                                  skin.displayImageUrl,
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
                                skin.name,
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
                                    'Alış: \$${item.averageCost.toStringAsFixed(2)}',
                                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                  ),
                                  const Text('  •  ', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                                  Text(
                                    'Piyasa: \$${skin.currentPrice.toStringAsFixed(2)}',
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

                  // Canlı Mum Grafiği (Diğer modallarla aynı tarzda)
                  CandlestickChart(
                    candles: skin.candleHistory,
                    currentPrice: skin.currentPrice,
                    isPositive: skin.isPositive,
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
                          'SATIŞ FİYATINIZ',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: textController,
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
                              'Tahmini Kâr / Net Durum:',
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
                      _buildPresetChip('-5% (Hızlı)', skin.currentPrice * 0.95, textController, setModalState),
                      _buildPresetChip('Piyasa', skin.currentPrice, textController, setModalState),
                      _buildPresetChip('+5%', skin.currentPrice * 1.05, textController, setModalState),
                      _buildPresetChip('+15%', skin.currentPrice * 1.15, textController, setModalState),
                      _buildPresetChip('+30%', skin.currentPrice * 1.30, textController, setModalState),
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

                  // İlana Koy Butonu
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final price = double.tryParse(textController.text.replaceAll(',', '.'));
                        if (price != null && price > 0) {
                          _marketService.listSkinForSale(item: item, customPrice: price);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${skin.name} \$${price.toStringAsFixed(2)} fiyattan ilana konuldu.'),
                              backgroundColor: AppColors.gold,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: Text(
                        'İLAN OLUŞTUR (\$${currentInputPrice.toStringAsFixed(2)})',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPresetChip(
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

class _AppleOfflineSummaryModal extends StatefulWidget {
  final OfflineSummary summary;
  final String elapsedText;
  final VoidCallback onClose;

  const _AppleOfflineSummaryModal({
    required this.summary,
    required this.elapsedText,
    required this.onClose,
  });

  @override
  State<_AppleOfflineSummaryModal> createState() => _AppleOfflineSummaryModalState();
}

class _AppleOfflineSummaryModalState extends State<_AppleOfflineSummaryModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _stagger(double start, double end, Widget child) {
    final anim = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.10),
          end: Offset.zero,
        ).animate(anim),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diff = widget.summary.valueDiff;
    final isPos = diff >= 0;
    final accentColor = isPos ? const Color(0xFF30D158) : const Color(0xFFFF453A); // Apple iOS Green / Red

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
            decoration: BoxDecoration(
              color: const Color(0xFF161920),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. İkon & Başlık
                _stagger(
                  0.0,
                  0.45,
                  Column(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: accentColor.withAlpha(26),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          isPos ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                          color: accentColor,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Piyasa Sen Yokken de Aktı',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Çevrimdışı Borsa Özeti',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 2. Süre ve İşlem Döngüsü
                _stagger(
                  0.15,
                  0.60,
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E222B),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'Geçen Süre',
                                style: TextStyle(color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.elapsedText,
                                style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E222B),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'İşlem Döngüsü',
                                style: TextStyle(color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${widget.summary.cyclesSimulated} Döngü',
                                style: const TextStyle(color: AppColors.gold, fontSize: 15.5, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Değer Değişimi (Sayma Animasyonlu Hero Kart)
                _stagger(
                  0.30,
                  0.78,
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    decoration: BoxDecoration(
                      color: accentColor.withAlpha(20),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Envanter Değer Değişimi',
                          style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: diff),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (context, val, _) {
                            final sign = val >= 0 ? '+' : '-';
                            return Text(
                              '$sign\$${val.abs().toStringAsFixed(2)}',
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: accentColor.withAlpha(32),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${isPos ? '+' : ''}${widget.summary.percentDiff.toStringAsFixed(2)}%',
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Önceki -> Güncel Değer
                _stagger(
                  0.45,
                  0.88,
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E222B),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Önceki Değer', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                            const SizedBox(height: 2),
                            Text(
                              '\$${widget.summary.initialPortfolioValue.toStringAsFixed(2)}',
                              style: const TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const Icon(Icons.arrow_forward_rounded, color: Colors.white38, size: 20),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Güncel Değer', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                            const SizedBox(height: 2),
                            Text(
                              '\$${widget.summary.finalPortfolioValue.toStringAsFixed(2)}',
                              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // 5. Devam Et / Piyasaya Gir Butonu
                _stagger(
                  0.58,
                  1.0,
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: widget.onClose,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text(
                        'Piyasaya Gir',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: -0.2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
