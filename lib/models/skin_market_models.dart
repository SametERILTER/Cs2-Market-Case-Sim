import 'dart:math';
import 'package:flutter/material.dart';

class CandleData {
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;
  final DateTime? time;

  CandleData({
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume = 100.0,
    this.time,
  });

  bool get isBullish => close >= open;

  Map<String, dynamic> toJson() => {
        'open': open,
        'high': high,
        'low': low,
        'close': close,
        'volume': volume,
        if (time != null) 'time': time!.millisecondsSinceEpoch,
      };

  factory CandleData.fromJson(Map<String, dynamic> json) => CandleData(
        open: (json['open'] as num).toDouble(),
        high: (json['high'] as num).toDouble(),
        low: (json['low'] as num).toDouble(),
        close: (json['close'] as num).toDouble(),
        volume: (json['volume'] as num?)?.toDouble() ?? 100.0,
        time: json['time'] != null
            ? DateTime.fromMillisecondsSinceEpoch(json['time'] as int)
            : null,
      );
}

class SkinImageHelper {
  static const Map<String, String> skinImages = {
    'awp_dragon_lore': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwiYbf_jdk4veqYaF7IfysCnWRxuF4j-B-Xxa_nBovp3Pdwtj9cC_GaAd0DZdwQu9fuhS4kNy0NePntVTbjYpCyyT_3CgY5i9j_a9cBkcCWUKV',
    'm4a4_howl': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL8ypexwiFO0P_6afVSKP-EAm6extF6ueZhW2exwkl2tmTXwt39eCiUPQR2DMN4TOVetUK8xoLgM-K341eM2otDnC6okGoXufBz_TAB',
    'knife_karambit_fade': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL6kJ_m-B1Q7uCvZaZkNM-SD1iWwOpzj-1gSCGn20tztm_UyIn_JHKUbgYlWMcmQ-ZcskSwldS0MOnntAfd3YlMzH35jntXrnE8SOGRGG8',
    'knife_butterfly_doppler': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL6kJ_m-B1Z-ua6bbZrLOmsD2qvw-J3s-p5SiihmSIqsi-HlorwOy7DAVRPVssnHaMUuhe9xIHlMuvqtgPf2IoTyC383Sod7CY-sr4DVfZ2qKPU3g-TNuE-545DeqjFvb87vg',
    'ak47_case_hardened': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwlcK3wiNK0P2nZKFpH_yaCW-Ej7sk5bE8Sn-2lEpz4zndzoyvdHuUPwFzWZYiE7EK4Bi4k9TlY-y24FbAy9USGSiZd5Q',
    'ak47_fire_serpent': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwlcK3wiFO0PSneqF-JeKDC2mE_u995LZWTTuygxIYvzSCkpu3cnvFPQB2DpUkROFY4Rntw93lP7i241DbiI1BxSuviHlKunk_6-sHU71lpPMTRLyP4Q',
    'awp_asiimov': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwiYbf_jdk7uW-V6V-Kf2cGFidxOp_pewnF3nhxEt0sGnSzN76dH3GOg9xC8FyEORftRe-x9PuYurq71bW3d8UnjK-0H0YSTpMGQ',
    'm4a1_printstream': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL8ypexwjFS4_ega6F_H_OGMWrEwL9lj_F7Rienhgk1tjyIpYPwJiPTcAAoCpsiEO5ZsUbpm9C2Zuni4VHW3o5EzSX62HxP7Sg96-hWVqYi_6TJz1aW0nxrkGs',
    'desert_eagle_printstream': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL1m5fn8Sdk7OeRbKFsJ8-DHG6e1f1iouRoQha_nBovp3OGmdeqInyVP1V0XsYlRbEI50a5wNyzZr605AyI3t5MmCSohylAuC89_a9cBoMY9UkV',
    'usps_kill_confirmed': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLkjYbf7itX6vytbbZSI-WsG3SA_uV_vO1WTCa9kxQ1vjiBpYPwJiPTcFB2Xpp5TO5cskG9lYCxZu_jsVCL3o4Xnij23ClO5ik9tegFA_It8qHJz1aWe-uc160',
    'ak47_redline': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwlcK3wiFO0POlPPNSI_-RHGavzedxuPUnFniykEtzsWWBzoyuIiifaAchDZUjTOZe4RC_w4buM-6z7wzbgokUyzK-0H08hRGDMA',
    'p90_asiimov': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLhx8bf_jdk_6v-JaV-KfmeAXGvzedxuPUnTSjikRgksjuBzoz4dXLFb1QoC8QlTLQD4EPqk4LvN-Pns1aMioNBzTK-0H3gQVv65g',
    'glock_water_elemental': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyL2kpnj9h1Y-s2pZKtuK72fB3aFxP11te99cCW6khUz_TjVyompc3-QOFR2DJQkFOMJtBbqk9LlY-7n5QLZjtkTxCWqhixPv311o7FVIf8eASQ',
    'awp_safari_mesh': 'https://community.akamai.steamstatic.com/economy/image/i0CoZ81Ui0m-9KwlBY1L_18myuGuq1wfhWSaZgMttyVfPaERSR0Wqmu7LAocGIGz3UqlXOLrxM-vMGmW8VNxu5Dx60noTyLwiYbf7jJk4ve9YJt5If6sAm6Xyfo45uU7HS_nzU914z_dzImtdXyQZlMjCJIkFOUI5ES9k9PkPriz71bdiJUFk3tlgygeXw',
  };

  static String getValidImageUrl({required String? id, required String? name, required String? currentUrl}) {
    if (currentUrl != null &&
        currentUrl.isNotEmpty &&
        !currentUrl.contains('githubusercontent') &&
        currentUrl.startsWith('http')) {
      return currentUrl;
    }
    if (id != null && skinImages.containsKey(id)) {
      return skinImages[id]!;
    }
    if (name != null) {
      final lower = name.toLowerCase();
      if (lower.contains('dragon lore')) return skinImages['awp_dragon_lore']!;
      if (lower.contains('howl')) return skinImages['m4a4_howl']!;
      if (lower.contains('karambit')) return skinImages['knife_karambit_fade']!;
      if (lower.contains('butterfly')) return skinImages['knife_butterfly_doppler']!;
      if (lower.contains('case hardened')) return skinImages['ak47_case_hardened']!;
      if (lower.contains('fire serpent')) return skinImages['ak47_fire_serpent']!;
      if (lower.contains('printstream') && lower.contains('m4')) return skinImages['m4a1_printstream']!;
      if (lower.contains('printstream')) return skinImages['desert_eagle_printstream']!;
      if (lower.contains('kill confirmed')) return skinImages['usps_kill_confirmed']!;
      if (lower.contains('redline')) return skinImages['ak47_redline']!;
      if (lower.contains('water elemental')) return skinImages['glock_water_elemental']!;
      if (lower.contains('asiimov')) return skinImages['awp_asiimov']!;
      if (lower.contains('safari mesh')) return skinImages['awp_safari_mesh']!;
    }
    return currentUrl ?? '';
  }
}

class MarketSkin {
  final String id;
  final String name;
  final String weaponName;
  final String rarityName;
  final String rarityColor;
  String imageUrl;
  double currentPrice;
  double previousPrice;
  double dayOpenPrice;
  List<double> priceHistory;
  List<CandleData> candleHistory;
  final double volatility; // 0.01 to 0.06
  double momentum;         // -0.02 to 0.02

  String get displayImageUrl => SkinImageHelper.getValidImageUrl(id: id, name: name, currentUrl: imageUrl);

  MarketSkin({
    required this.id,
    required this.name,
    required this.weaponName,
    required this.rarityName,
    required this.rarityColor,
    required this.imageUrl,
    required this.currentPrice,
    double? previousPrice,
    double? dayOpenPrice,
    List<double>? priceHistory,
    List<CandleData>? candleHistory,
    this.volatility = 0.025,
    this.momentum = 0.0,
  })  : previousPrice = previousPrice ?? currentPrice,
        dayOpenPrice = dayOpenPrice ?? currentPrice,
        priceHistory = priceHistory ?? [currentPrice],
        candleHistory = (candleHistory != null && candleHistory.isNotEmpty)
            ? candleHistory
            : generateInitialCandles(currentPrice, volatility);

  static List<CandleData> generateInitialCandles(double currentPrice, double vol) {
    final candles = <CandleData>[];
    final rng = Random((currentPrice * 100).toInt() ^ 0x4B3C);
    double cur = currentPrice * 0.94;
    const count = 28;
    for (int i = 0; i < count; i++) {
      final change = (rng.nextDouble() * 2 - 0.98) * vol * cur;
      final open = cur;
      final close = (i == count - 1) ? currentPrice : max(0.10, open + change);
      final high = max(open, close) + rng.nextDouble() * vol * 0.6 * cur;
      final low = max(0.05, min(open, close) - rng.nextDouble() * vol * 0.6 * cur);
      final volume = 50.0 + rng.nextDouble() * 200.0;
      candles.add(CandleData(
        open: double.parse(open.toStringAsFixed(2)),
        high: double.parse(high.toStringAsFixed(2)),
        low: double.parse(low.toStringAsFixed(2)),
        close: double.parse(close.toStringAsFixed(2)),
        volume: volume,
      ));
      cur = close;
    }
    return candles;
  }

  void addOrUpdateCandle(double newPrice) {
    if (candleHistory.isEmpty) {
      candleHistory = generateInitialCandles(newPrice, volatility);
      return;
    }
    final last = candleHistory.last;
    final high = max(last.high, newPrice);
    final low = min(last.low, newPrice);
    candleHistory[candleHistory.length - 1] = CandleData(
      open: last.open,
      high: double.parse(high.toStringAsFixed(2)),
      low: double.parse(low.toStringAsFixed(2)),
      close: double.parse(newPrice.toStringAsFixed(2)),
      volume: last.volume + Random().nextDouble() * 15,
    );
  }

  void pushNewCandle(double newPrice) {
    if (candleHistory.isEmpty) {
      candleHistory = generateInitialCandles(newPrice, volatility);
      return;
    }
    final prevClose = candleHistory.last.close;
    final high = max(prevClose, newPrice) + Random().nextDouble() * volatility * 0.3 * newPrice;
    final low = max(0.05, min(prevClose, newPrice) - Random().nextDouble() * volatility * 0.3 * newPrice);
    candleHistory.add(CandleData(
      open: prevClose,
      high: double.parse(high.toStringAsFixed(2)),
      low: double.parse(low.toStringAsFixed(2)),
      close: double.parse(newPrice.toStringAsFixed(2)),
      volume: 60.0 + Random().nextDouble() * 180.0,
    ));
    if (candleHistory.length > 40) {
      candleHistory.removeAt(0);
    }
  }

  double get change24h => currentPrice - dayOpenPrice;
  double get changePercent24h =>
      dayOpenPrice == 0 ? 0.0 : ((currentPrice - dayOpenPrice) / dayOpenPrice) * 100;

  bool get isPositive => currentPrice >= dayOpenPrice;

  Color getRarityColor() {
    try {
      final hex = rarityColor.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return const Color(0xFFFF9800);
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'weaponName': weaponName,
        'rarityName': rarityName,
        'rarityColor': rarityColor,
        'imageUrl': imageUrl,
        'currentPrice': currentPrice,
        'previousPrice': previousPrice,
        'dayOpenPrice': dayOpenPrice,
        'priceHistory': priceHistory,
        'candleHistory': candleHistory.map((c) => c.toJson()).toList(),
        'volatility': volatility,
        'momentum': momentum,
      };

  factory MarketSkin.fromJson(Map<String, dynamic> json) => MarketSkin(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        weaponName: json['weaponName'] ?? '',
        rarityName: json['rarityName'] ?? '',
        rarityColor: json['rarityColor'] ?? '#eb4b4b',
        imageUrl: json['imageUrl'] ?? '',
        currentPrice: (json['currentPrice'] as num).toDouble(),
        previousPrice: (json['previousPrice'] as num?)?.toDouble(),
        dayOpenPrice: (json['dayOpenPrice'] as num?)?.toDouble(),
        priceHistory: (json['priceHistory'] as List<dynamic>?)
                ?.map((e) => (e as num).toDouble())
                .toList() ??
            [],
        candleHistory: (json['candleHistory'] as List<dynamic>?)
            ?.map((e) => CandleData.fromJson(e as Map<String, dynamic>))
            .toList(),
        volatility: (json['volatility'] as num?)?.toDouble() ?? 0.025,
        momentum: (json['momentum'] as num?)?.toDouble() ?? 0.0,
      );
}

class PortfolioItem {
  final String skinId;
  final String skinName;
  final String? weaponName;
  String? imageUrl;
  final String? rarityColor;
  int quantity;
  double totalCost; // Total cost paid for the holdings

  PortfolioItem({
    required this.skinId,
    required this.skinName,
    this.weaponName,
    this.imageUrl,
    this.rarityColor,
    required this.quantity,
    required this.totalCost,
  });

  double get averageCost => quantity > 0 ? totalCost / quantity : 0.0;
  String get displayImageUrl => SkinImageHelper.getValidImageUrl(id: skinId, name: skinName, currentUrl: imageUrl);

  Map<String, dynamic> toJson() => {
        'skinId': skinId,
        'skinName': skinName,
        'weaponName': weaponName,
        'imageUrl': imageUrl,
        'rarityColor': rarityColor,
        'quantity': quantity,
        'totalCost': totalCost,
      };

  factory PortfolioItem.fromJson(Map<String, dynamic> json) => PortfolioItem(
        skinId: json['skinId'] ?? '',
        skinName: json['skinName'] ?? '',
        weaponName: json['weaponName'],
        imageUrl: json['imageUrl'],
        rarityColor: json['rarityColor'],
        quantity: json['quantity'] ?? 0,
        totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0.0,
      );
}

class MarketNews {
  final String id;
  final String title;
  final String description;
  final String timeAgo;
  final bool isBullish;
  final String? targetSkinId;

  MarketNews({
    required this.id,
    required this.title,
    required this.description,
    required this.timeAgo,
    required this.isBullish,
    this.targetSkinId,
  });
}

class OfflineSummary {
  final Duration elapsed;
  final int cyclesSimulated;
  final double initialPortfolioValue;
  final double finalPortfolioValue;

  OfflineSummary({
    required this.elapsed,
    required this.cyclesSimulated,
    required this.initialPortfolioValue,
    required this.finalPortfolioValue,
  });

  double get valueDiff => finalPortfolioValue - initialPortfolioValue;
  double get percentDiff => initialPortfolioValue > 0
      ? (valueDiff / initialPortfolioValue) * 100
      : 0.0;
}

class MarketListing {
  final String id;
  final String skinId;
  final String skinName;
  final String weaponName;
  String imageUrl;
  final String rarityColor;
  final String sellerName;
  final bool isUser;
  final double price;
  final DateTime createdAt;

  MarketListing({
    required this.id,
    required this.skinId,
    required this.skinName,
    required this.weaponName,
    required this.imageUrl,
    required this.rarityColor,
    required this.sellerName,
    required this.isUser,
    required this.price,
    required this.createdAt,
  });

  String get displayImageUrl => SkinImageHelper.getValidImageUrl(id: skinId, name: skinName, currentUrl: imageUrl);

  Map<String, dynamic> toJson() => {
        'id': id,
        'skinId': skinId,
        'skinName': skinName,
        'weaponName': weaponName,
        'imageUrl': imageUrl,
        'rarityColor': rarityColor,
        'sellerName': sellerName,
        'isUser': isUser,
        'price': price,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  factory MarketListing.fromJson(Map<String, dynamic> json) => MarketListing(
        id: json['id'] ?? '',
        skinId: json['skinId'] ?? '',
        skinName: json['skinName'] ?? '',
        weaponName: json['weaponName'] ?? '',
        imageUrl: json['imageUrl'] ?? '',
        rarityColor: json['rarityColor'] ?? '#eb4b4b',
        sellerName: json['sellerName'] ?? 'Anonim',
        isUser: json['isUser'] ?? false,
        price: (json['price'] as num).toDouble(),
        createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] ?? 0),
      );
}

class TradeLog {
  final String id;
  final String buyerName;
  final String sellerName;
  final String skinName;
  final double price;
  final bool isBuy;
  final DateTime timestamp;

  TradeLog({
    required this.id,
    required this.buyerName,
    required this.sellerName,
    required this.skinName,
    required this.price,
    required this.isBuy,
    required this.timestamp,
  });
}

