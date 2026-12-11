//
//  AdMobBannerProviding.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/11.
//

import UIKit

/// AdMob のバナーを作るプロトコル。画面（TopViewController）が使う
@MainActor
protocol AdMobBannerProviding: AnyObject {

  /// バナーを作って読み込みを始める。広告ユニットIDがなければ nil
  /// - Note: 返すビューの背景は透明。呼び出し側はプレースホルダーより手前（後から addSubview）に置く
  func makeBannerView(for placement: AdPlacement,
                      width: CGFloat,
                      rootViewController: UIViewController) -> UIView?
}
