import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/skin_market_models.dart';

class MarketService extends ChangeNotifier {
  static final MarketService _instance = MarketService._internal();
  factory MarketService() => _instance;
  MarketService._internal();

  static const String _keyBalance = 'market_wallet_balance';
  static const String _keyPortfolio = 'market_user_portfolio';
  static const String _keySkins = 'market_skins_data';
  static const String _keyUserListings = 'market_user_listings_data';
  static const String _keyLastActive = 'market_last_active_ts';
  static const String _keyLastBonus = 'market_last_daily_bonus_ts';

  double _balance = 1000.0;
  final Map<String, PortfolioItem> _portfolio = {};
  List<MarketSkin> _skins = [];
  final List<MarketNews> _newsList = [];
  final List<MarketListing> _userListings = [];
  final List<MarketListing> _botListings = [];
  final List<TradeLog> _tradeLogs = [];

  Timer? _liveTickerTimer;
  OfflineSummary? _lastOfflineSummary;
  DateTime? _lastDailyBonusClaimed;
  String? _recentSoldNotification;
  bool _isFetchingSkins = false;
  int _simulationTickCount = 0;

  double get balance => _balance;
  Map<String, PortfolioItem> get portfolio => _portfolio;
  List<MarketSkin> get skins => _skins;
  List<MarketNews> get newsList => _newsList;
  List<MarketListing> get userListings => _userListings;
  List<MarketListing> get botListings => _botListings;
  List<TradeLog> get tradeLogs => _tradeLogs;
  OfflineSummary? get lastOfflineSummary => _lastOfflineSummary;
  String? get recentSoldNotification => _recentSoldNotification;
  bool get isFetchingSkins => _isFetchingSkins;

  void clearOfflineSummary() {
    _lastOfflineSummary = null;
    notifyListeners();
  }

  void clearSoldNotification() {
    _recentSoldNotification = null;
    notifyListeners();
  }

  double get totalPortfolioValue {
    double total = 0.0;
    for (final item in _portfolio.values) {
      final skin = getSkinById(item.skinId);
      final currentPrice = skin?.currentPrice ?? item.averageCost;
      total += currentPrice * item.quantity;
    }
    for (final listing in _userListings) {
      total += listing.price;
    }
    return total;
  }

  double get totalNetWorth => _balance + totalPortfolioValue;

  MarketSkin? getSkinById(String id) {
    try {
      return _skins.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  void healImages() {
    for (final skin in _skins) {
      final valid = SkinImageHelper.getValidImageUrl(
        id: skin.id,
        name: skin.name,
        currentUrl: skin.imageUrl,
      );
      if (valid.isNotEmpty) {
        skin.imageUrl = valid;
      }
    }
    for (final listing in _botListings) {
      final valid = SkinImageHelper.getValidImageUrl(
        id: listing.skinId,
        name: listing.skinName,
        currentUrl: listing.imageUrl,
      );
      if (valid.isNotEmpty) {
        listing.imageUrl = valid;
      }
    }
    for (final listing in _userListings) {
      final valid = SkinImageHelper.getValidImageUrl(
        id: listing.skinId,
        name: listing.skinName,
        currentUrl: listing.imageUrl,
      );
      if (valid.isNotEmpty) {
        listing.imageUrl = valid;
      }
    }
    for (final item in _portfolio.values) {
      final valid = SkinImageHelper.getValidImageUrl(
        id: item.skinId,
        name: item.skinName,
        currentUrl: item.imageUrl,
      );
      if (valid.isNotEmpty) {
        item.imageUrl = valid;
      }
    }
  }

  // ==========================================
  // BAŞLATMA & VERİLERİ YÜKLEME
  // ==========================================
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    _balance = prefs.getDouble(_keyBalance) ?? 1000.0;

    final lastBonusMs = prefs.getInt(_keyLastBonus);
    if (lastBonusMs != null) {
      _lastDailyBonusClaimed = DateTime.fromMillisecondsSinceEpoch(lastBonusMs);
    }

    // Portföyü yükle
    final portfolioJson = prefs.getString(_keyPortfolio);
    if (portfolioJson != null) {
      try {
        final decoded = json.decode(portfolioJson) as Map<String, dynamic>;
        _portfolio.clear();
        decoded.forEach((key, val) {
          _portfolio[key] = PortfolioItem.fromJson(val);
        });
      } catch (e) {
        debugPrint('Portfolio parse error: $e');
      }
    }

    // Kullanıcı ilanlarını yükle
    final userListingsJson = prefs.getString(_keyUserListings);
    if (userListingsJson != null) {
      try {
        final decoded = json.decode(userListingsJson) as List<dynamic>;
        _userListings.clear();
        for (final item in decoded) {
          _userListings.add(MarketListing.fromJson(item));
        }
      } catch (e) {
        debugPrint('User listings parse error: $e');
      }
    }

    // Skinleri yükle veya ilk defa oluştur
    final skinsJson = prefs.getString(_keySkins);
    if (skinsJson != null) {
      try {
        final decoded = json.decode(skinsJson) as List<dynamic>;
        _skins = decoded.map((e) => MarketSkin.fromJson(e)).toList();
      } catch (e) {
        _skins = _generateDefaultSkins();
      }
    } else {
      _skins = _generateDefaultSkins();
    }

    healImages();

    // Başlangıç bot ilanları ve işlem kayıtları
    _generateInitialBotListings();
    _generateInitialTradeLogs();

    // ----------------------------------------------------
    // UYGULAMA KAPALIYKEN ÇALIŞAN (OFFLINE CATCH-UP) SİSTEM
    // ----------------------------------------------------
    final lastActiveTs = prefs.getInt(_keyLastActive);
    final now = DateTime.now();

    if (lastActiveTs != null) {
      final lastActiveDate = DateTime.fromMillisecondsSinceEpoch(lastActiveTs);
      final elapsed = now.difference(lastActiveDate);

      if (elapsed.inMinutes >= 2) {
        int cycles = (elapsed.inMinutes / 4).floor();
        if (cycles > 150) cycles = 150;
        if (cycles < 1) cycles = 1;

        final initialValue = totalPortfolioValue;

        for (int i = 0; i < cycles; i++) {
          _runSingleSimulationStep(isOffline: true);
        }

        final finalValue = totalPortfolioValue;

        _lastOfflineSummary = OfflineSummary(
          elapsed: elapsed,
          cyclesSimulated: cycles,
          initialPortfolioValue: initialValue,
          finalPortfolioValue: finalValue,
        );
      }
    }

    _generateInitialNews();
    _startLiveSimulation();
    await _saveState();
    notifyListeners();

    // Sadece önbellekte henüz tam katalog yoksa (ilk kurulumsa) API'den çek
    if (_skins.length < 50) {
      fetchAllSkinsFromApi();
    } else if (_botListings.length < 80) {
      _populateApiBotListings();
    }
  }

  // ==========================================
  // CANLI PİYASA SİMÜLASYONU
  // ==========================================
  void _startLiveSimulation() {
    _liveTickerTimer?.cancel();
    _liveTickerTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      _runSingleSimulationStep(isOffline: false);
      notifyListeners();
      if (timer.tick % 5 == 0) {
        _saveState();
      }
    });
  }

  void _runSingleSimulationStep({required bool isOffline}) {
    final random = Random();
    _simulationTickCount++;

    final prioritySkinIds = <String>{
      ..._portfolio.keys,
      ..._userListings.map((l) => l.skinId),
    };

    for (int i = 0; i < _skins.length; i++) {
      final skin = _skins[i];
      final isPriority = prioritySkinIds.contains(skin.id);

      // Performans optimizasyonu: binlerce skin varken portföydekiler her adımda, diğerleri %65 ihtimalle hareket eder
      if (!isOffline && !isPriority && random.nextDouble() > 0.65) {
        continue;
      }

      skin.previousPrice = skin.currentPrice;

      final noise = (random.nextDouble() * 2 - 1) * skin.volatility;
      final drift = skin.momentum;

      double newPrice = skin.currentPrice * (1 + noise + drift);
      skin.momentum *= 0.88;

      if (newPrice < 0.10) newPrice = 0.10;
      skin.currentPrice = double.parse(newPrice.toStringAsFixed(2));

      skin.priceHistory.add(skin.currentPrice);
      if (skin.priceHistory.length > 30) {
        skin.priceHistory.removeAt(0);
      }

      // Mum grafiği güncellemesi (her 4 periyotta yeni mum, aralarda mevcut mumu güncelle)
      if (_simulationTickCount % 4 == 0) {
        skin.pushNewCandle(skin.currentPrice);
      } else {
        skin.addOrUpdateCandle(skin.currentPrice);
      }
    }

    // 1. Canlı Bot İşlemleri Üret (Başkaları da alıp satıyor)
    if (!isOffline) {
      _simulateOtherTradersActivity();
    }

    // 2. Kullanıcının İlanlarını Kontrol Et (Botlar satın alacak mı?)
    _checkUserListingsForBuyers();

    // 3. Rastgele Piyasa Haberleri
    if (!isOffline && random.nextDouble() < 0.08) {
      _triggerRandomMarketEvent();
    }
  }

  // ==========================================
  // YAPAY BOT TİCARETİ VE İLAN PAZARI
  // ==========================================
  static const List<String> _botNames = [
    'xantares_peek',
    's1mple_CS',
    'ZywOo_Trader',
    'woxic',
    'DragonLover',
    'Gaben_Fan',
    'xX_Sniper_Xx',
    'CS_Market_Bot',
    'NiKo_Deagle',
    'Calyx',
    'Krakow_Whale',
    'MAJ3R',
    'Neo_Trader',
    'Ropz_99',
    'B1t_Headshot',
    'FalleN_SA',
    'KennyS_Flick',
    'm0NESY_Fast',
    'Apex_Captain',
    'Donk_Aggro',
    'Twistzz_Aim',
  ];

  void _simulateOtherTradersActivity() {
    final random = Random();
    if (_skins.isEmpty) return;

    // Her adımda 1-2 canlı alım-satım işlemi üret
    final tradeCount = random.nextInt(2) + 1;
    for (int t = 0; t < tradeCount; t++) {
      final targetSkin = _skins[random.nextInt(_skins.length)];
      final buyer = _botNames[random.nextInt(_botNames.length)];
      String seller = _botNames[random.nextInt(_botNames.length)];
      while (seller == buyer) {
        seller = _botNames[random.nextInt(_botNames.length)];
      }

      final isBuy = random.nextBool();
      final variation = (random.nextDouble() * 0.08 - 0.04);
      final tradePrice = double.parse((targetSkin.currentPrice * (1 + variation)).toStringAsFixed(2));

      _tradeLogs.insert(
        0,
        TradeLog(
          id: '${DateTime.now().millisecondsSinceEpoch}_$t',
          buyerName: buyer,
          sellerName: seller,
          skinName: targetSkin.name,
          price: tradePrice,
          isBuy: isBuy,
          timestamp: DateTime.now(),
        ),
      );
    }

    while (_tradeLogs.length > 50) {
      _tradeLogs.removeLast();
    }

    // Canlı ilan akışı: %85 ihtimalle 1-2 yeni bot ilanı ekle/güncelle
    if (random.nextDouble() < 0.85) {
      final addCount = random.nextInt(2) + 1;
      for (int i = 0; i < addCount; i++) {
        _refreshOneBotListing();
      }
    }
  }

  void _generateInitialBotListings() {
    _botListings.clear();
    final random = Random();
    for (final skin in _skins) {
      final count = random.nextInt(3) + 4; // Her skin için 4-6 başlangıç ilanı
      for (int i = 0; i < count; i++) {
        final seller = _botNames[random.nextInt(_botNames.length)];
        final diff = (random.nextDouble() * 0.16 - 0.07); // -7% ile +9% arası
        final price = double.parse((skin.currentPrice * (1 + diff)).toStringAsFixed(2));

        _botListings.add(
          MarketListing(
            id: 'bot_list_${skin.id}_$i',
            skinId: skin.id,
            skinName: skin.name,
            weaponName: skin.weaponName,
            imageUrl: skin.imageUrl,
            rarityColor: skin.rarityColor,
            sellerName: seller,
            isUser: false,
            price: price > 0.10 ? price : 0.10,
            createdAt: DateTime.now().subtract(Duration(minutes: random.nextInt(45))),
          ),
        );
      }
    }
  }

  void _populateApiBotListings() {
    if (_skins.isEmpty) return;
    final random = Random();
    // API'den gelen tüm skinlerden rastgele 120 tanesi için yeni aktif ilanlar ekle
    final sample = List<MarketSkin>.from(_skins)..shuffle(random);
    final selected = sample.take(120);
    int idx = 0;
    for (final skin in selected) {
      final count = random.nextInt(2) + 1; // 1-2 ilan
      for (int i = 0; i < count; i++) {
        final seller = _botNames[random.nextInt(_botNames.length)];
        final diff = (random.nextDouble() * 0.18 - 0.09); // -9% fırsatlar dahil
        final price = double.parse((skin.currentPrice * (1 + diff)).toStringAsFixed(2));
        _botListings.insert(
          0,
          MarketListing(
            id: 'api_bot_${skin.id}_${idx}_$i',
            skinId: skin.id,
            skinName: skin.name,
            weaponName: skin.weaponName,
            imageUrl: skin.imageUrl,
            rarityColor: skin.rarityColor,
            sellerName: seller,
            isUser: false,
            price: price > 0.10 ? price : 0.10,
            createdAt: DateTime.now().subtract(Duration(seconds: random.nextInt(900))),
          ),
        );
        idx++;
      }
    }
    if (_botListings.length > 220) {
      _botListings.removeRange(220, _botListings.length);
    }
  }

  void _refreshOneBotListing() {
    if (_skins.isEmpty) return;
    final random = Random();
    final skin = _skins[random.nextInt(_skins.length)];
    final seller = _botNames[random.nextInt(_botNames.length)];
    final diff = (random.nextDouble() * 0.16 - 0.08);
    final price = double.parse((skin.currentPrice * (1 + diff)).toStringAsFixed(2));

    final existingIndex = _botListings.indexWhere((l) => !l.isUser && l.skinId == skin.id);
    final newListing = MarketListing(
      id: 'bot_list_${DateTime.now().microsecondsSinceEpoch}',
      skinId: skin.id,
      skinName: skin.name,
      weaponName: skin.weaponName,
      imageUrl: skin.imageUrl,
      rarityColor: skin.rarityColor,
      sellerName: seller,
      isUser: false,
      price: price > 0.10 ? price : 0.10,
      createdAt: DateTime.now(),
    );

    if (existingIndex >= 0 && _botListings.length > 180) {
      _botListings[existingIndex] = newListing;
    } else {
      _botListings.insert(0, newListing);
      if (_botListings.length > 220) {
        _botListings.removeLast();
      }
    }
  }

  void _generateInitialTradeLogs() {
    final random = Random();
    final now = DateTime.now();
    for (int i = 0; i < 6; i++) {
      if (_skins.isEmpty) break;
      final skin = _skins[random.nextInt(_skins.length)];
      final buyer = _botNames[random.nextInt(_botNames.length)];
      final seller = _botNames[(random.nextInt(_botNames.length) + 1) % _botNames.length];
      _tradeLogs.add(
        TradeLog(
          id: 'init_trade_$i',
          buyerName: buyer,
          sellerName: seller,
          skinName: skin.name,
          price: skin.currentPrice,
          isBuy: random.nextBool(),
          timestamp: now.subtract(Duration(minutes: (i + 1) * 3)),
        ),
      );
    }
  }

  // ==========================================
  // SKİNE ÖZEL SATICI & İLAN LİSTESİ
  // ==========================================
  List<MarketListing> getListingsForSkin(MarketSkin skin) {
    final userSkinListings = _userListings.where((l) => l.skinId == skin.id).toList();
    final botSkinListings = _botListings.where((l) => l.skinId == skin.id).toList();

    // Bu skin için aktif satıcı listesi boşsa hemen gerçekçi 3-5 satıcı oluştur
    if (botSkinListings.isEmpty) {
      final random = Random();
      final count = random.nextInt(3) + 3; // 3 ila 5 satıcı
      final shuffledBots = List<String>.from(_botNames)..shuffle();

      // En az birinde xantares_peek olmasını sağla
      if (!shuffledBots.take(count).contains('xantares_peek')) {
        shuffledBots[0] = 'xantares_peek';
      }

      for (int i = 0; i < count; i++) {
        final seller = shuffledBots[i % shuffledBots.length];
        final diff = (random.nextDouble() * 0.12 - 0.05); // -5% ila +7%
        final price = double.parse((skin.currentPrice * (1 + diff)).toStringAsFixed(2));

        final listing = MarketListing(
          id: 'bot_list_${skin.id}_${DateTime.now().millisecondsSinceEpoch}_$i',
          skinId: skin.id,
          skinName: skin.name,
          weaponName: skin.weaponName,
          imageUrl: skin.imageUrl,
          rarityColor: skin.rarityColor,
          sellerName: seller,
          isUser: false,
          price: price > 0.10 ? price : 0.10,
          createdAt: DateTime.now().subtract(Duration(minutes: (i + 1) * 6)),
        );
        _botListings.insert(0, listing);
        botSkinListings.add(listing);
      }
    }

    return [...userSkinListings, ...botSkinListings];
  }

  // ==========================================
  // TÜM SKİNLERİ API'DEN İNDİRME (1800+ SKİN)
  // ==========================================
  Future<void> fetchAllSkinsFromApi() async {
    if (_isFetchingSkins) return;
    _isFetchingSkins = true;

    try {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/ByMykel/CSGO-API/main/public/api/en/skins.json',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final List<dynamic> jsonList = json.decode(utf8.decode(response.bodyBytes));
        final Map<String, MarketSkin> existingMap = {for (final s in _skins) s.id: s};
        final List<MarketSkin> fullList = [];

        for (final item in jsonList) {
          final id = item['id']?.toString() ?? '';
          final name = item['name']?.toString() ?? '';
          if (id.isEmpty || name.isEmpty) continue;

          if (existingMap.containsKey(id)) {
            fullList.add(existingMap[id]!);
            continue;
          }

          final weapon = item['weapon']?['name']?.toString() ??
              item['weaponName']?.toString() ??
              (name.contains('|') ? name.split('|')[0].trim() : 'Silah');
          final rarity = item['rarity']?['name']?.toString() ?? 'Standart';
          final rarityColor = item['rarity']?['color']?.toString() ?? '#eb4b4b';
          final image = item['image']?.toString() ?? '';

          final basePrice = _calculateRealisticBasePrice(rarity, weapon, name);
          final vol = _calculateVolatility(rarity);

          final newSkin = MarketSkin(
            id: id,
            name: name,
            weaponName: weapon,
            rarityName: rarity,
            rarityColor: rarityColor,
            imageUrl: image,
            currentPrice: basePrice,
            volatility: vol,
          );
          fullList.add(newSkin);
        }

        if (fullList.isNotEmpty) {
          _skins = fullList;
          healImages();
          _populateApiBotListings();
          debugPrint('Borsa: Toplam ${_skins.length} adet skin API\'den yüklendi!');
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Skins API indirme hatası (varsayılan liste kullanılıyor): $e');
    } finally {
      _isFetchingSkins = false;
      notifyListeners();
    }
  }

  double _calculateRealisticBasePrice(String rarity, String weapon, String name) {
    final r = rarity.toLowerCase();
    final w = weapon.toLowerCase();
    final s = name.toLowerCase();
    final hash = (name.hashCode.abs() % 100) / 100.0;

    // Özel efsanevi skinler
    if (s.contains('dragon lore')) return 4850.0 + hash * 500;
    if (s.contains('howl')) return 3450.0 + hash * 400;
    if (s.contains('fire serpent')) return 890.0 + hash * 150;
    if (s.contains('printstream')) return 160.0 + hash * 80;
    if (s.contains('asiimov')) return 95.0 + hash * 45;
    if (s.contains('redline')) return 22.0 + hash * 12;

    if (r.contains('knife') || r.contains('glove') || w.contains('knife') || w.contains('karambit') || w.contains('butterfly')) {
      return double.parse((380.0 + hash * 1400.0).toStringAsFixed(2));
    } else if (r.contains('covert') || r.contains('extraordinary')) {
      return double.parse((85.0 + hash * 350.0).toStringAsFixed(2));
    } else if (r.contains('classified')) {
      return double.parse((22.0 + hash * 70.0).toStringAsFixed(2));
    } else if (r.contains('restricted')) {
      return double.parse((5.0 + hash * 20.0).toStringAsFixed(2));
    } else if (r.contains('mil-spec')) {
      return double.parse((0.90 + hash * 4.50).toStringAsFixed(2));
    } else if (r.contains('industrial')) {
      return double.parse((0.35 + hash * 1.50).toStringAsFixed(2));
    } else {
      return double.parse((0.10 + hash * 0.70).toStringAsFixed(2));
    }
  }

  double _calculateVolatility(String rarity) {
    final r = rarity.toLowerCase();
    if (r.contains('knife') || r.contains('covert')) return 0.035;
    if (r.contains('classified')) return 0.028;
    return 0.020;
  }

  // ==========================================
  // KULLANICI İLANLARINI BOTLARIN SATIN ALMASI
  // ==========================================
  void _checkUserListingsForBuyers() {
    if (_userListings.isEmpty) return;
    final random = Random();

    final List<MarketListing> toRemove = [];

    for (final listing in _userListings) {
      final marketSkin = getSkinById(listing.skinId);
      final currentPrice = marketSkin?.currentPrice ?? listing.price;

      final ratio = listing.price / currentPrice;

      bool botBuys = false;
      if (ratio <= 0.95) {
        botBuys = random.nextDouble() < 0.80;
      } else if (ratio <= 1.03) {
        botBuys = random.nextDouble() < 0.40;
      } else if (ratio <= 1.15) {
        botBuys = random.nextDouble() < 0.15;
      } else if (ratio <= 1.30) {
        botBuys = random.nextDouble() < 0.03;
      }

      if (botBuys) {
        toRemove.add(listing);
        final buyerName = _botNames[random.nextInt(_botNames.length)];

        _balance += listing.price;

        _recentSoldNotification =
            'İlanınız satıldı: "$buyerName" adlı alıcı ${listing.skinName} eşyanızı belirlediğiniz \$${listing.price.toStringAsFixed(2)} fiyattan satın aldı.';

        _tradeLogs.insert(
          0,
          TradeLog(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            buyerName: buyerName,
            sellerName: 'Sen (Siz)',
            skinName: listing.skinName,
            price: listing.price,
            isBuy: true,
            timestamp: DateTime.now(),
          ),
        );
      }
    }

    if (toRemove.isNotEmpty) {
      _userListings.removeWhere((l) => toRemove.contains(l));
      _saveState();
      notifyListeners();
    }
  }

  // ==========================================
  // KULLANICI İLAN OLUŞTURMA & İPTAL
  // ==========================================
  bool listSkinForSale({
    required PortfolioItem item,
    required double customPrice,
  }) {
    if (customPrice <= 0 || item.quantity <= 0) return false;

    item.quantity -= 1;
    final unitCost = item.averageCost;
    item.totalCost -= unitCost;

    if (item.quantity <= 0) {
      _portfolio.remove(item.skinId);
    }

    final listing = MarketListing(
      id: 'user_list_${DateTime.now().millisecondsSinceEpoch}',
      skinId: item.skinId,
      skinName: item.skinName,
      weaponName: item.weaponName ?? 'Silah',
      imageUrl: item.imageUrl ?? '',
      rarityColor: item.rarityColor ?? '#eb4b4b',
      sellerName: 'Sen (Siz)',
      isUser: true,
      price: customPrice,
      createdAt: DateTime.now(),
    );

    _userListings.insert(0, listing);

    _tradeLogs.insert(
      0,
      TradeLog(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        buyerName: 'Piyasa',
        sellerName: 'Sen (Siz)',
        skinName: item.skinName,
        price: customPrice,
        isBuy: false,
        timestamp: DateTime.now(),
      ),
    );

    _saveState();
    notifyListeners();
    return true;
  }

  void cancelUserListing(String listingId) {
    final index = _userListings.indexWhere((l) => l.id == listingId);
    if (index < 0) return;

    final listing = _userListings.removeAt(index);

    if (_portfolio.containsKey(listing.skinId)) {
      final existing = _portfolio[listing.skinId]!;
      existing.quantity += 1;
    } else {
      _portfolio[listing.skinId] = PortfolioItem(
        skinId: listing.skinId,
        skinName: listing.skinName,
        weaponName: listing.weaponName,
        imageUrl: listing.imageUrl,
        rarityColor: listing.rarityColor,
        quantity: 1,
        totalCost: listing.price,
      );
    }

    _saveState();
    notifyListeners();
  }

  bool buyMarketListing(MarketListing listing) {
    if (_balance < listing.price) return false;

    _balance -= listing.price;

    if (_portfolio.containsKey(listing.skinId)) {
      final existing = _portfolio[listing.skinId]!;
      existing.quantity += 1;
      existing.totalCost += listing.price;
    } else {
      _portfolio[listing.skinId] = PortfolioItem(
        skinId: listing.skinId,
        skinName: listing.skinName,
        weaponName: listing.weaponName,
        imageUrl: listing.imageUrl,
        rarityColor: listing.rarityColor,
        quantity: 1,
        totalCost: listing.price,
      );
    }

    _botListings.removeWhere((l) => l.id == listing.id);

    _tradeLogs.insert(
      0,
      TradeLog(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        buyerName: 'Sen (Siz)',
        sellerName: listing.sellerName,
        skinName: listing.skinName,
        price: listing.price,
        isBuy: true,
        timestamp: DateTime.now(),
      ),
    );

    _saveState();
    notifyListeners();
    return true;
  }

  // ==========================================
  // HABERLER & ETKİNLİKLER
  // ==========================================
  void _triggerRandomMarketEvent() {
    if (_skins.isEmpty) return;
    final random = Random();
    final targetSkin = _skins[random.nextInt(_skins.length)];

    final isBullish = random.nextBool();
    final impact = (random.nextDouble() * 0.15) + 0.05;

    targetSkin.momentum = isBullish ? impact : -impact;

    final events = isBullish
        ? [
            'Büyük bir esporcu ${targetSkin.name} skinini turnuvada kullandı! Talep patladı.',
            'Steam pazarında ${targetSkin.name} için toplu alım gerçekleşti!',
            'Koleksiyoncular ${targetSkin.weaponName} serisini toplamaya başladı!',
          ]
        : [
            'Piyasaya yüklü miktarda ${targetSkin.name} sürüldü, fiyat geriliyor.',
            'Yeni operasyon güncellemesi söylentisi ${targetSkin.weaponName} pazarını sarstı.',
            'Panik satışı: ${targetSkin.name} fiyatında düzeltme yaşanıyor.',
          ];

    final eventTitle = events[random.nextInt(events.length)];

    final news = MarketNews(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: eventTitle,
      description: isBullish
          ? '+%${(impact * 100).toStringAsFixed(1)} ralli beklentisi!'
          : '-%${(impact * 100).toStringAsFixed(1)} düşüş sinyali!',
      timeAgo: 'Az önce',
      isBullish: isBullish,
      targetSkinId: targetSkin.id,
    );

    _newsList.insert(0, news);
    if (_newsList.length > 10) {
      _newsList.removeLast();
    }
  }

  void _generateInitialNews() {
    _newsList.addAll([
      MarketNews(
        id: '1',
        title: 'CS2 Major Şampiyonası yaklaşıyor!',
        description: 'Bıçak ve nadir tüfek skinlerinde yüksek volatilite bekleniyor.',
        timeAgo: '10 dk önce',
        isBullish: true,
      ),
      MarketNews(
        id: '2',
        title: 'Steam Topluluk Pazarı rekor hacme ulaştı.',
        description: 'Kullanıcılar kasa açılışlarından gelen kârı borsaya yönlendiriyor.',
        timeAgo: '25 dk önce',
        isBullish: true,
      ),
    ]);
  }

  // ==========================================
  // AL - SAT VE KASA İŞLEMLERİ
  // ==========================================
  bool buySkin(MarketSkin skin, int quantity) {
    if (quantity <= 0) return false;
    final totalCost = skin.currentPrice * quantity;
    if (_balance < totalCost) return false;

    _balance -= totalCost;

    if (_portfolio.containsKey(skin.id)) {
      final existing = _portfolio[skin.id]!;
      existing.quantity += quantity;
      existing.totalCost += totalCost;
    } else {
      _portfolio[skin.id] = PortfolioItem(
        skinId: skin.id,
        skinName: skin.name,
        weaponName: skin.weaponName,
        imageUrl: skin.imageUrl,
        rarityColor: skin.rarityColor,
        quantity: quantity,
        totalCost: totalCost,
      );
    }

    skin.momentum += 0.015;

    _tradeLogs.insert(
      0,
      TradeLog(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        buyerName: 'Sen (Siz)',
        sellerName: 'Borsa',
        skinName: skin.name,
        price: skin.currentPrice,
        isBuy: true,
        timestamp: DateTime.now(),
      ),
    );

    _saveState();
    notifyListeners();
    return true;
  }

  bool sellSkin(MarketSkin skin, int quantity) {
    if (quantity <= 0) return false;
    if (!_portfolio.containsKey(skin.id)) return false;

    final item = _portfolio[skin.id]!;
    if (item.quantity < quantity) return false;

    final earned = skin.currentPrice * quantity;
    _balance += earned;

    final unitCost = item.averageCost;
    item.quantity -= quantity;
    item.totalCost -= unitCost * quantity;

    if (item.quantity <= 0) {
      _portfolio.remove(skin.id);
    }

    skin.momentum -= 0.015;

    _tradeLogs.insert(
      0,
      TradeLog(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        buyerName: 'Borsa',
        sellerName: 'Sen (Siz)',
        skinName: skin.name,
        price: skin.currentPrice,
        isBuy: false,
        timestamp: DateTime.now(),
      ),
    );

    _saveState();
    notifyListeners();
    return true;
  }

  bool payForCrate(double cratePrice) {
    if (_balance < cratePrice) return false;
    _balance -= cratePrice;
    _saveState();
    notifyListeners();
    return true;
  }

  void addSkinToPortfolioFromCrate({
    required String skinName,
    required String? weaponName,
    required String? imageUrl,
    required String? rarityColor,
    required double estimatedValue,
  }) {
    final existingMarketSkin = _skins.cast<MarketSkin?>().firstWhere(
          (s) => s?.name.toLowerCase() == skinName.toLowerCase(),
          orElse: () => null,
        );

    final skinId = existingMarketSkin?.id ?? 'crate_${skinName.hashCode}';
    final realImage = (imageUrl != null && imageUrl.isNotEmpty)
        ? imageUrl
        : (existingMarketSkin?.imageUrl ?? '');

    if (_portfolio.containsKey(skinId)) {
      final existing = _portfolio[skinId]!;
      existing.quantity += 1;
      if (existing.imageUrl == null || existing.imageUrl!.isEmpty) {
        existing.imageUrl = realImage;
      }
    } else {
      _portfolio[skinId] = PortfolioItem(
        skinId: skinId,
        skinName: skinName,
        weaponName: weaponName,
        imageUrl: realImage,
        rarityColor: rarityColor ?? '#eb4b4b',
        quantity: 1,
        totalCost: 0.0,
      );
    }

    if (existingMarketSkin == null) {
      _skins.add(MarketSkin(
        id: skinId,
        name: skinName,
        weaponName: weaponName ?? 'Silah',
        rarityName: 'Kasa Çıkışı',
        rarityColor: rarityColor ?? '#ffd700',
        imageUrl: imageUrl ?? '',
        currentPrice: estimatedValue,
        volatility: 0.035,
      ));
    }

    _saveState();
    notifyListeners();
  }

  void sellCaseSkinDirectly(double amount) {
    _balance += amount;
    _saveState();
    notifyListeners();
  }

  bool canClaimDailyBonus() {
    if (_lastDailyBonusClaimed == null) return true;
    final diff = DateTime.now().difference(_lastDailyBonusClaimed!);
    return diff.inHours >= 12 || _balance < 5.0;
  }

  void claimDailyBonus() {
    _balance += 250.0;
    _lastDailyBonusClaimed = DateTime.now();
    _saveState();
    notifyListeners();
  }

  // ==========================================
  // KALICI SAKLAMA (PERSISTENCE)
  // ==========================================
  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyBalance, _balance);
    await prefs.setInt(_keyLastActive, DateTime.now().millisecondsSinceEpoch);

    if (_lastDailyBonusClaimed != null) {
      await prefs.setInt(_keyLastBonus, _lastDailyBonusClaimed!.millisecondsSinceEpoch);
    }

    final portfolioMap = <String, dynamic>{};
    _portfolio.forEach((k, v) {
      portfolioMap[k] = v.toJson();
    });
    await prefs.setString(_keyPortfolio, json.encode(portfolioMap));

    final userListingsList = _userListings.map((l) => l.toJson()).toList();
    await prefs.setString(_keyUserListings, json.encode(userListingsList));

    final skinsList = _skins.map((s) => s.toJson()).toList();
    await prefs.setString(_keySkins, json.encode(skinsList));
  }

  @override
  void dispose() {
    _liveTickerTimer?.cancel();
    super.dispose();
  }

  // ==========================================
  // GERÇEKÇİ BAŞLANGIÇ CS2 SKİNLERİ
  // ==========================================
  List<MarketSkin> _generateDefaultSkins() {
    return [
      MarketSkin(
        id: 'awp_dragon_lore',
        name: 'AWP | Dragon Lore',
        weaponName: 'AWP',
        rarityName: 'Covert (Gizli)',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwiYbf_jdk4veqYaF7IfysCnWRxuF4j-B-Xxa_nBovp3Pdwtj9cC_GaAd0DZdwQu9fuhS4kNy0NePntVTbjYpCyyT_3CgY5i9j_a9cBkcCWUKV',
        currentPrice: 4850.00,
        volatility: 0.02,
      ),
      MarketSkin(
        id: 'm4a4_howl',
        name: 'M4A4 | Howl',
        weaponName: 'M4A4',
        rarityName: 'Contraband (Kaçak)',
        rarityColor: '#e4ae39',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL8ypexwiFO0P_6afVSKP-EAm6extF6ueZhW2exwkl2tmTXwt39eCiUPQR2DMN4TOVetUK8xoLgM-K341eM2otDnC6okGoXufBz_TAB',
        currentPrice: 3450.00,
        volatility: 0.018,
      ),
      MarketSkin(
        id: 'knife_karambit_fade',
        name: 'Karambit | Fade',
        weaponName: 'Karambit',
        rarityName: 'Covert Bıçak ★',
        rarityColor: '#ffd700',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL6kJ_m-B1Q7uCvZaZkNM-SD1iWwOpzj-1gSCGn20tztm_UyIn_JHKUbgYlWMcmQ-ZcskSwldS0MOnntAfd3YlMzH35jntXrnE8SOGRGG8',
        currentPrice: 1980.00,
        volatility: 0.025,
      ),
      MarketSkin(
        id: 'knife_butterfly_doppler',
        name: 'Butterfly Knife | Doppler',
        weaponName: 'Butterfly Knife',
        rarityName: 'Covert Bıçak ★',
        rarityColor: '#ffd700',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL6kJ_m-B1Z-ua6bbZrLOmsD2qvw-J3s-p5SiihmSIqsi-HlorwOy7DAVRPVssnHaMUuhe9xIHlMuvqtgPf2IoTyC383Sod7CY-sr4DVfZ2qKPU3g-TNuE-545DeqjFvb87vg',
        currentPrice: 2450.00,
        volatility: 0.03,
      ),
      MarketSkin(
        id: 'ak47_case_hardened',
        name: 'AK-47 | Case Hardened',
        weaponName: 'AK-47',
        rarityName: 'Classified',
        rarityColor: '#d32ce6',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwlcK3wiNK0P2nZKFpH_yaCW-Ej7sk5bE8Sn-2lEpz4zndzoyvdHuUPwFzWZYiE7EK4Bi4k9TlY-y24FbAy9USGSiZd5Q',
        currentPrice: 450.00,
        volatility: 0.04,
      ),
      MarketSkin(
        id: 'ak47_fire_serpent',
        name: 'AK-47 | Fire Serpent',
        weaponName: 'AK-47',
        rarityName: 'Covert',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwlcK3wiFO0PSneqF-JeKDC2mE_u995LZWTTuygxIYvzSCkpu3cnvFPQB2DpUkROFY4Rntw93lP7i241DbiI1BxSuviHlKunk_6-sHU71lpPMTRLyP4Q',
        currentPrice: 820.00,
        volatility: 0.022,
      ),
      MarketSkin(
        id: 'awp_asiimov',
        name: 'AWP | Asiimov',
        weaponName: 'AWP',
        rarityName: 'Covert',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwiYbf_jdk7uW-V6V-Kf2cGFidxOp_pewnF3nhxEt0sGnSzN76dH3GOg9xC8FyEORftRe-x9PuYurq71bW3d8UnjK-0H0YSTpMGQ',
        currentPrice: 135.00,
        volatility: 0.028,
      ),
      MarketSkin(
        id: 'm4a1_printstream',
        name: 'M4A1-S | Printstream',
        weaponName: 'M4A1-S',
        rarityName: 'Covert',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL8ypexwjFS4_ega6F_H_OGMWrEwL9lj_F7Rienhgk1tjyIpYPwJiPTcAAoCpsiEO5ZsUbpm9C2Zuni4VHW3o5EzSX62HxP7Sg96-hWVqYi_6TJz1aW0nxrkGs',
        currentPrice: 195.00,
        volatility: 0.032,
      ),
      MarketSkin(
        id: 'desert_eagle_printstream',
        name: 'Desert Eagle | Printstream',
        weaponName: 'Desert Eagle',
        rarityName: 'Covert',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL1m5fn8Sdk7OeRbKFsJ8-DHG6e1f1iouRoQha_nBovp3OGmdeqInyVP1V0XsYlRbEI50a5wNyzZr605AyI3t5MmCSohylAuC89_a9cBoMY9UkV',
        currentPrice: 90.00,
        volatility: 0.035,
      ),
      MarketSkin(
        id: 'usps_kill_confirmed',
        name: 'USP-S | Kill Confirmed',
        weaponName: 'USP-S',
        rarityName: 'Covert',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLkjYbf7itX6vytbbZSI-WsG3SA_uV_vO1WTCa9kxQ1vjiBpYPwJiPTcFB2Xpp5TO5cskG9lYCxZu_jsVCL3o4Xnij23ClO5ik9tegFA_It8qHJz1aWe-uc160',
        currentPrice: 165.00,
        volatility: 0.026,
      ),
      MarketSkin(
        id: 'ak47_redline',
        name: 'AK-47 | Redline',
        weaponName: 'AK-47',
        rarityName: 'Classified',
        rarityColor: '#d32ce6',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwlcK3wiFO0POlPPNSI_-RHGavzedxuPUnFniykEtzsWWBzoyuIiifaAchDZUjTOZe4RC_w4buM-6z7wzbgokUyzK-0H08hRGDMA',
        currentPrice: 19.50,
        volatility: 0.03,
      ),
      MarketSkin(
        id: 'p90_asiimov',
        name: 'P90 | Asiimov',
        weaponName: 'P90',
        rarityName: 'Covert',
        rarityColor: '#eb4b4b',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLhx8bf_jdk_6v-JaV-KfmeAXGvzedxuPUnTSjikRgksjuBzoz4dXLFb1QoC8QlTLQD4EPqk4LvN-Pns1aMioNBzTK-0H3gQVv65g',
        currentPrice: 24.00,
        volatility: 0.038,
      ),
      MarketSkin(
        id: 'glock_water_elemental',
        name: 'Glock-18 | Water Elemental',
        weaponName: 'Glock-18',
        rarityName: 'Classified',
        rarityColor: '#d32ce6',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL2kpnj9h1Y-s2pZKtuK72fB3aFxP11te99cCW6khUz_TjVyompc3-QOFR2DJQkFOMJtBbqk9LlY-7n5QLZjtkTxCWqhixPv311o7FVIf8eASQ',
        currentPrice: 12.00,
        volatility: 0.035,
      ),
      MarketSkin(
        id: 'awp_safari_mesh',
        name: 'AWP | Safari Mesh',
        weaponName: 'AWP',
        rarityName: 'Industrial',
        rarityColor: '#5e98d9',
        imageUrl: 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwiYbf7jJk4ve9YJt5If6sAm6Xyfo45uU7HS_nzU914z_dzImtdXyQZlMjCJIkFOUI5ES9k9PkPriz71bdiJUFk3tlgygeXw',
        currentPrice: 1.45,
        volatility: 0.05,
      ),
    ];
  }
}
