//
//  SceneDelegate.swift
//  Zidosuta
//
//  Created by 川島真之 on 2023/05/16.
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {


  // MARK: - Properties

  var window: UIWindow?
  /// 起動時に購入状態の判定を待つ上限（秒）。
  /// 実機の測定では最長0.033秒だったが、判定が遅れる場合に備えて余裕を持たせている
  private static let purchaseStateDeterminationTimeout: TimeInterval = 0.8


  // MARK: - LifeCycle

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {

    guard let windowScene = (scene as? UIWindowScene) else { return }
    let window = UIWindow(windowScene: windowScene)
    self.window = window

    // 判定を待つ間は、起動画面と同じ見た目の画面を仮のルートにする
    window.rootViewController = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()
    window.makeKeyAndVisible()

    // 通知から起動したかどうかを確認
    let isLaunchedFromNotification = connectionOptions.notificationResponse != nil

    Task {
      // 購入状態の判定が出るか、時間切れになるまで待つ
      await AdRemovalManager.shared.waitForInitialDetermination(timeout: Self.purchaseStateDeterminationTimeout)

      // 本来の画面に差し替える。切り替わりが唐突に見えないようにフェードでつなぐ
      let rootViewController = makeRootViewController()
      UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
        // 差し替えに伴うレイアウトの変化まで動いて見えないよう、フェード以外のアニメーションは止める
        UIView.performWithoutAnimation {
          window.rootViewController = rootViewController
        }
      }

      // Top画面への遷移はルートがTabBarControllerである必要があるので、差し替えた後に行う
      if isLaunchedFromNotification {
        DispatchQueue.main.async {
          LocalNotificationManager.shared.navigateToTopScreen()
        }
      }
    }
  }

  func sceneDidDisconnect(_ scene: UIScene) {
    // Called as the scene is being released by the system.
    // This occurs shortly after the scene enters the background, or when its session is discarded.
    // Release any resources associated with this scene that can be re-created the next time the scene connects.
    // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
  }

  func sceneDidBecomeActive(_ scene: UIScene) {
    // Called when the scene has moved from an inactive state to an active state.
    // Use this method to restart any tasks that were paused (or not yet started) when the scene was inactive.
  }

  func sceneWillResignActive(_ scene: UIScene) {
    // Called when the scene will move from an active state to an inactive state.
    // This may occur due to temporary interruptions (ex. an incoming phone call).
  }

  func sceneWillEnterForeground(_ scene: UIScene) {
    // Called as the scene transitions from the background to the foreground.
    // Use this method to undo the changes made on entering the background.
  }

  func sceneDidEnterBackground(_ scene: UIScene) {
    // Called as the scene transitions from the foreground to the background.
    // Use this method to save data, release shared resources, and store enough scene-specific state information
    // to restore the scene back to its current state.
  }


  // MARK: - Methods

  // 初回起動かどうかで最初に表示する画面を分岐させるメソッド
  private func makeRootViewController() -> UIViewController {

    // UserDefaultsで初回起動判定
    let isFirstLaunch = !UserDefaults.standard.bool(forKey: "didCompleteFirstLaunch")

    if isFirstLaunch {
      // 初回起動時：オンボード画面を表示
      return UIHostingController(rootView: OnboardingView())
    }
    // 2回目以降：メインコンテンツを表示
    return UIStoryboard(name: "Tab", bundle: nil).instantiateViewController(withIdentifier: "TabBarController")
  }
}
