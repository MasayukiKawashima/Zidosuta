//
//  StoreKitClient.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/14.
//

import StoreKit


struct StoreKitClient: StoreKitClientProtocol {
  
  // 商品が購入済みかを問い合わせて、結果を検証して最終的に購入済みかどうかを返す
  func isEntitled(to productID: String) async -> Bool {
    for await result in Transaction.currentEntitlements {
      if case .verified(let transaction) = result,
         transaction.productID == productID,
         transaction.revocationDate == nil {
        return true
      }
    }
    return false
  }
  
  /// 広告非表示の商品について、取引の変化を「今その商品を持っているか（Bool）」に変えて流すストリームを返す。
  /// - 返すのは値そのものではなく、これから届く値の受け取り口（AsyncStream）。
  ///   値は、ここで起動する Task が、取引の変化（承認待ちの成立・返金・別の端末での購入・前回 finish し損ねた取引）を
  ///   受け取るたびに yield で送る。
  /// - アプリ内の purchase() で成立した購入は Transaction.updates に流れないので、ここには届かない。
  /// - 受け取る側（AdRemovalManager）が読むのをやめると、onTermination で Task も止まる。
  func entitlementUpdates(for productID: String) -> AsyncStream<Bool> {
    // build クロージャ({ continuation in ~~ })の部分：ストリームを作るときに1回だけ実行される。
    // ここでは値を送る Task を起動し、後始末を設定するだけで、値の加工はしない
    AsyncStream { continuation in
      // 値を送る側の Task。ストリームとは別に独立して動き、
      // Transaction.updates が終わらないので、アプリが動いている間ずっと次の取引を待ち続ける
      let task = Task {
        // 取引が届くたびに、このループの中身が1回実行される
        for await result in Transaction.updates {
          // 署名を検証できなかった取引は購入として扱わない（提供しないので finish もしない）
          guard case .verified(let transaction) = result else { continue }
          
          if transaction.productID == productID {
            // 広告非表示の商品：今持っているかを受け取り側に送る（これがこのアプリでの「提供」）。
            // 返金・取り消しされていれば revocationDate に値が入るので false（未購入）、なければ true（購入済み）。
            // 返金は新しい取引ではなく、もとの取引が revocationDate 付きで届く
            continuation.yield(transaction.revocationDate == nil)
          }
          
          // 提供を終えたことを StoreKit に伝える。finish しないと、起動のたびに同じ取引が届き続ける。
          // 広告非表示以外の商品は、このアプリで提供するものがないので、受け取ったことだけ伝える。
          // 届いた取引が finish 済みかは区別できないが、finish 済みなら何も起きないので、すべて finish する。
          // NOTE: 取引を処理するのはこのループだけという前提。提供に手順が必要な商品を追加したときは見直す
          await transaction.finish()
        }
      }
      // ストリームが終わったら（受け取る側が読むのをやめたら）、値を送る Task も止める
      continuation.onTermination = { _ in task.cancel() }
    }
  }
  
  // アプリ内に表示する価格を取得する
  func displayPrice(of productID: String) async throws -> String? {
    try await Product.products(for: [productID]).first?.displayPrice
  }
  
  // 購入処理
  func purchase(_ productID: String) async throws -> PurchaseOutcome {
    // ProductIDを確認
    guard let product = try await Product.products(for: [productID]).first else {
      throw StoreKitClientError.productNotFound
    }
    // 購入実行
    switch try await product.purchase() {
    case .success(let verification):
      guard case .verified(let transaction) = verification else {
        // .unverifiedだった場合に投げられる
        // 署名の改ざん、不正な証明書など
        throw StoreKitClientError.unverified
      }
      await transaction.finish()
      // 成立した直後の取引が返金・取り消しされていることはほぼありえないが、念のために確認する
      return transaction.revocationDate == nil ? .purchased : .cancelled
    case .pending:
      return .pending
    case .userCancelled:
      return .cancelled
      // 将来的にProduct.PurchaseResultのケースが追加された時のために @unknown をつける
    @unknown default:
      return .cancelled
    }
  }
  
  // 端末内の購入記録を手動で同期（AppStoreのサーバーの記録と同期）
  func sync() async throws {
    do {
      try await AppStore.sync()
    } catch StoreKitError.userCancelled {
      // 画面側が StoreKit を import せずにキャンセルを区別できるよう、独自のエラーに変換する
      throw StoreKitClientError.cancelled
    }
  }
}
