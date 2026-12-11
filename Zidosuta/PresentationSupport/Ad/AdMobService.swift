//
//  AdMobService.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/11.
//

import UIKit
import GoogleMobileAds

/// AdMob SDK を包むクラス。SDK の初期化とバナーの生成・読み込みを行う。
/// 広告を出すかどうかの判断（ビジネスロジック）は持たず、広告をどう出すかだけを扱う
@MainActor
final class AdMobService: AdMobSDKStarting, AdMobBannerProviding {


  // MARK: - Properties

  static let shared = AdMobService()

  /// Info.plist の AdUnitIDs（値は xcconfig から入る）
  private let adUnitIDs: [String: String]
  /// SDK を初期化済みか
  private(set) var isStarted = false


  // MARK: - Init
  private init() {

    adUnitIDs = Bundle.main.object(forInfoDictionaryKey: "AdUnitIDs") as? [String: String] ?? [:]
  }


  // MARK: - AdMobSDKStarting

  func startIfNeeded() {

    guard !isStarted else { return }
    isStarted = true
    MobileAds.shared.start(completionHandler: nil)
  }


  // MARK: - AdMobBannerProviding

  func makeBannerView(for placement: AdPlacement,
                      width: CGFloat,
                      rootViewController: UIViewController) -> UIView? {

    guard let adUnitID = adUnitID(for: placement) else { return nil }

    // NOTE: GADLargeAnchoredAdaptiveBannerAdSizeWithWidthへの移行は保留中。広告のサイズが変更される可能性があるため。
    let banner = BannerView(adSize: currentOrientationAnchoredAdaptiveBanner(width: width))
    banner.adUnitID = adUnitID
    banner.rootViewController = rootViewController

    let container = AdMobBannerContainerView(banner: banner)
    banner.load(Request())
    return container
  }


  // MARK: - Methods

  /// 表示場所に対応する広告ユニットIDを返す（旧 TopViewController.fetchAdUnitID）
  func adUnitID(for placement: AdPlacement) -> String? {

    guard let adUnitID = adUnitIDs[placement.rawValue], !adUnitID.isEmpty else {
      return nil
    }
    return adUnitID
  }
}


// MARK: - AdMobBannerContainerView

/// バナー付きのコンテナ
/// 背景は透明のままにし、広告が届くまでは後ろのプレースホルダーが見えるようにする。
private final class AdMobBannerContainerView: UIView {

  init(banner: BannerView) {

    super.init(frame: .zero)
    backgroundColor = .clear
    banner.translatesAutoresizingMaskIntoConstraints = false
    addSubview(banner)
    NSLayoutConstraint.activate([
      banner.centerXAnchor.constraint(equalTo: centerXAnchor),
      banner.centerYAnchor.constraint(equalTo: centerYAnchor)
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }
}
