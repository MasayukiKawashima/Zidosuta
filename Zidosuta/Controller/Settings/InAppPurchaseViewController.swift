//
//  InAppPurchaseViewController.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/16.
//

import UIKit

class InAppPurchaseViewController: UIViewController {


  // MARK: - Properties

  private var inAppPurchaseView = InAppPurchaseView()

  override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
    return .portrait
  }
  override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation {
    .portrait
  }


  // MARK: - LifeCycle

  override func loadView() {

    super.loadView()
    view = inAppPurchaseView
  }
}
