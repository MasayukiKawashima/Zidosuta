//
//  AdRemovalManager.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation
#if DEBUG
import os
#endif

/// 広告非表示の購入状態を一元管理するクラス。
/// 起動時の判定とタイムアウト待ち、購入・復元、未購入と判明したときの AdMob SDK の初期化を行う。
@MainActor
final class AdRemovalManager: AdRemovalPurchasing {


  // MARK: - Properties

  static let shared = AdRemovalManager(
    productID: Bundle.main.object(forInfoDictionaryKey: "AdRemovalProductID") as? String ?? "",
    storeKitClient: StoreKitClient(),
    adSDK: AdMobService.shared
  )

  /// 現在の購入状態
  private(set) var state: AdRemovalState = .unknown {
    didSet {
      // 新しい値が古い値と違っていた場合のみ処理を行う
      guard oldValue != state else { return }
      // 未購入者の場合のみAdMobを初期化する
      if state == .notPurchased {
        adSDK.startIfNeeded()
      }
      // waitForInitialDetermination内の処理が待機されていた場合は再開させる
      resumeWaiters()
    }
  }

  private let productID: String
  private let storeKitClient: StoreKitClientProtocol
  private let adSDK: AdMobSDKStarting
  /// タイムアウトの待ち方。テストでは「合図するまで戻らない」ものに差し替える
  private let sleep: @Sendable (TimeInterval) async -> Void
  /// Transaction.updates の監視（アプリの寿命の間ずっと続ける）
  private var updatesTask: Task<Void, Never>?
  /// 待機しているwaitForInitialDetermination の 実行状態を保持するためのプロパティ
  private var waiters: [CheckedContinuation<Void, Never>] = []

#if DEBUG
  /// 起動時の判定にかかった時間の実測用（ステップ8）
  private static let logger = Logger(subsystem: "dev.Kawashima.Zidosuta", category: "AdRemoval")
#endif

  // MARK: - Init

  init(productID: String,
       storeKitClient: StoreKitClientProtocol,
       adSDK: AdMobSDKStarting,
       // デフォルトでは「指定された秒数だけ待つクロージャ」をsleepに注入する
       // テストでは「任意のタイミングまで戻らない仕様のクロージャ」を注入する
       sleep: @escaping @Sendable (TimeInterval) async -> Void = { seconds in
    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
  }) {
    self.productID = productID
    self.storeKitClient = storeKitClient
    self.adSDK = adSDK
    self.sleep = sleep
  }


  // MARK: - startTrackingPurchaseState

  func startTrackingPurchaseState() {
    guard updatesTask == nil else { return }
    // 承認待ちの成立・返金・未完了の取引を取りこぼさないよう、起動直後から監視する
    let updates = storeKitClient.entitlementUpdates(for: productID)
    // for await内でupdatesに流れてきたBool値を使って購入状態を更新する
    updatesTask = Task { [weak self] in
      for await entitled in updates {
        self?.state = entitled ? .purchased : .notPurchased
      }
    }
    // 起動時の購入世帯の判定。タイムアウトしてもキャンセルせず、結果が出るまで待ち続ける
    Task { [weak self] in
      await self?.determineInitialEntitlement()
    }
  }


  // MARK: - waitForInitialDetermination

  /// initで指定された方針にそって、現在進行中の処理を待機させるメソッド
  /// 本番時は最大で呼び出し時に指定された時間だけ待機させる
  /// 指定された時間以下でStateが変更されると、その時点で待機を終了する
  /// テスト時には任意のタイミングで待機時間を終了させるような仕様になる
  func waitForInitialDetermination(timeout: TimeInterval) async {
    // .unknownじゃないということは購入状態の判定がすでにでているので、それ以上は処理をおこなわない
    guard state == .unknown else { return }

    let sleep = self.sleep
    //　Taskをキャンセルさせるかもしれないので、timeoutTaskとして保持する
    // ここで作ったTaskはすぐには実行されない。なぜなら現在はこの関数（waitForInitialDetermination）が実行中だから
    // このTaskと関数はMainActor（AdRemovalManagerが @MainActorなため)上で処理されるが、両者は別々のタスクとして並列実行される
    // その際に一つのActor上では同時にひとつのタスクしか処理が実行されないため、
    // waitForInitialDetermination内の await withCheckedContinuation { continuation in　の行でwaitForInitialDeterminationが待機状態になって初めて、このTask内の処理が開始される
    let timeoutTask = Task { [weak self] in
      // 待機開始
      await sleep(timeout)
      // Taskがキャンセルされていたら何もせずリターン
      // 指定された待機時間を過ぎたら次の行に進む
      // 指定された待機時間よりも前に購入済みかどうかの判定が出た場合はtimeoutTask.cancel()がよばれキャンセルされる
      // なぜなら判定が早く帰り、stateが変わるとdidSetでresumeWaiters()が呼ばれ、
      // withCheckedContinuationで止まっていたwaitForInitialDeterminationが動き出す
      // そしてtimeoutTask.cancel()が呼ばれ、Taskがキャンセル扱いになる
      // ちなみにキャンセルされた時点でTask.sleepはエラーを投げて即もどる
      guard !Task.isCancelled else { return }
      // 時間が経ったのでawait withCheckedContinuationで待機させていたwaitForInitialDeterminationを再開させる
      self?.resumeWaiters()
    }
    // 待機時間が過ぎるか、それよりも前に購入済みかどうかの判定がでるまでここで処理を止める
    await withCheckedContinuation { continuation in
      // 後から再開させるために現在の実行状態をwaitersに格納して保持する
      waiters.append(continuation)
    }
    // 判定が先に出た場合、役目を終えたtimeoutTaskをキャンセル扱いにする
    timeoutTask.cancel()
  }


  // MARK: - refreshEntitlement

  /// currentEntitlements を問い合わせて、結果で state を上書きする。
  /// 復元のように、問い合わせの結果が最新だと言えるときに使う
  func refreshEntitlement() async {
    let entitled = await storeKitClient.isEntitled(to: productID)
    state = entitled ? .purchased : .notPurchased
  }


  // MARK: - displayPrice

  func displayPrice() async throws -> String? {
    try await storeKitClient.displayPrice(of: productID)
  }


  // MARK: - purchase

  func purchase() async throws -> PurchaseOutcome {
    let outcome = try await storeKitClient.purchase(productID)
    // .purchasedのときだけ、stateを.purchasedに変更
    // .pendingの場合は、Transaction.updates → entitlementUpdates 経由で、監視の Task が purchased にするためここでは何もしない
    // .cancelledの場合もなにもしない。.cancelledは「今回は買わなかった」という意味で「この商品をもっていない」という意味にはならず
    // 加えて「この商品をもっている」という理由にもならないため、結局商品を購入済みかどうかが判定できない（.unknown)ため
    if outcome == .purchased {
      state = .purchased
    }
    return outcome
  }


  // MARK: - restore

  /// 設定画面の「購入を復元」から呼ぶ。
  /// sync してから問い合わせるので、その結果で上書きする
  func restore() async throws {
    try await storeKitClient.sync()
    await refreshEntitlement()
  }


  // MARK: - Private

  /// 起動時の判定。まだ判定が出ていない（unknown）ときだけ結果を反映する。
  /// 問い合わせが詰まっている間に、購入・返金・承認待ちの成立で状態が決まっていたら、
  /// そちらのほうが新しいので、古い問い合わせの結果で上書きしない
  private func determineInitialEntitlement() async {
    #if DEBUG
    let startedAt = ProcessInfo.processInfo.systemUptime
    #endif
    let entitled = await storeKitClient.isEntitled(to: productID)
    #if DEBUG
    let elapsed = ProcessInfo.processInfo.systemUptime - startedAt
    Self.logger.notice("起動時の判定: \(elapsed, format: .fixed(precision: 3))秒 購入済みかどうか: \(entitled)")
    #endif

    // stateが.unknownじゃないということは、storeKitClient.isEntitled以外の処理で購入状態がすでに確定しているということ
    // その場合で問い合わせが返ってきてもその情報は古いものなので、なにもせずReturnする
    guard state == .unknown else { return }
    state = entitled ? .purchased : .notPurchased
  }

  /// waitForInitialDetermination内で待機されている処理を再開させるメソッド
  private func resumeWaiters() {
    // 一旦、待機している実行状態をpendingに格納する
    let pending = waiters
    // 待機中の実行状態を全て削除
    waiters.removeAll()
    // 待機中の実行状態を再開させる
    pending.forEach { $0.resume() }
  }
}
