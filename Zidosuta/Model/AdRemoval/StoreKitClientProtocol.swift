//
//  StoreKitClientProtocol.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/14.
//

import Foundation

/// 購入処理の結果
enum PurchaseOutcome: Equatable, Sendable {
  // 購入が完了
  case purchased
  // 承認待ち
  case pending

  case cancelled
}

/// StoreKitClient が投げるエラー
enum StoreKitClientError: Error {
  /// 商品が見つからない（Product ID の誤り・未登録など）
  case productNotFound
  /// 取引の署名を検証できなかった
  case unverified
  /// ユーザーが App Store の認証画面をキャンセルした（購入の復元）
  case cancelled
}

protocol StoreKitClientProtocol: Sendable {

  /// currentEntitlements を調べ、その商品を今持っているかを返す
  func isEntitled(to productID: String) async -> Bool

  /// Transaction.updates を「その商品を今持っているか」に変換して流す
  func entitlementUpdates(for productID: String) -> AsyncStream<Bool>

  /// 商品の表示価格（例：¥100）。商品が見つからなければ nil
  func displayPrice(of productID: String) async throws -> String?

  /// 商品を購入する
  func purchase(_ productID: String) async throws -> PurchaseOutcome

  /// App Store と購入情報を同期する（購入の復元）
  func sync() async throws
}
