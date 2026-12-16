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

  private var TableViewCellHeight: CGFloat = 60.0


  // MARK: - Enums

  enum InAppPurchaseViewCell: Int, CaseIterable {
    case adRemovalTableViewCell
    case restorePurchasesTableViewCell

    var identifier: String {
      switch self {
      case .adRemovalTableViewCell:
        return "AdRemovalTableViewCell"
      case .restorePurchasesTableViewCell:
        return "RestorePurchasesTableViewCell"
      }
    }
  }


  // MARK: - LifeCycle

  override func viewDidLoad() {

    super.viewDidLoad()

    inAppPurchaseView.tableView.delegate = self
    inAppPurchaseView.tableView.dataSource = self
    inAppPurchaseView.tableView.alwaysBounceVertical = false
    inAppPurchaseView.tableView.rowHeight = UITableView.automaticDimension
  }

  override func loadView() {

    super.loadView()
    view = inAppPurchaseView
  }
}


// MARK: - UITableViewDelegate,UITableViewDataSource

extension InAppPurchaseViewController: UITableViewDelegate, UITableViewDataSource {

  // セル数の設定
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {

    return InAppPurchaseViewCell.allCases.count
  }

  // 各セルの内容の設定
  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {

    guard let cellType = InAppPurchaseViewCell(rawValue: indexPath.row) else {
      return UITableViewCell()
    }
    // セルを生成（キャスト前）
    let preCastCell = tableView.dequeueReusableCell(withIdentifier: cellType.identifier, for: indexPath)

    // セルの種類によって処理の分岐
    switch cellType {
    case .adRemovalTableViewCell:
      let cell = preCastCell as! AdRemovalTableViewCell
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      cell.delegate = self
      return cell

    case .restorePurchasesTableViewCell:
      let cell = preCastCell as! RestorePurchasesTableViewCell
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      cell.delegate = self
      return cell
    }
  }

  // セルの高さの推定値の設定
  func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {

    return TableViewCellHeight
  }
  // セルの高さを設定
  func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {

    return TableViewCellHeight
  }
}


// MARK: - AdRemovalTableViewCellDelegate

extension InAppPurchaseViewController: AdRemovalTableViewCellDelegate {

  func purchaseButtonAction() {

    // TODO: 後で広告非表示（買い切り）の購入処理を追加する
  }
}


// MARK: - RestorePurchasesTableViewCellDelegate

extension InAppPurchaseViewController: RestorePurchasesTableViewCellDelegate {

  func restoreButtonAction() {

    // TODO: 後で購入の復元処理を追加する
  }
}
