//
//  AdRemovalManagerTests.swift
//  ZidosutaTests
//
//  Created by 川島真之 on 2026/12/15.
//

import XCTest
@testable import Zidosuta

@MainActor
class AdRemovalManagerTests: XCTestCase {

  // MARK: - Properties

  var sut: AdRemovalManager!
  var storeKitClient: MockStoreKitClient!
  var adSDK: MockAdMobSDKStarting!
  var sleeper: ControlledSleeper!

  /// テスト用のエラー
  private struct TestError: Error {}


  // MARK: - Methods

  override func setUp() async throws {

    try await super.setUp()

    // 各種モックを注入
    storeKitClient = MockStoreKitClient()
    adSDK = MockAdMobSDKStarting()
    sleeper = ControlledSleeper()
    sut = AdRemovalManager(
      productID: "test.product",
      storeKitClient: storeKitClient,
      adSDK: adSDK,
      sleep: sleeper.sleep
    )
  }

  override func tearDown() async throws {

    // 戻されずに残った待ちを戻しておく（continuation を残さないため）
    sleeper.fire()
    storeKitClient.resolveEntitlement(false)

    //　各種モックの削除
    sut = nil
    storeKitClient = nil
    adSDK = nil
    sleeper = nil

    try await super.tearDown()
  }

  /// 条件が満たされるまで、ほかの Task に実行を譲りながら待つ。
  /// AdRemovalManager は状態の変化を通知しないので、Task が進むのをこの方法で待つ
  private func waitUntil(_ condition: () -> Bool) async {
    for _ in 0..<100 where !condition() {
      await Task.yield()
    }
  }

  /// 追跡を始めて、起動時の判定を返し、状態が決まるまで待つ
  private func startAndDetermine(_ entitled: Bool) async {
    storeKitClient.resolveEntitlement(entitled)
    sut.startTrackingPurchaseState()
    await waitUntil { self.sut.state != .unknown }
  }

  // MARK: - TestCases（起動時の判定）

  // 初期状態は unknown で、追跡を始めるまで問い合わせないことをテスト
  func testInitialStateIsUnknown() {

    // 監視を始めていないのであれば、stateは当然.unknownのままのはず
    XCTAssertEqual(sut.state, .unknown)
    // 同じように判定結果は一度も変わっていないはず
    XCTAssertEqual(storeKitClient.isEntitledCallCount, 0)
    // .unknownのままならAdMobの初期化も当然行われないはず
    XCTAssertEqual(adSDK.startCallCount, 0)
  }

  // 購入済みと判定されたら purchased になり、AdMob を初期化しないことをテスト
  func testDeterminesPurchased() async {

    // StoreKitへの問い合わせが購入済み（true)だったと仮定する
    await startAndDetermine(true)

    // stateも.purchasedに変わっているはず
    XCTAssertEqual(sut.state, .purchased)
    // 購入済みならAdMobの初期化も行われないはず
    XCTAssertEqual(adSDK.startCallCount, 0)
  }

  // 未購入と判定されたら notPurchased になり、AdMob を初期化することをテスト
  func testDeterminesNotPurchased() async {

    // StoreKitへの問い合わせが未購入（false)だったと仮定する
    await startAndDetermine(false)

    // stateも.notPurchasedに変わっているはず
    XCTAssertEqual(sut.state, .notPurchased)
    // 未購入なのでAdMobが一回初期化されているはず
    XCTAssertEqual(adSDK.startCallCount, 1)
  }

  // 追跡を2回始めても、監視と問い合わせは1つだけであることをテスト
  // 複数の判定Taskが実行できる状態をあえて作った上で、作られる判定Taskは一つのはずであることを検証する
  func testStartTwiceObservesOnce() async {

    // ２回連続で呼ぶ
    sut.startTrackingPurchaseState()
    sut.startTrackingPurchaseState()
    // 判定の Task が動いて、少なくとも一回は問い合わせが返ってくるのを待つ
    await waitUntil { self.storeKitClient.isEntitledCallCount >= 1 }
    // 2つ目の判定の Task があれば、それも動く機会を与える
    // いったん実行を譲り、他に待っているTaskがあれば実行してもらう。これを念のため10回繰り返す。
    for _ in 0..<10 { await Task.yield() }

    // 二つ目の判定Taskが実行できる状態にした上でも、
    // guard updatesTask == nil else { return }によって、複数の判定Taskが生成されることを防いでいるため、
    // 結局、判定のTaskは一つしか生成されず、実行も一つのはず
    XCTAssertEqual(storeKitClient.entitlementUpdatesCallCount, 1)
    XCTAssertEqual(storeKitClient.isEntitledCallCount, 1)
  }

  // MARK: - TestCases（判定の待ち）

  // 購入状態の判定が出たら、時間切れを待たずに戻ることをテスト
  func testWaitReturnsWhenDeterminedBeforeTimeout() async {

    // 購入状態の監視を開始
    sut.startTrackingPurchaseState()

    let waitTask = Task {
      // 待機を開始。引数のタイムアウト時間は意味なし。スタブ内の処理でこの情報は捨てている。
      // その代わりにスタブのsleepには任意のタイミング（fire()を呼ぶ）で待機を終了させることができる仕様のクロージャが格納されている
      // だが、このテストケースではfire()は呼ばないので、このテストケース自体が終わるまではタイムアウトはおこらない
      await self.sut.waitForInitialDetermination(timeout: 0.8)
    }
    // タイマーが動き出す（＝待ちが始まっている）まで待つ
    await waitUntil { self.sleeper.sleepingCount == 1 }

    // 待機を終了させる前に購入状態の判定を意図的にだす(未購入の判定）
    // 待機の終了メソッド（fire())はこのテストケースでは呼ばない
    // これらによって、待機が終了したのは問い合わせに対するタイムアウトによるものではなく、他の理由により先に購入状態が判定されたからであることが確定する
    storeKitClient.resolveEntitlement(false)
    // Taskが終了するまで待つ
    await waitTask.value

    // 未購入だと判定されたので、stateは.notPurchasedのはず
    XCTAssertEqual(sut.state, .notPurchased)
    // 未購入ならAdMobは一回初期化されているはず
    XCTAssertEqual(adSDK.startCallCount, 1)
  }

  // 時間切れが先なら unknown のまま戻り、後から届いた結果で state が更新されることをテスト
  func testWaitReturnsOnTimeoutAndStateUpdatesLater() async {

    // 購入状態の監視を開始
    sut.startTrackingPurchaseState()

    // 留意点は前のテストケースと同様
    let waitTask = Task {
      await self.sut.waitForInitialDetermination(timeout: 0.8)
    }
    await waitUntil { self.sleeper.sleepingCount == 1 }

    // 購入状態の判定がでるまえに意図的にタイムアウトにする
    // これによって待機の終了がタイムアウトによるものだと確定する
    sleeper.fire()

    // タスクが終了するまでまつ
    await waitTask.value

    // タイムアウト時点の検証
    // 判定が出る前にタイムアウトしたため、stateは.unknownのはず
    XCTAssertEqual(sut.state, .unknown)
    // .unknownなので当然AdMobの初期化も行われていないはず
    XCTAssertEqual(adSDK.startCallCount, 0)


    // その後に遅れて判定が届く（判定は未購入）
    storeKitClient.resolveEntitlement(false)
    // stateが変わるまでまつ
    await waitUntil { self.sut.state != .unknown }

    // 判定が届いた後の検証
    // 判定は未購入だったので、stateは.notPurchasedに変更されているはず
    XCTAssertEqual(sut.state, .notPurchased)
    // 未購入であればAdMobの初期化が一回行われているはず
    XCTAssertEqual(adSDK.startCallCount, 1)
  }

  // すでに購入状態の判定が出ていれば、待たずに戻ることをテスト
  func testWaitReturnsImmediatelyWhenAlreadyDetermined() async {

    // 待機するよりも前に判定を出す（藩邸は購入済み）
    await startAndDetermine(true)

    // すでに判定が出ているのであれば、待機はおこなわれない
    // なぜなら、guard state == .unknown else { return } が効いて即Returnされるから
    await sut.waitForInitialDetermination(timeout: 0.8)

    // 購入済みの判定が出ているので、stateは当然.purchasedのはず
    XCTAssertEqual(sut.state, .purchased)
    // 待機していないのでsleepingCountは0のはず
    XCTAssertEqual(sleeper.sleepingCount, 0)
  }

  // MARK: - TestCases（取引の変化）

  // 取引の変化で購入済み・未購入が切り替わることをテスト（承認の成立・返金）
  func testEntitlementUpdatesSwitchState() async {

    // StoreKitへの問い合わせが未購入（false)だったと仮定する
    await startAndDetermine(false)
    // 未購入ならAdMobは初期化されるため、初期化のカウントは１のはず
    XCTAssertEqual(adSDK.startCallCount, 1)

    // 承認待ちの購入が承認されたケース
    // 購入状態が購入済みに変わったことを検知
    storeKitClient.sendUpdate(true)
    // stateが.purchasedに変わるはずなので、変わるまで待機
    await waitUntil { self.sut.state == .purchased }
    // stateは.purchasedのはず
    XCTAssertEqual(sut.state, .purchased)

    // 返金されたケース
    // 購入状態が未購入に変わったことを検知
    storeKitClient.sendUpdate(false)
    // stateが.notPurchasedに変わるはずなので、変わるまで待機
    await waitUntil { self.sut.state == .notPurchased }
    // stateは .notPurchasedになっているはず
    XCTAssertEqual(sut.state, .notPurchased)
    // notPurchased になるたびに startIfNeeded が呼ばれるため、トータルでAdMobの初期化のカウントは２のはず
    XCTAssertEqual(adSDK.startCallCount, 2)
  }

  // 起動時の判定を待つ間に状態が決まったら、遅れて届いた古い判定でstateを上書きしないことをテスト
  func testLateInitialResultDoesNotOverwrite() async {

    // 購入状態の監視を開始
    sut.startTrackingPurchaseState()
    // 購入状態の判定待ちの状態になるまでまつ
    await waitUntil { self.storeKitClient.waitingEntitlementCount == 1 }

    // 判定待ちの状態において、意図的に待機中の問い合わせ以外の要因によって購入済みの状態にする（判定は購入済み）
    storeKitClient.sendUpdate(true)
    // stateが更新されるまでまつ
    await waitUntil { self.sut.state == .purchased }

    // 待機中の問い合わせに判定がかえる（判定は未購入）
    // ただしこの判定は古い情報である。なぜなら上でこの判定よりもまえに購入済みの判定がでているため
    storeKitClient.resolveEntitlement(false)
    // 待機中のTaskに判定が返っていることを確認する
    await waitUntil { self.storeKitClient.waitingEntitlementCount == 0 }
    // 判定の Task が state を書き換える機会を与える
    // このテストケースでは古い判定でstateを上書きしないことを確認するために、
    // 書き換える機会を与えた上で、書き換えが行われないかを検証する必要がある
    for _ in 0..<10 { await Task.yield() }

    // stateは最新の判定である.purchasedのはず。ここが.notPurchasedだった場合、古い判定でstateが上書きされてしまっていることを意味する。
    XCTAssertEqual(sut.state, .purchased)
    // 購入済みであればAdMobの初期化は行われないはず
    XCTAssertEqual(adSDK.startCallCount, 0)
  }

  // MARK: - TestCases（購入）

  // 購入が完了したら purchased になり、AdMob を初期化しないことをテスト
  func testPurchaseCompleted() async throws {

    // StoreKitへの問い合わせが未購入（false)だったと仮定する
    // 購入処理を始める前は未購入状態であることを確定させる
    await startAndDetermine(false)
    // 購入処理は成功するという決め打ちをする
    storeKitClient.purchaseResult = .success(.purchased)

    // 購入処理。成功で決め打っているので成功する
    let outcome = try await sut.purchase()

    // 購入処理の結果は.purchasedのはず
    XCTAssertEqual(outcome, .purchased)
    // stateも.purchasedになっているはず
    XCTAssertEqual(sut.state, .purchased)
    // 最初は未購入だったため、そこでAdMobは一回初期化されているはず
    XCTAssertEqual(adSDK.startCallCount, 1)
  }

  // 承認待ちでは state が変わらないことをテスト
  func testPurchasePending() async throws {

    // StoreKitへの問い合わせが未購入（false)だったと仮定する
    // 購入処理を始める前は未購入状態であることを確定させる
    await startAndDetermine(false)

    // 購入手続きは受け付けたが、承認待ちであるというふうに決め打ちをする
    storeKitClient.purchaseResult = .success(.pending)

    // 購入処理。承認待ちで決め打っているので承認待ちになる
    let outcome = try await sut.purchase()

    XCTAssertEqual(outcome, .pending)
    // 承認待ちはまだ購入されていないので、.notPurchasedになることを検証
    XCTAssertEqual(sut.state, .notPurchased)
  }

  // キャンセルでは state が変わらないことをテスト
  func testPurchaseCancelled() async throws {

    // StoreKitへの問い合わせが未購入（false)だったと仮定する
    // 購入処理を始める前は未購入状態であることを確定させる
    await startAndDetermine(false)
    // 購入処理はキャンセルされたといふうに決め打ちする
    storeKitClient.purchaseResult = .success(.cancelled)

    let outcome = try await sut.purchase()

    XCTAssertEqual(outcome, .cancelled)
    XCTAssertEqual(sut.state, .notPurchased)
  }

  // 購入でエラーが起きたら、そのまま投げられ、state が変わらないことをテスト
  func testPurchaseError() async {

    // StoreKitへの問い合わせが未購入（false)だったと仮定する
    // 購入処理を始める前は未購入状態であることを確定させる
    await startAndDetermine(false)
    // 購入処理は失敗することを決めうちする
    storeKitClient.purchaseResult = .failure(TestError())

    do {
      _ = try await sut.purchase()
      // 購入処理は成功しないはずなので、catchに処理が移らなかったらテスト失敗
      XCTFail("エラーが投げられるはず")
    } catch is TestError {
      // エラーが投げられば何もせず、stateの検証処理に進む
    } catch {
      XCTFail("想定外のエラー: \(error)")
    }
    // 購入処理がエラーを投げたため、stateは.notPurchasedから変わってないはず
    XCTAssertEqual(sut.state, .notPurchased)
  }

  // MARK: - TestCases（復元）

  // 復元では、同期してから再判定し、その結果で state を上書きすることをテスト
  func testRestoreSyncsAndRedetermines() async throws {

    // 最初（起動時）のStoreKitへの問い合わせは未購入（false)だったと仮定する
    await startAndDetermine(false)
    XCTAssertEqual(storeKitClient.isEntitledCallCount, 1)

    // 手動同期（復元）のStoreKitへの問い合わせ購入済み（true)だったと決め打つ
    storeKitClient.resolveEntitlement(true)

    // 複合開始。上でここでの問い合わせの結果が購入済み（true)だと決め打っているので、購入済みという判定がかえる
    try await sut.restore()

    // 手動同期の回数は一回のはず
    XCTAssertEqual(storeKitClient.syncCallCount, 1)
    // StoreKitへの問い合わせは起動時の問い合わせと合わせて２回のはず
    XCTAssertEqual(storeKitClient.isEntitledCallCount, 2)
    // 同期での問い合わせは購入済みで決めうったため、stateも.purchasedで更新されているはず
    XCTAssertEqual(sut.state, .purchased)
  }

  // 同期でエラーが起きたら、そのまま投げられ、再判定しないことをテスト
  func testRestoreSyncError() async {

    // 最初（起動時）のStoreKitへの問い合わせは未購入（false)だったと仮定する
    await startAndDetermine(false)
    // 同期処理はエラーが発生することを決め打つ
    storeKitClient.syncError = TestError()

    do {
      try await sut.restore()
      XCTFail("エラーが投げられるはず")
    } catch is TestError {
      // 成功
    } catch {
      XCTFail("想定外のエラー: \(error)")
    }
    // StoreKitへの問い合わせは最初（起動時）の一回しか成功していないのでカウントは１になるはず
    XCTAssertEqual(storeKitClient.isEntitledCallCount, 1)
    // 同期に失敗しているため、stateは最初の問い合わせの判定（未購入）のままのはず
    XCTAssertEqual(sut.state, .notPurchased)
  }
}
