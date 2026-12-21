//
//  AdMobSDKStarting.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/11.
//

import Foundation

/// AdMob SDK の初期化を求めるプロトコル。
/// 購入状態に応じて SDK を初期化する側（AdRemovalManager）が使う。UIKit・GoogleMobileAds には依存しない
@MainActor
protocol AdMobSDKStarting: AnyObject {

  /// AdMob SDK を初期化する。2回目以降は何もしない
  func startIfNeeded()
}
