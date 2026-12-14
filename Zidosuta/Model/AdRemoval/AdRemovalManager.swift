//
//  AdRemovalManager.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation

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
      guard oldValue != state else { return }
      // 購入者の端末では広告SDKを動かさない。
      // 広告を表示するかの判断（AdDisplayPolicy）とは別の問いなので、ここでは state を直接見る
      if state == .notPurchased {
        adSDK.startIfNeeded()
      }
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
  /// waitForInitialDetermination で待っている呼び出し
  private var waiters: [CheckedContinuation<Void, Never>] = []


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

  /// 判定が出るか、timeout 秒が経つか、早いほうで戻る（SceneDelegate が呼ぶ）。
  /// タイムアウトは最初の画面を待たせる上限であり、問い合わせの打ち切りではない
  func waitForInitialDetermination(timeout: TimeInterval) async {
    // .unknownじゃないということは購入状態の判定がすでにでているので、それ以上は処理をおこなわない
    guard state == .unknown else { return }

    let sleep = self.sleep
    //　Taskをキャンセルさせるかもしれないので、timeoutTaskとして保持する
    let timeoutTask = Task { [weak self] in
      // 待機開始
      await sleep(timeout)
      // Taskがキャンセルされていたら何もせずリターン。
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
    // 待機時間が過ぎるか、それよりも前に購入済みかどうかの判定がでるまでここで処理をとめる
    await withCheckedContinuation { continuation in
      waiters.append(continuation)
    }
    // 判定が先に出た場合、役目を終えたtimeoutTaskをキャンセル扱いにする
    timeoutTask.cancel()
  }


  // MARK: - Entitlement

  /// currentEntitlements を問い合わせて、結果で state を上書きする。
  /// 復元のように、問い合わせの結果が最新だと言えるときに使う
  func refreshEntitlement() async {
    let entitled = await storeKitClient.isEntitled(to: productID)
    state = entitled ? .purchased : .notPurchased
  }


  // MARK: - AdRemovalPurchasing

  func displayPrice() async throws -> String? {
    try await storeKitClient.displayPrice(of: productID)
  }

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
    let entitled = await storeKitClient.isEntitled(to: productID)
    // stateが.unknownじゃないということは、storeKitClient.isEntitled以外の処理で購入状態がすでに確定しているということ
    // その場合で問い合わせが返ってきてもその情報は古いものなので、なにもせずReturnする
    guard state == .unknown else { return }
    state = entitled ? .purchased : .notPurchased
  }

  private func resumeWaiters() {
    let pending = waiters
    waiters.removeAll()
    pending.forEach { $0.resume() }
  }
}
