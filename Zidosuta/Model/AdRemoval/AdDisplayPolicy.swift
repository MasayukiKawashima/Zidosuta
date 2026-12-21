//
//  AdDisplayPolicy.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation

/// 購入状態から、広告を表示するかどうかを判断する
enum AdDisplayPolicy {

  /// Top画面を作るときに広告を表示するか。
  /// 表示すべきならtrue、すべきでないならfalseを返す
  /// 判定前（unknown）の場合は、広告を表示しない判断をする
  static func showsAd(for state: AdRemovalState) -> Bool {
    state == .notPurchased
  }

  /// 既存のTop画面がもう一度表示される直前（設定タブから戻ったときなど）に、表示を切り替えるべきかを返す。
  /// 例えば商品を購入後にTop画面に戻った場合に表示を切り替える必要が場合があるため、そのような可能性がある箇所でこのメソッドで判定を行う
  /// 切り替えるべきなら新しい値、そのままでよければ nil。
  /// unknown のときは判断材料がないので、今の表示を変えない
  static func updatedShowsAd(current: Bool, state: AdRemovalState) -> Bool? {
    guard state != .unknown else { return nil }
    let newValue = showsAd(for: state)
    return newValue == current ? nil : newValue
  }
}
