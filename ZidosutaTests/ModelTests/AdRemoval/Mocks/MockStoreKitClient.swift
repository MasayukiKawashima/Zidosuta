//
//  MockStoreKitClient.swift
//  ZidosutaTests
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation
@testable import Zidosuta

/// StoreKitClient のモック。
/// isEntitled の結果を返すタイミングと、entitlementUpdates に流す値をテストから操作する。
/// isEntitled はメインアクター以外からも呼ばれるので、状態はロックで守る
final class MockStoreKitClient: StoreKitClientProtocol, @unchecked Sendable {

  
  // MARK: - Properties

  private let lock = NSLock()

  private var entitlementContinuations: [CheckedContinuation<Bool, Never>] = []
  /// isEntitled が呼ばれる前に resolveEntitlement された場合の結果
  private var pendingEntitlement: Bool?
  private var updatesContinuation: AsyncStream<Bool>.Continuation?

  private var _isEntitledCallCount = 0
  private var _entitlementUpdatesCallCount = 0
  private var _purchaseCallCount = 0
  private var _syncCallCount = 0

  /// purchase が返す結果（またはエラー）
  var purchaseResult: Result<PurchaseOutcome, Error> = .success(.purchased)
  /// sync が投げるエラー（nil なら成功）
  var syncError: Error?
  /// displayPrice が返す結果
  var displayPriceResult: Result<String?, Error> = .success("¥100")

  var isEntitledCallCount: Int { withLock { _isEntitledCallCount } }
  var entitlementUpdatesCallCount: Int { withLock { _entitlementUpdatesCallCount } }
  var purchaseCallCount: Int { withLock { _purchaseCallCount } }
  var syncCallCount: Int { withLock { _syncCallCount } }
  /// isEntitled が呼ばれて、結果を待っている数
  var waitingEntitlementCount: Int { withLock { entitlementContinuations.count } }

  // MARK: - Control

  /// 待っている isEntitled に結果を返す。まだ呼ばれていなければ、次の呼び出しですぐ返す
  func resolveEntitlement(_ entitled: Bool) {
    let continuations: [CheckedContinuation<Bool, Never>] = withLock {
      if entitlementContinuations.isEmpty {
        pendingEntitlement = entitled
        return []
      }
      let pending = entitlementContinuations
      entitlementContinuations.removeAll()
      return pending
    }
    continuations.forEach { $0.resume(returning: entitled) }
  }

  /// entitlementUpdates に値を流す（使用中の購入・返金を再現する）
  func sendUpdate(_ entitled: Bool) {
    let continuation = withLock { updatesContinuation }
    continuation?.yield(entitled)
  }

  // MARK: - StoreKitClientProtocol

  /// その商品を今持っているかを返すメソッドのスタブ
  func isEntitled(to productID: String) async -> Bool {
    let preset: Bool? = withLock {
      _isEntitledCallCount += 1
      defer { pendingEntitlement = nil }
      return pendingEntitlement
    }
    if let preset { return preset }
    return await withCheckedContinuation { continuation in
      withLock { entitlementContinuations.append(continuation) }
    }
  }

  /// Transaction.updates を「その商品を今持っているか」に変換して流すメソッドのスタブ
  func entitlementUpdates(for productID: String) -> AsyncStream<Bool> {
    let (stream, continuation) = AsyncStream.makeStream(of: Bool.self)
    withLock {
      _entitlementUpdatesCallCount += 1
      updatesContinuation = continuation
    }
    return stream
  }

  /// 表示価格を取得するメソッドのスタブ
  func displayPrice(of productID: String) async throws -> String? {
    try displayPriceResult.get()
  }

  /// 購入処理のスタブ
  func purchase(_ productID: String) async throws -> PurchaseOutcome {
    withLock { _purchaseCallCount += 1 }
    return try purchaseResult.get()
  }

  /// App Store と購入情報を同期するメソッドのスタブ
  func sync() async throws {
    withLock { _syncCallCount += 1 }
    if let syncError { throw syncError }
  }

  // MARK: - Private

  private func withLock<T>(_ body: () -> T) -> T {
    lock.lock()
    defer { lock.unlock() }
    return body()
  }
}
