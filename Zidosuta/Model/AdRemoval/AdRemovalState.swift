//
//  AdRemovalState.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation

enum AdRemovalState: Equatable, Sendable {
  // 判定がまだ出ていない（起動直後・タイムアウト後）
  case unknown
  // 購入済み
  case purchased
  /// 未購入（返金済みを含む）
  case notPurchased
}
