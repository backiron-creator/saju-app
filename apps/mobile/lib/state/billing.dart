import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_error.dart';
import '../core/purchase.dart';
import '../models/billing.dart';
import 'providers.dart';

final purchaseServiceProvider = Provider<PurchaseService>((ref) => GooglePlayPurchaseService());

/// 가격표(상품·유료 항목·유료 잠금 여부·구글 결제 준비 여부)
final catalogProvider = FutureProvider<Catalog>((ref) => ref.read(apiProvider).catalog());

/// 내 포인트(잔액·내역·연 풀이)
final walletProvider = FutureProvider<Wallet>((ref) => ref.read(apiProvider).wallet());

final inviteProvider = FutureProvider<InviteInfo>((ref) => ref.read(apiProvider).invite());

/// 스토어 가격 문구(상품 id → ₩3,300). 구글 결제를 못 쓰면 빈 값.
final storePricesProvider = FutureProvider<Map<String, String>>((ref) async {
  final c = await ref.watch(catalogProvider.future);
  final svc = ref.read(purchaseServiceProvider);
  if (!c.googleReady || !await svc.available()) return const {};
  try {
    return await svc.prices(c.products.map((p) => p.id).toSet());
  } catch (_) {
    return const {};
  }
});

/// 결제 상태 알림(화면이 스낵바로 보여 준다)
class BillingNotice {
  const BillingNotice(this.text, {this.busy = false});
  final String text;
  final bool busy;
}

class BillingNoticeNotifier extends Notifier<BillingNotice?> {
  @override
  BillingNotice? build() => null;
  void set(BillingNotice? v) => state = v;
}

final billingNoticeProvider = NotifierProvider<BillingNoticeNotifier, BillingNotice?>(BillingNoticeNotifier.new);

/// 구글 결제 흐름: 결제창 → (구글) → 결제 토큰을 서버로 → 서버가 구글에 확인하고 포인트 넣음 → 소모(consume).
/// 앱이 중간에 꺼져도 다음에 start() 할 때 못 끝낸 결제를 다시 불러와 포인트를 받는다(서버는 같은 결제를 한 번만 넣음).
class BillingController {
  BillingController(this.ref);
  final Ref ref;
  StreamSubscription<List<StorePurchase>>? _sub;
  bool _starting = false;

  PurchaseService get _svc => ref.read(purchaseServiceProvider);

  Future<void> start() async {
    if (_sub != null || _starting) return;
    _starting = true;
    try {
      final c = await ref.read(apiProvider).catalog();
      if (!c.googleReady || !await _svc.available()) return;
      _sub = _svc.updates.listen(_onUpdates);
      await _svc.restore(c.accountTag);
    } catch (_) {
      // 결제 준비가 안 돼도 앱의 다른 기능은 그대로 쓴다
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  void _notice(String text, {bool busy = false}) =>
      ref.read(billingNoticeProvider.notifier).set(BillingNotice(text, busy: busy));

  Future<void> _onUpdates(List<StorePurchase> list) async {
    for (final p in list) {
      switch (p.status) {
        case StorePurchaseStatus.pending:
          _notice('결제를 기다리고 있어요. 결제가 끝나면 포인트가 들어와요.', busy: true);
        case StorePurchaseStatus.canceled:
          _notice('결제를 취소했어요.');
        case StorePurchaseStatus.error:
          _notice('결제가 끝나지 않았어요. ${p.error ?? ''}'.trim());
        case StorePurchaseStatus.purchased:
          await _deliver(p);
      }
    }
  }

  Future<void> _deliver(StorePurchase p) async {
    _notice('결제를 확인하고 있어요…', busy: true);
    try {
      final r = await ref.read(apiProvider).googlePurchase(p.productId, p.token);
      await _svc.finish(p);
      ref.invalidate(walletProvider);
      _notice('${r.points}포인트가 들어왔어요. 지금 ${r.balance}P 있어요.');
    } on ApiException catch (e) {
      // 확인이 안 된 결제(가짜·취소)는 소모하지 않는다. 진짜 결제면 구글이 3일 뒤 자동 환불한다.
      _notice(e.message);
    } catch (_) {
      _notice('결제 확인이 잠시 안 돼요. 앱을 다시 열면 자동으로 다시 확인해요.');
    }
  }

  /// 구글 결제창 띄우기
  Future<void> buy(PointProduct product) async {
    final c = await ref.read(catalogProvider.future);
    if (!c.googleReady || !await _svc.available()) {
      _notice('아직 결제를 받을 준비가 안 됐어요. 조금만 기다려 주세요.');
      return;
    }
    await start();
    final ok = await _svc.buy(product.id, c.accountTag);
    if (!ok) _notice('결제창을 열지 못했어요. 잠시 후 다시 시도해 주세요.');
  }

  /// 운영자 시험 충전(돈이 오가지 않음)
  Future<void> testBuy(PointProduct product) async {
    try {
      final r = await ref.read(apiProvider).testPurchase(product.id);
      ref.invalidate(walletProvider);
      _notice('시험 충전 ${r.points}P 완료. 지금 ${r.balance}P 있어요.');
    } on ApiException catch (e) {
      _notice(e.message);
    }
  }

  /// 잠긴 풀이를 포인트로 연다. 성공하면 true.
  Future<bool> unlock(LockInfo lock) async {
    try {
      final balance = await ref.read(apiProvider).unlock(lock);
      ref.invalidate(walletProvider);
      _notice('${lock.label}을(를) 열었어요. 남은 포인트 ${balance}P');
      return true;
    } on ApiException catch (e) {
      _notice(e.message);
      return false;
    }
  }
}

final billingControllerProvider = Provider<BillingController>((ref) {
  final c = BillingController(ref);
  ref.onDispose(c.stop);
  return c;
});
