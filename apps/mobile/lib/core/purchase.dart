import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// 구글 플레이 결제 한 건(앱 쪽에서 본 모습)
enum StorePurchaseStatus { purchased, pending, canceled, error }

class StorePurchase {
  const StorePurchase(this.productId, this.token, this.status, {this.error, this.raw});
  final String productId;
  final String token; // 서버가 구글에 확인할 때 쓰는 purchaseToken
  final StorePurchaseStatus status;
  final String? error;
  final Object? raw; // 플러그인의 PurchaseDetails (finish 때 다시 넘김)
}

/// 포인트 결제(구글 플레이 인앱 결제). 테스트에서는 가짜로 바꾼다.
abstract class PurchaseService {
  /// 이 휴대폰에서 구글 결제를 쓸 수 있는지(안드로이드 + 플레이 스토어).
  Future<bool> available();

  /// 결제 진행 소식(완료·대기·취소·오류). 앱을 다시 켰을 때 못 끝낸 결제도 여기로 온다(restore 뒤).
  Stream<List<StorePurchase>> get updates;

  /// 상품 id → 스토어가 보여 주는 가격 문구(예: ₩3,300). 플레이 콘솔에 없는 상품은 빠진다.
  Future<Map<String, String>> prices(Set<String> productIds);

  /// 결제창을 띄운다. accountTag 는 서버가 준 계정 표시(다른 계정이 결제 토큰을 가로채 쓰지 못하게).
  Future<bool> buy(String productId, String accountTag);

  /// 끝내지 못한 결제(포인트를 못 받은 결제)를 다시 불러온다. updates 로 온다.
  Future<void> restore(String accountTag);

  /// 서버가 포인트를 넣은 뒤 부른다. 소모(consume)해야 같은 상품을 다시 살 수 있다.
  Future<void> finish(StorePurchase p);
}

class GooglePlayPurchaseService implements PurchaseService {
  final _iap = InAppPurchase.instance;
  final _details = <String, ProductDetails>{};

  @override
  Future<bool> available() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _iap.isAvailable();
    } catch (e) {
      debugPrint('구글 결제 확인 실패: $e');
      return false;
    }
  }

  @override
  Stream<List<StorePurchase>> get updates => _iap.purchaseStream.map((list) => list.map(_convert).toList());

  StorePurchase _convert(PurchaseDetails p) {
    final status = switch (p.status) {
      PurchaseStatus.purchased || PurchaseStatus.restored => StorePurchaseStatus.purchased,
      PurchaseStatus.pending => StorePurchaseStatus.pending,
      PurchaseStatus.canceled => StorePurchaseStatus.canceled,
      PurchaseStatus.error => StorePurchaseStatus.error,
    };
    return StorePurchase(p.productID, p.verificationData.serverVerificationData, status,
        error: p.error?.message, raw: p);
  }

  @override
  Future<Map<String, String>> prices(Set<String> productIds) async {
    final r = await _iap.queryProductDetails(productIds);
    for (final d in r.productDetails) {
      _details[d.id] = d;
    }
    return {for (final d in r.productDetails) d.id: d.price};
  }

  @override
  Future<bool> buy(String productId, String accountTag) async {
    final d = _details[productId] ?? (await _iap.queryProductDetails({productId})).productDetails.firstOrNull;
    if (d == null) return false;
    _details[productId] = d;
    // autoConsume 을 끄고, 서버가 포인트를 넣은 뒤에 소모한다(앱이 중간에 꺼져도 다시 불러와 받을 수 있게).
    return _iap.buyConsumable(
        purchaseParam: PurchaseParam(productDetails: d, applicationUserName: accountTag), autoConsume: false);
  }

  @override
  Future<void> restore(String accountTag) => _iap.restorePurchases(applicationUserName: accountTag);

  @override
  Future<void> finish(StorePurchase p) async {
    final raw = p.raw;
    if (raw is! PurchaseDetails) return;
    final android = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    await android.consumePurchase(raw);
  }
}
