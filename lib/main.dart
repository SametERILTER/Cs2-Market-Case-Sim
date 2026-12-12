import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_colors.dart';
import 'services/market_service.dart';
import 'screens/market_tab.dart';
import 'screens/portfolio_tab.dart';
import 'widgets/cs2_case_opening_dialog.dart';
import 'widgets/price_chart.dart';
import 'models/skin_market_models.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.cardDark,
      systemNavigationBarDividerColor: AppColors.cardDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await MarketService().init();
  runApp(const CsgoApp());
}

class CsgoApp extends StatelessWidget {
  const CsgoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CS2 Pazar & Kasa Açıcı',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.bgDark,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.gold,
          secondary: AppColors.green,
          surface: AppColors.cardDark,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.bgDark,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        cardTheme: const CardThemeData(
          color: AppColors.cardDark,
          elevation: 0,
          margin: EdgeInsets.zero,
        ),
      ),
      home: const MainNavigationPage(),
    );
  }
}

// ==========================================
// 1. VERİ MODELLERİ (Skin & Kasa Modelleri)
// ==========================================

class CsgoSkin {
  final String id;
  final String name;
  final String description;
  final String? weaponName;
  final String? categoryName;
  final double? minFloat;
  final double? maxFloat;
  final String? rarityName;
  final String? rarityColor;
  final String? imageUrl;

  CsgoSkin({
    required this.id,
    required this.name,
    required this.description,
    this.weaponName,
    this.categoryName,
    this.minFloat,
    this.maxFloat,
    this.rarityName,
    this.rarityColor,
    this.imageUrl,
  });

  factory CsgoSkin.fromJson(Map<String, dynamic> json) {
    return CsgoSkin(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? 'Açıklama bulunmuyor.',
      weaponName: json['weapon'] is Map ? json['weapon']['name'] : null,
      categoryName: json['category'] is Map ? json['category']['name'] : null,
      minFloat: (json['min_float'] as num?)?.toDouble(),
      maxFloat: (json['max_float'] as num?)?.toDouble(),
      rarityName: json['rarity'] is Map ? json['rarity']['name'] : null,
      rarityColor: json['rarity'] is Map ? json['rarity']['color'] : null,
      imageUrl: json['image'],
    );
  }

  Color getRarityColor() {
    if (rarityColor == null || rarityColor!.isEmpty) return Colors.grey;
    try {
      final hex = rarityColor!.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return Colors.amber;
    }
  }
}

class CsgoCrateItem {
  final String id;
  final String name;
  final String? rarityName;
  final String? rarityColor;
  final String? imageUrl;
  final bool isRare;

  CsgoCrateItem({
    required this.id,
    required this.name,
    this.rarityName,
    this.rarityColor,
    this.imageUrl,
    this.isRare = false,
  });

  factory CsgoCrateItem.fromJson(Map<String, dynamic> json, {bool isRare = false}) {
    String? rName;
    String? rColor;

    if (json['rarity'] is Map) {
      rName = json['rarity']['name'];
      rColor = json['rarity']['color'];
    }

    return CsgoCrateItem(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      rarityName: isRare ? '★ Özel Nadir Eşya (Bıçak/Eldiven)' : rName,
      rarityColor: isRare ? '#ffd700' : rColor,
      imageUrl: json['image'],
      isRare: isRare,
    );
  }

  Color getRarityColor() {
    if (isRare) return const Color(0xFFFFD700); // Altın
    if (rarityColor == null || rarityColor!.isEmpty) return Colors.blueGrey;
    try {
      final hex = rarityColor!.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return Colors.amber;
    }
  }
}

class CsgoCrate {
  final String id;
  final String name;
  final String? description;
  final String? type;
  final String? firstSaleDate;
  final String? imageUrl;
  final List<CsgoCrateItem> contains;
  final List<CsgoCrateItem> containsRare;

  CsgoCrate({
    required this.id,
    required this.name,
    this.description,
    this.type,
    this.firstSaleDate,
    this.imageUrl,
    required this.contains,
    required this.containsRare,
  });

  factory CsgoCrate.fromJson(Map<String, dynamic> json) {
    final containsList = <CsgoCrateItem>[];
    if (json['contains'] is List) {
      for (var item in json['contains']) {
        if (item is Map<String, dynamic>) {
          containsList.add(CsgoCrateItem.fromJson(item));
        }
      }
    }

    final rareList = <CsgoCrateItem>[];
    if (json['contains_rare'] is List) {
      for (var item in json['contains_rare']) {
        if (item is Map<String, dynamic>) {
          rareList.add(CsgoCrateItem.fromJson(item, isRare: true));
        }
      }
    }

    return CsgoCrate(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      type: json['type'],
      firstSaleDate: json['first_sale_date'],
      imageUrl: json['image'],
      contains: containsList,
      containsRare: rareList,
    );
  }

  double getCratePrice() {
    final lowerName = name.toLowerCase();
    final lowerType = (type ?? '').toLowerCase();

    if (lowerName.contains('bravo') || lowerName.contains('weapon case #1') || lowerName.contains('cobblestone')) {
      return 68.00;
    }
    if (lowerName.contains('esports') || lowerName.contains('winter offensive') || lowerName.contains('huntsman')) {
      return 18.50;
    }
    if (lowerType.contains('capsule') || lowerName.contains('capsule')) {
      return 1.49;
    }
    if (lowerType.contains('souvenir') || lowerName.contains('souvenir')) {
      return 5.50;
    }
    if (lowerName.contains('kilowatt') || lowerName.contains('revolution') || lowerName.contains('dreams & nightmares')) {
      return 3.20;
    }
    if (lowerName.contains('fracture') || lowerName.contains('recoil') || lowerName.contains('snakebite')) {
      return 1.15;
    }

    final hash = name.codeUnits.fold(0, (a, b) => a + b);
    final val = 0.95 + (hash % 50) * 0.15;
    return double.parse(val.toStringAsFixed(2));
  }

  double getKeyPrice() {
    final lowerType = (type ?? '').toLowerCase();
    if (lowerType.contains('souvenir') || lowerType.contains('capsule') || name.toLowerCase().contains('capsule')) {
      return 0.0; // Kapsül veya souvenir anahtarsız açılır
    }
    return 2.49; // Standart CS2 anahtar bedeli
  }

  double getTotalOpeningCost() {
    return double.parse((getCratePrice() + getKeyPrice()).toStringAsFixed(2));
  }
}

// ==========================================
// 2. ANA SAYFA & TAB GEÇİŞİ
// ==========================================

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int _currentIndex = 0;

  void _onTabSelected(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      CratesTab(onNavigateToMarket: () => _onTabSelected(1)),
      const MarketTab(),
      PortfolioTab(
        onNavigateToMarket: () => _onTabSelected(1),
        onNavigateToCrates: () => _onTabSelected(0),
      ),
      const SkinsTab(),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.cardDark,
        systemNavigationBarDividerColor: AppColors.cardDark,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabSelected,
          type: BottomNavigationBarType.fixed,
          backgroundColor: AppColors.cardDark,
          selectedItemColor: AppColors.gold,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.all_inbox_outlined),
              activeIcon: Icon(Icons.all_inbox),
              label: 'Kasalar',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.trending_up),
              activeIcon: Icon(Icons.trending_up),
              label: 'Borsa',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2),
              label: 'Envanter',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.grid_view),
              activeIcon: Icon(Icons.grid_view_rounded),
              label: 'Katalog',
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 3. KASALAR (CRATES / CASES) SEKMESİ
// ==========================================

class CratesTab extends StatefulWidget {
  final VoidCallback? onNavigateToMarket;
  const CratesTab({super.key, this.onNavigateToMarket});

  @override
  State<CratesTab> createState() => _CratesTabState();
}

class _CratesTabState extends State<CratesTab> {
  final MarketService _marketService = MarketService();
  List<CsgoCrate> _allCrates = [];
  List<CsgoCrate> _filteredCrates = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String _filterType = 'Tümü';
  String _sortBy = 'Varsayılan'; // Varsayılan, FiyatArtan, FiyatAzalan, Isim, TarihYeni

  String _sortLabel() {
    switch (_sortBy) {
      case 'FiyatArtan':
        return 'Fiyat ↑';
      case 'FiyatAzalan':
        return 'Fiyat ↓';
      case 'Isim':
        return 'A → Z';
      case 'TarihYeni':
        return 'En Yeni';
      default:
        return 'Sırala';
    }
  }

  @override
  void initState() {
    super.initState();
    _marketService.addListener(_onMarketUpdate);
    _fetchCrates();
  }

  @override
  void dispose() {
    _marketService.removeListener(_onMarketUpdate);
    super.dispose();
  }

  void _onMarketUpdate() {
    if (mounted) setState(() {});
  }

  double _calculateEstimatedValue(CsgoCrateItem item) {
    final random = Random();
    if (item.isRare) {
      return double.parse((250.0 + random.nextDouble() * 1200.0).toStringAsFixed(2));
    }
    final rName = (item.rarityName ?? '').toLowerCase();
    if (rName.contains('covert') || rName.contains('gizli')) {
      return double.parse((35.0 + random.nextDouble() * 140.0).toStringAsFixed(2));
    } else if (rName.contains('classified') || rName.contains('kırmızı') || rName.contains('pembe')) {
      return double.parse((12.0 + random.nextDouble() * 30.0).toStringAsFixed(2));
    } else if (rName.contains('restricted') || rName.contains('mor')) {
      return double.parse((3.0 + random.nextDouble() * 8.0).toStringAsFixed(2));
    } else {
      return double.parse((0.45 + random.nextDouble() * 2.5).toStringAsFixed(2));
    }
  }

  Future<void> _fetchCrates() async {
    const cacheKey = 'cached_crates_json_v1';
    final prefs = await SharedPreferences.getInstance();
    final cachedRaw = prefs.getString(cacheKey);

    bool hasCache = false;
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final List<dynamic> data = json.decode(cachedRaw);
        final crates = data
            .map((item) => CsgoCrate.fromJson(item))
            .where((c) {
              final t = (c.type ?? '').toLowerCase();
              final n = c.name.toLowerCase();
              return !t.contains('capsule') && !n.contains('capsule');
            })
            .toList();
        if (crates.isNotEmpty && mounted) {
          hasCache = true;
          setState(() {
            _allCrates = crates;
            _applyFilters();
            _isLoading = false;
          });
        }
      } catch (_) {}
    }

    if (!hasCache && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/ByMykel/CSGO-API/main/public/api/en/crates.json',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final rawBody = utf8.decode(response.bodyBytes);
        final List<dynamic> data = json.decode(rawBody);
        // Kapsüller tamamen filtrelenir ve belleğe hiç alınmaz
        final crates = data
            .map((item) => CsgoCrate.fromJson(item))
            .where((c) {
              final t = (c.type ?? '').toLowerCase();
              final n = c.name.toLowerCase();
              return !t.contains('capsule') && !n.contains('capsule');
            })
            .toList();

        await prefs.setString(cacheKey, rawBody);

        if (mounted) {
          setState(() {
            _allCrates = crates;
            _applyFilters();
            _isLoading = false;
          });
        }
      } else if (!hasCache && mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!hasCache && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyFilters() {
    List<CsgoCrate> list = _allCrates;

    if (_filterType == 'Silah Kasaları') {
      list = list.where((c) => (c.type ?? '').toLowerCase() == 'case').toList();
    } else if (_filterType == 'Souvenir') {
      list = list.where((c) {
        final t = (c.type ?? '').toLowerCase();
        final n = c.name.toLowerCase();
        return t.contains('souvenir') || n.contains('souvenir');
      }).toList();
    }

    if (_searchQuery.isNotEmpty) {
      list = list.where((c) => c.name.toLowerCase().contains(_searchQuery.toLowerCase())).toList();
    }

    if (_sortBy != 'Varsayılan') {
      list = List<CsgoCrate>.from(list);
      switch (_sortBy) {
        case 'FiyatArtan':
          list.sort((a, b) => a.getTotalOpeningCost().compareTo(b.getTotalOpeningCost()));
          break;
        case 'FiyatAzalan':
          list.sort((a, b) => b.getTotalOpeningCost().compareTo(a.getTotalOpeningCost()));
          break;
        case 'Isim':
          list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          break;
        case 'TarihYeni':
          list.sort((a, b) => (b.firstSaleDate ?? '').compareTo(a.firstSaleDate ?? ''));
          break;
      }
    }

    setState(() {
      _filteredCrates = list;
    });
  }

  void _openCrateDetails(CsgoCrate crate) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16191D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Color(0xFF1E2328),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Row(
                    children: [
                      if (crate.imageUrl != null)
                        Image.network(
                          crate.imageUrl!,
                          width: 50,
                          height: 50,
                          cacheWidth: 100,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(Icons.inventory_2, color: AppColors.gold),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              crate.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Kasa: \$${crate.getCratePrice().toStringAsFixed(2)}${crate.getKeyPrice() > 0 ? " + Anahtar: \$${crate.getKeyPrice().toStringAsFixed(2)}" : " (Anahtarsız)"}',
                              style: const TextStyle(fontSize: 12, color: AppColors.gold, fontWeight: FontWeight.w600),
                            ),
                            if (crate.firstSaleDate != null)
                              Text(
                                'Çıkış Tarihi: ${crate.firstSaleDate}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: AppColors.textSecondary),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (crate.containsRare.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Icon(Icons.star, color: AppColors.gold, size: 18),
                              SizedBox(width: 6),
                              Text(
                                'ÖZEL NADİR EŞYALAR (BIÇAKLAR / ELDİVENLER)',
                                style: TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...crate.containsRare.map((item) => _buildCrateItemTile(item)),
                        const Divider(color: AppColors.surfaceLight, height: 24),
                      ],
                      if (crate.contains.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'KASA İÇİNDEKİ SKİNLER',
                            style: TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        ...crate.contains.map((item) => _buildCrateItemTile(item)),
                      ] else if (crate.containsRare.isEmpty) ...[
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'Bu kasa için detaylı eşya listesi bulunamadı.',
                              style: TextStyle(color: Colors.white38),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (crate.contains.isNotEmpty || crate.containsRare.isNotEmpty)
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      10,
                      16,
                      MediaQuery.paddingOf(ctx).bottom + 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E2328),
                      border: Border(top: BorderSide(color: Colors.white10, width: 1.0)),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _simulateOpenCase(crate);
                          });
                        },
                        icon: const Icon(Icons.lock_open_rounded, size: 20),
                        label: Text(
                          'KASAYI AÇ (\$${crate.getTotalOpeningCost().toStringAsFixed(2)})',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            letterSpacing: 0.8,
                          ),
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
            );
          },
        );
      },
    );
  }

  Widget _buildCrateItemTile(CsgoCrateItem item) {
    final rarityColor = item.getRarityColor();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 3.5,
              color: rarityColor,
            ),
            Expanded(
              child: ListTile(
                leading: item.imageUrl != null
                    ? Image.network(
                        item.imageUrl!,
                        width: 50,
                        height: 40,
                        fit: BoxFit.contain,
                        cacheWidth: 100,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.broken_image, color: Colors.white24),
                      )
                    : const Icon(Icons.inventory, color: Colors.white24),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                ),
                subtitle: item.rarityName != null
                    ? Text(
                        item.rarityName!,
                        style: TextStyle(color: rarityColor, fontSize: 11, fontWeight: FontWeight.w600),
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _simulateOpenCase(CsgoCrate crate) {
    final crateCost = crate.getCratePrice();
    final keyCost = crate.getKeyPrice();
    final totalCost = crate.getTotalOpeningCost();

    if (!_marketService.payForCrate(totalCost)) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.red),
              SizedBox(width: 8),
              Text('Yetersiz Bakiye!', style: TextStyle(color: AppColors.textPrimary, fontSize: 16)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${crate.name} açılış maliyeti:', style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              Text('• Kasa Bedeli: \$${crateCost.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              Text('• Anahtar Bedeli: \$${keyCost.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              Text('• Toplam Tutar: \$${totalCost.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 10),
              Text('Mevcut bakiyeniz: \$${_marketService.balance.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 10),
              const Text('💡 Borsada al-sat yaparak kâr edebilir veya ücretsiz yardım bonusunu alabilirsiniz!', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat', style: TextStyle(color: AppColors.textSecondary)),
            ),
            if (widget.onNavigateToMarket != null)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  widget.onNavigateToMarket?.call();
                },
                icon: const Icon(Icons.show_chart, size: 16),
                label: const Text('Borsaya Git'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: Colors.black,
                ),
              ),
            ElevatedButton(
              onPressed: () {
                _marketService.claimDailyBonus();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('\$250 Acil Yardım Bakiyesi Eklendi.'),
                    backgroundColor: AppColors.green,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.black,
              ),
              child: const Text('Bonus Al (\$250)'),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Cs2CaseOpeningDialog(
        crate: crate,
        marketService: _marketService,
        calculateEstimatedValue: _calculateEstimatedValue,
        onPromptListCustomPrice: (modalCtx, wonItem, estimatedValue) {
          _promptListCustomPrice(context, wonItem, estimatedValue);
        },
      ),
    );
  }

  void _promptListCustomPrice(BuildContext context, CsgoCrateItem wonItem, double estimatedValue) {
    final priceController = TextEditingController(text: estimatedValue.toStringAsFixed(2));
    final rarityColor = wonItem.getRarityColor();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF10141C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentInputPrice = double.tryParse(priceController.text.replaceAll(',', '.')) ?? estimatedValue;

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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.storefront, color: AppColors.gold, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'KASADAN ÇIKAN SKİNİ İLANA KOY',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14,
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
                          child: wonItem.imageUrl != null
                              ? Image.network(
                                  wonItem.imageUrl!,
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
                                wonItem.name,
                                style: TextStyle(
                                  color: rarityColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Tahmini Piyasa Değeri: \$${estimatedValue.toStringAsFixed(2)}',
                                style: const TextStyle(color: AppColors.gold, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildPresetChipSimple('-5% (Hızlı)', estimatedValue * 0.95, priceController, setModalState),
                      _buildPresetChipSimple('Piyasa', estimatedValue, priceController, setModalState),
                      _buildPresetChipSimple('+5%', estimatedValue * 1.05, priceController, setModalState),
                      _buildPresetChipSimple('+15%', estimatedValue * 1.15, priceController, setModalState),
                      _buildPresetChipSimple('+30%', estimatedValue * 1.30, priceController, setModalState),
                    ],
                  ),
                  const SizedBox(height: 14),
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
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final price = double.tryParse(priceController.text.replaceAll(',', '.'));
                        if (price != null && price > 0) {
                          _marketService.addSkinToPortfolioFromCrate(
                            skinName: wonItem.name,
                            weaponName: null,
                            imageUrl: wonItem.imageUrl,
                            rarityColor: wonItem.rarityColor,
                            estimatedValue: estimatedValue,
                          );
                          final item = _marketService.portfolio.values.firstWhere((p) => p.skinName == wonItem.name);
                          _marketService.listSkinForSale(item: item, customPrice: price);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${wonItem.name} \$${price.toStringAsFixed(2)} fiyattan pazara konuldu. Alıcı bekleniyor.'),
                              backgroundColor: AppColors.gold,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: Text(
                        'PAZARA KOY (\$${currentInputPrice.toStringAsFixed(2)})',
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

  Widget _buildPresetChipSimple(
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

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'CS2 KASALARI',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            letterSpacing: 0.5,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated.withAlpha(220),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_balance_wallet, color: AppColors.green, size: 14),
                const SizedBox(width: 5),
                Text(
                  '\$${_marketService.balance.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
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
          // AppBar + Status Bar kadar üst boşluk (kayınca camın altına girer)
          SliverToBoxAdapter(
            child: SizedBox(height: topPadding),
          ),

          // Arama & Kategori Filtreleri (Yukarı kayar)
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  TextField(
                    onChanged: (val) {
                      _searchQuery = val;
                      _applyFilters();
                    },
                    decoration: InputDecoration(
                      hintText: 'Kasa ara (örn: Revolution, Kilowatt, Fracture)...',
                      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.search, color: AppColors.gold, size: 20),
                      filled: true,
                      fillColor: AppColors.cardDark,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: ['Tümü', 'Silah Kasaları', 'Souvenir'].map((filter) {
                              final isSelected = _filterType == filter;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: Text(filter),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    setState(() {
                                      _filterType = filter;
                                      _applyFilters();
                                    });
                                  },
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
                      ),
                      const SizedBox(width: 6),
                      PopupMenuButton<String>(
                        color: const Color(0xFF181D27),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        onSelected: (val) {
                          _sortBy = val;
                          _applyFilters();
                        },
                        itemBuilder: (ctx) => const [
                          PopupMenuItem(value: 'Varsayılan', child: Text('Varsayılan Sıra', style: TextStyle(fontSize: 13))),
                          PopupMenuItem(value: 'FiyatArtan', child: Text('Fiyat: Düşükten Yükseğe', style: TextStyle(fontSize: 13))),
                          PopupMenuItem(value: 'FiyatAzalan', child: Text('Fiyat: Yüksekten Düşüğe', style: TextStyle(fontSize: 13))),
                          PopupMenuItem(value: 'TarihYeni', child: Text('En Yeni Kasalar', style: TextStyle(fontSize: 13))),
                          PopupMenuItem(value: 'Isim', child: Text('İsim: A → Z', style: TextStyle(fontSize: 13))),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: AppColors.cardDark,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.sort, size: 14, color: AppColors.gold),
                              const SizedBox(width: 4),
                              Text(
                                _sortLabel(),
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.arrow_drop_down, size: 16, color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Durum / Yükleme Çubuğu
          if (_isLoading)
            const SliverToBoxAdapter(
              child: LinearProgressIndicator(
                color: AppColors.gold,
                backgroundColor: Colors.transparent,
                minHeight: 2.5,
              ),
            ),

          // Kasa Izgarası (2 Sütunlu Finansal Grid)
          if (_filteredCrates.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _allCrates.isEmpty ? Icons.inventory_2_outlined : Icons.search_off,
                      size: 54,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _allCrates.isEmpty ? 'Kasalar yükleniyor...' : 'Aramaya uygun kasa bulunamadı.',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(10),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.74,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                      final crate = _filteredCrates[index];
                      final totalItems = crate.contains.length + crate.containsRare.length;
                      final totalCost = crate.getTotalOpeningCost();

                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openCrateDetails(crate),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Rozetler: Tip ve Eşya Sayısı
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceElevated,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        crate.type?.toUpperCase() ?? 'KASA',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$totalItems Eşya',
                                      style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                // Kasa Görseli
                                Center(
                                  child: Container(
                                    width: 85,
                                    height: 80,
                                    alignment: Alignment.center,
                                    child: crate.imageUrl != null
                                        ? Image.network(
                                            crate.imageUrl!,
                                            fit: BoxFit.contain,
                                            cacheWidth: 170,
                                            errorBuilder: (context, error, stackTrace) =>
                                                const Icon(Icons.inventory_2, color: AppColors.gold, size: 40),
                                          )
                                        : const Icon(Icons.inventory_2, color: AppColors.gold, size: 40),
                                  ),
                                ),
                                const Spacer(),
                                // Kasa İsmi
                                Text(
                                  crate.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                // Fiyat & Aç Butonu
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '\$${totalCost.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            color: AppColors.gold,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const Text(
                                          'Toplam Bedel',
                                          style: TextStyle(color: AppColors.textMuted, fontSize: 9),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceElevated,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.lock_open, size: 11, color: AppColors.gold),
                                          SizedBox(width: 3),
                                          Text(
                                            'AÇ',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.gold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: _filteredCrates.length,
                  ),
                ),
              ),
          ],
        ),
    );
  }
}

// ==========================================
// 4. SKİNLER (SKINS) SEKMESİ
// ==========================================

class SkinsTab extends StatefulWidget {
  const SkinsTab({super.key});

  @override
  State<SkinsTab> createState() => _SkinsTabState();
}

class _SkinsTabState extends State<SkinsTab> {
  List<CsgoSkin> _allSkins = [];
  List<CsgoSkin> _filteredSkins = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String _selectedFilter = 'Tümü';

  @override
  void initState() {
    super.initState();
    _fetchSkins();
  }

  Future<void> _fetchSkins() async {
    const cacheKey = 'cached_skins_json_v1';
    final prefs = await SharedPreferences.getInstance();
    final cachedRaw = prefs.getString(cacheKey);

    bool hasCache = false;
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final List<dynamic> data = json.decode(cachedRaw);
        final skins = data.map((item) => CsgoSkin.fromJson(item)).toList();
        if (skins.isNotEmpty && mounted) {
          hasCache = true;
          setState(() {
            _allSkins = skins;
            _applyFilters();
            _isLoading = false;
          });
        }
      } catch (_) {}
    }

    if (!hasCache && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/ByMykel/CSGO-API/main/public/api/en/skins.json',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final rawBody = utf8.decode(response.bodyBytes);
        final List<dynamic> data = json.decode(rawBody);
        final skins = data.map((item) => CsgoSkin.fromJson(item)).toList();

        await prefs.setString(cacheKey, rawBody);

        if (mounted) {
          setState(() {
            _allSkins = skins;
            _applyFilters();
            _isLoading = false;
          });
        }
      } else if (!hasCache && mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!hasCache && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyFilters() {
    List<CsgoSkin> list = _allSkins;

    if (_selectedFilter == 'Bıçak/Eldiven') {
      list = list.where((s) {
        final cat = (s.categoryName ?? '').toLowerCase();
        return cat.contains('knife') || cat.contains('glove');
      }).toList();
    } else if (_selectedFilter == 'Tüfekler') {
      list = list.where((s) {
        final cat = (s.categoryName ?? '').toLowerCase();
        return cat.contains('rifle') || cat.contains('sniper');
      }).toList();
    } else if (_selectedFilter == 'Tabancalar') {
      list = list.where((s) {
        final cat = (s.categoryName ?? '').toLowerCase();
        return cat.contains('pistol');
      }).toList();
    }

    if (_searchQuery.isNotEmpty) {
      list = list.where((s) {
        final name = s.name.toLowerCase();
        final weapon = (s.weaponName ?? '').toLowerCase();
        return name.contains(_searchQuery.toLowerCase()) ||
            weapon.contains(_searchQuery.toLowerCase());
      }).toList();
    }

    setState(() {
      _filteredSkins = list;
    });
  }

  void _showSkinDetail(CsgoSkin skin) {
    final rarityColor = skin.getRarityColor();

    String weaponPart = skin.weaponName ?? '';
    String skinPart = skin.name;
    if (skin.name.contains('|')) {
      final parts = skin.name.split('|');
      weaponPart = parts[0].trim();
      skinPart = parts.sublist(1).join('|').trim();
    }

    final cleanDesc = skin.description.replaceAll(RegExp(r'<[^>]*>'), '').trim();

    // Borsa verisi varsa canlı fiyat geçmişini kullan, yoksa nadirliğe göre deterministik grafik üret
    final marketService = MarketService();
    MarketSkin? matchedMarketSkin;
    for (final ms in marketService.skins) {
      if (ms.name.toLowerCase() == skin.name.toLowerCase() || ms.id == skin.id) {
        matchedMarketSkin = ms;
        break;
      }
    }

    double basePrice;
    if (matchedMarketSkin != null) {
      basePrice = matchedMarketSkin.currentPrice;
    } else {
      final rLower = (skin.rarityName ?? '').toLowerCase();
      final seedRnd = Random(skin.name.hashCode);
      if (rLower.contains('contraband') || rLower.contains('extraordinary') || rLower.contains('kaçak')) {
        basePrice = 320.0 + seedRnd.nextDouble() * 900.0;
      } else if (rLower.contains('covert') || rLower.contains('gizli')) {
        basePrice = 45.0 + seedRnd.nextDouble() * 140.0;
      } else if (rLower.contains('classified') || rLower.contains('pembe')) {
        basePrice = 12.0 + seedRnd.nextDouble() * 35.0;
      } else if (rLower.contains('restricted') || rLower.contains('mor')) {
        basePrice = 3.0 + seedRnd.nextDouble() * 10.0;
      } else {
        basePrice = 0.40 + seedRnd.nextDouble() * 2.6;
      }
    }

    final List<double> detailChartData = (matchedMarketSkin != null && matchedMarketSkin.priceHistory.length >= 2)
        ? matchedMarketSkin.priceHistory
        : List.generate(20, (i) {
            final r = Random(skin.name.hashCode + i * 17);
            final wave = sin(i * 0.45) * 0.05 + (r.nextDouble() - 0.5) * 0.08;
            return i == 19
                ? double.parse(basePrice.toStringAsFixed(2))
                : double.parse((basePrice * (1.0 + wave)).toStringAsFixed(2));
          });
    final bool isDetailUp = detailChartData.last >= detailChartData.first;
    final double detailChangePct = detailChartData.first > 0
        ? ((detailChartData.last - detailChartData.first) / detailChartData.first) * 100
        : 0.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F1218),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.88,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.paddingOf(ctx).bottom + 24),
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

            // CS2 Üst Başlık & Kategori
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (weaponPart.isNotEmpty)
                        Text(
                          weaponPart.toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        skinPart,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: rarityColor,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (skin.rarityName != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: rarityColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: rarityColor.withAlpha(80), width: 1.2),
                    ),
                    child: Text(
                      skin.rarityName!,
                      style: TextStyle(
                        color: rarityColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // CS2 Silah Vitrini (Showcase Kutusu - Gölgesiz & Sade)
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: const Color(0xFF090B0F),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: rarityColor.withAlpha(50), width: 1.2),
              ),
              child: Stack(
                children: [
                  // Silah Görseli
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: skin.imageUrl != null
                          ? Image.network(
                              skin.imageUrl!,
                              fit: BoxFit.contain,
                              cacheWidth: 400,
                              errorBuilder: (_, _, _) => Icon(Icons.shield, color: rarityColor, size: 64),
                            )
                          : Icon(Icons.shield, color: rarityColor, size: 64),
                    ),
                  ),
                  // CS2 Taban Çizgisi (Sade / Gölgesiz)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: rarityColor,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Katalog Fiyat Grafiği Kartı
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'PİYASA FİYAT GRAFİĞİ',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '\$${detailChartData.last.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isDetailUp ? AppColors.green : AppColors.red).withAlpha(22),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '${detailChangePct >= 0 ? '+' : ''}${detailChangePct.toStringAsFixed(2)}%',
                              style: TextStyle(
                                color: isDetailUp ? AppColors.green : AppColors.red,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  PriceSparklineChart(
                    data: detailChartData,
                    isPositive: isDetailUp,
                    height: 105,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // CS2 Özellikler Kartı (Float Range & Kategori)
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
                    'ÖĞE ÖZELLİKLERİ',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSpecItem(
                          icon: Icons.category_outlined,
                          title: 'Kategori',
                          value: skin.categoryName ?? 'Silah Skini',
                        ),
                      ),
                      Container(width: 1, height: 32, color: AppColors.surfaceElevated),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSpecItem(
                          icon: Icons.military_tech_outlined,
                          title: 'Nadirlik',
                          value: skin.rarityName ?? 'Standart',
                          valueColor: rarityColor,
                        ),
                      ),
                    ],
                  ),
                  if (skin.minFloat != null && skin.maxFloat != null) ...[
                    const SizedBox(height: 12),
                    const Divider(color: AppColors.surfaceElevated, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Aşınma (Float) Aralığı:',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                        Text(
                          '${skin.minFloat!.toStringAsFixed(2)} - ${skin.maxFloat!.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // CS2 Float Gösterge Çubuğu (FN, MW, FT, WW, BS)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 6,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF00E676), // FN (Yeşil)
                              Color(0xFF81C784), // MW
                              Color(0xFFFFD54F), // FT (Sarı)
                              Color(0xFFFF8A65), // WW (Turuncu)
                              Color(0xFFE53935), // BS (Kırmızı)
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('0.0 (Yeni)', style: TextStyle(color: AppColors.textMuted, fontSize: 9)),
                        Text('1.0 (Aşınmış)', style: TextStyle(color: AppColors.textMuted, fontSize: 9)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // CS2 Açıklama / Lore
            if (cleanDesc.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.surfaceElevated),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.format_quote_rounded, color: AppColors.gold, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cleanDesc,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.45,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),

            // Kapat Butonu
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: Colors.black,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Kapat',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecItem({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textSecondary, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
              Text(
                value,
                style: TextStyle(
                  color: valueColor ?? AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'CS2 KATALOG',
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

          // Arama & Kategori Filtreleri (Yukarı kayar)
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  TextField(
                    onChanged: (val) {
                      _searchQuery = val;
                      _applyFilters();
                    },
                    decoration: InputDecoration(
                      hintText: 'Skin ara (örn: AK-47, Printstream, Asiimov)...',
                      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.search, color: AppColors.gold, size: 20),
                      filled: true,
                      fillColor: AppColors.cardDark,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['Tümü', 'Tüfekler', 'Tabancalar', 'Bıçak/Eldiven'].map((filter) {
                        final isSelected = _selectedFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(filter),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                _selectedFilter = filter;
                                _applyFilters();
                              });
                            },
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
                ],
              ),
            ),
          ),

          // Yükleme Göstergesi
          if (_isLoading)
            const SliverToBoxAdapter(
              child: LinearProgressIndicator(
                color: AppColors.gold,
                backgroundColor: Colors.transparent,
                minHeight: 2.5,
              ),
            ),

          // Skin Listesi
          if (_filteredSkins.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _allSkins.isEmpty ? Icons.cloud_download_outlined : Icons.search_off,
                      size: 54,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _allSkins.isEmpty ? 'Skinler yükleniyor...' : 'Aramaya uygun skin bulunamadı.',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.82,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                      final skin = _filteredSkins[index];
                      final rarityColor = skin.getRarityColor();

                      // Silah ve skin ismi ayrıştırma
                      String weaponPart = skin.weaponName ?? '';
                      String skinPart = skin.name;
                      if (skin.name.contains('|')) {
                        final parts = skin.name.split('|');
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
                            onTap: () => _showSkinDetail(skin),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Üst Bölüm: Silah Başlığı
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                                  child: Text(
                                    weaponPart.isNotEmpty ? weaponPart : (skin.weaponName ?? ''),
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),

                                // Orta Bölüm: Skin Görseli
                                Expanded(
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      child: skin.imageUrl != null
                                          ? Image.network(
                                              skin.imageUrl!,
                                              fit: BoxFit.contain,
                                              cacheWidth: 180,
                                              errorBuilder: (context, error, stackTrace) =>
                                                  const Icon(Icons.broken_image, color: AppColors.textMuted, size: 28),
                                            )
                                          : const Icon(Icons.image_not_supported, color: AppColors.textMuted, size: 28),
                                    ),
                                  ),
                                ),

                                // Alt Bilgi Bölümü: Skin İsmi ve Nadirlik
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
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
                                      const SizedBox(height: 2),
                                      if (skin.rarityName != null)
                                        Text(
                                          skin.rarityName!,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: rarityColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 8),

                                // CS2 Nadirlik Çizgisi (Gölgesiz / Hızlı Render)
                                Container(
                                  height: 3.5,
                                  color: rarityColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: _filteredSkins.length,
                  ),
                ),
              ),
          ],
        ),
    );
  }
}
