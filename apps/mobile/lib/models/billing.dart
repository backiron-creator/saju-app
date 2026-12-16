// 유료화(포인트) 모델: 가격표, 지갑, 잠금 정보.

/// 잠긴 유료 풀이. 서버가 402 LOCKED 오류나 궁합 결과의 lock 으로 준다.
/// target 은 그대로 POST /me/unlocks 에 보내면 된다.
class LockInfo {
  const LockInfo({required this.item, required this.title, required this.label, required this.price,
      required this.per, required this.balance, required this.target});

  final String item, title, label, per;
  final int price, balance;
  final Map<String, dynamic> target;

  bool get affordable => balance >= price;

  static LockInfo? tryParse(Object? j) {
    if (j is! Map) return null;
    final m = j.cast<String, dynamic>();
    return LockInfo(
      item: m['item'] as String? ?? '',
      title: m['title'] as String? ?? '',
      label: m['label'] as String? ?? '',
      price: (m['price'] as num?)?.toInt() ?? 0,
      per: m['per'] as String? ?? '',
      balance: (m['balance'] as num?)?.toInt() ?? 0,
      target: ((m['target'] as Map?) ?? const {}).cast<String, dynamic>(),
    );
  }
}

class PointProduct {
  const PointProduct(this.id, this.points, this.priceKrw, this.label, this.badge);
  final String id, label;
  final int points, priceKrw;
  final String? badge;

  factory PointProduct.fromJson(Map<String, dynamic> j) => PointProduct(j['id'] as String,
      (j['points'] as num).toInt(), (j['price_krw'] as num).toInt(), j['label'] as String, j['badge'] as String?);
}

class PaidItem {
  const PaidItem(this.item, this.label, this.price, this.per);
  final String item, label, per;
  final int price;

  factory PaidItem.fromJson(Map<String, dynamic> j) =>
      PaidItem(j['item'] as String, j['label'] as String, (j['price'] as num).toInt(), j['per'] as String);
}

class Catalog {
  const Catalog({required this.products, required this.items, required this.paywall, required this.store,
      required this.canTest, required this.accountTag, required this.bonus});

  final List<PointProduct> products;
  final List<PaidItem> items;
  final bool paywall, canTest;
  final String store; // google | none
  final String accountTag;
  final Map<String, int> bonus;

  bool get googleReady => store == 'google';

  factory Catalog.fromJson(Map<String, dynamic> j) => Catalog(
        products: (j['products'] as List).map((e) => PointProduct.fromJson((e as Map).cast())).toList(),
        items: (j['items'] as List).map((e) => PaidItem.fromJson((e as Map).cast())).toList(),
        paywall: j['paywall'] as bool? ?? false,
        store: j['store'] as String? ?? 'none',
        canTest: j['can_test'] as bool? ?? false,
        accountTag: j['account_tag'] as String? ?? '',
        bonus: ((j['bonus'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', (v as num).toInt())),
      );
}

class LedgerEntry {
  const LedgerEntry(this.kind, this.points, this.memo, this.at);
  final String kind, memo;
  final int points;
  final DateTime at;

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(j['kind'] as String,
      (j['points'] as num).toInt(), j['memo'] as String? ?? '', DateTime.parse(j['created_at'] as String).toLocal());
}

class UnlockedItem {
  const UnlockedItem(this.item, this.label, this.price, this.at);
  final String item, label;
  final int price;
  final DateTime at;

  factory UnlockedItem.fromJson(Map<String, dynamic> j) => UnlockedItem(j['item'] as String, j['label'] as String,
      (j['price'] as num).toInt(), DateTime.parse(j['created_at'] as String).toLocal());
}

class Wallet {
  const Wallet({required this.balance, required this.paid, required this.bonus, required this.history,
      required this.unlocks});
  final int balance, paid, bonus;
  final List<LedgerEntry> history;
  final List<UnlockedItem> unlocks;

  factory Wallet.fromJson(Map<String, dynamic> j) => Wallet(
        balance: (j['balance'] as num).toInt(),
        paid: (j['paid'] as num).toInt(),
        bonus: (j['bonus'] as num).toInt(),
        history: ((j['history'] as List?) ?? const []).map((e) => LedgerEntry.fromJson((e as Map).cast())).toList(),
        unlocks: ((j['unlocks'] as List?) ?? const []).map((e) => UnlockedItem.fromJson((e as Map).cast())).toList(),
      );
}

/// 결제를 마치고 서버가 포인트를 넣은 결과
class PurchaseResult {
  const PurchaseResult(this.points, this.balance, this.store);
  final int points, balance;
  final String store;

  factory PurchaseResult.fromJson(Map<String, dynamic> j) =>
      PurchaseResult((j['points'] as num).toInt(), (j['balance'] as num).toInt(), j['store'] as String);
}

/// 친구 초대(서버 /me/invite)
class InviteInfo {
  const InviteInfo({
    required this.code,
    required this.inviterPoints,
    required this.inviteePoints,
    required this.monthlyCap,
    required this.days,
    required this.invitedCount,
    required this.earnedPoints,
    required this.redeemed,
    required this.canRedeem,
    this.redeemUntil,
  });
  final String code;
  final int inviterPoints, inviteePoints, monthlyCap, days, invitedCount, earnedPoints;
  final bool redeemed, canRedeem;
  final DateTime? redeemUntil;

  factory InviteInfo.fromJson(Map<String, dynamic> j) => InviteInfo(
        code: j['code'] as String,
        inviterPoints: (j['inviter_points'] as num).toInt(),
        inviteePoints: (j['invitee_points'] as num).toInt(),
        monthlyCap: (j['monthly_cap'] as num).toInt(),
        days: (j['days'] as num).toInt(),
        invitedCount: (j['invited_count'] as num).toInt(),
        earnedPoints: (j['earned_points'] as num).toInt(),
        redeemed: j['redeemed'] as bool,
        canRedeem: j['can_redeem'] as bool,
        redeemUntil: j['redeem_until'] == null ? null : DateTime.parse(j['redeem_until'] as String).toLocal(),
      );
}
