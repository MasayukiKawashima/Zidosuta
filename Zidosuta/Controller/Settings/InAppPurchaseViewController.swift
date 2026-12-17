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

  // 広告非表示の購入状態・価格・購入・復元を利用するために保持
  private var adRemoval: AdRemovalPurchasing = AdRemovalManager.shared
  // App Storeから取得した価格。取得できていない間はnil
  private var adRemovalPrice: String?
  // 購入・復元の処理中かどうか。二重タップの防止用。
  private var isProcessing = false

  private var isAdRemovalPurchased: Bool {
    return adRemoval.state == .purchased
  }

  // 購入済み、価格を取得できていない、処理中のいずれかなら購入できない
  private var isPurchaseEnabled: Bool {
    return !isAdRemovalPurchased && adRemovalPrice != nil && !isProcessing
  }

  // 広告非表示セルのstatusLabelに表示する文字
  private var adRemovalStatusText: String {
    if isAdRemovalPurchased {
      return InAppPurchaseString.AdRemoval.purchasedStatus
    }
    return adRemovalPrice ?? InAppPurchaseString.AdRemoval.pricePlaceholder
  }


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

  override func viewWillAppear(_ animated: Bool) {

    super.viewWillAppear(animated)

    // 購入状態の変化は通知されないので、表示のたびに読み直す
    inAppPurchaseView.tableView.reloadData()
    // 前回の表示で価格の取得に失敗していた場合の再取得も兼ねる
    loadAdRemovalPrice()
  }


  // MARK: - LifeCycle

  override func viewDidLoad() {

    super.viewDidLoad()

    inAppPurchaseView.tableView.delegate = self
    inAppPurchaseView.tableView.dataSource = self
    inAppPurchaseView.tableView.alwaysBounceVertical = false
    inAppPurchaseView.tableView.rowHeight = UITableView.automaticDimension
    inAppPurchaseView.tableView.estimatedSectionFooterHeight = 80
    inAppPurchaseView.tableView.sectionFooterHeight = UITableView.automaticDimension
  }

  override func loadView() {

    super.loadView()
    view = inAppPurchaseView
  }


  // MARK: - Methods

  // 広告非表示の価格をApp Storeから取得して表示する
  private func loadAdRemovalPrice() {

    guard adRemovalPrice == nil else { return }

    Task {
      // 取得できなければ、価格は仮の表示のまま、購入ボタンは押せないままにする
      guard let price = try? await adRemoval.displayPrice() else { return }
      adRemovalPrice = price
      inAppPurchaseView.tableView.reloadData()
    }
  }

  // 処理中かどうかを切り替えて、ボタンの状態と購入状態の表示を更新する
  private func setProcessing(_ isProcessing: Bool) {

    self.isProcessing = isProcessing
    inAppPurchaseView.tableView.reloadData()
  }

  // 購入・復元の結果を伝えるアラート
  private func showResultAlert(message: String) {

    // 処理中に前の画面へ戻っていた場合は、アラートを出せないので何もしない
    guard view.window != nil else { return }

    let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)

    let okAction = UIAlertAction(title: InAppPurchaseString.okActionTitle, style: .default)
    alert.addAction(okAction)

    self.present(alert, animated: true)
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
      cell.statusLabel.text = adRemovalStatusText
      cell.purchaseButton.isEnabled = isPurchaseEnabled
      return cell

    case .restorePurchasesTableViewCell:
      let cell = preCastCell as! RestorePurchasesTableViewCell
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      cell.delegate = self
      cell.restoreButton.isEnabled = !isProcessing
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

  // 説明文のフッターを表示
  func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {

    return setUpDescriptionFooterView()
  }

  // アプリ内購入の説明文を表示するフッターを作成
  private func setUpDescriptionFooterView() -> UIView {

    let footerView = UIView()
    let textView = UITextView()

    textView.translatesAutoresizingMaskIntoConstraints = false
    textView.text = InAppPurchaseString.AdRemoval.footerText
    textView.textColor = .darkGray
    textView.backgroundColor = .clear
    textView.isScrollEnabled = false
    textView.isEditable = false
    textView.isSelectable = false
    textView.textContainer.lineBreakMode = .byCharWrapping
    footerView.addSubview(textView)

    NSLayoutConstraint.activate([
      textView.leadingAnchor.constraint(equalTo: footerView.leadingAnchor, constant: 16),
      textView.trailingAnchor.constraint(equalTo: footerView.trailingAnchor, constant: -16),
      textView.topAnchor.constraint(equalTo: footerView.topAnchor),
      textView.bottomAnchor.constraint(equalTo: footerView.bottomAnchor)
    ])
    return footerView
  }
}


// MARK: - AdRemovalTableViewCellDelegate

extension InAppPurchaseViewController: AdRemovalTableViewCellDelegate {

  func purchaseButtonAction() {

    guard isPurchaseEnabled else {
      // 画面の表示中に承認待ちの購入が成立していた場合など。表示を最新の状態に合わせる
      inAppPurchaseView.tableView.reloadData()
      return
    }

    // 処理中フラグを立てて、二つのセルのボタンを押せないようにする
    setProcessing(true)

    Task {
      // アラートに表示する文言。nilなら何も表示しない
      var message: String?

      do {
        switch try await adRemoval.purchase() {
        case .purchased:
          // 完了はiOSが表示し、セルも「購入済み」に変わるので、アラートは出さない
          break
        case .pending:
          message = InAppPurchaseString.PurchasePending.message
        case .cancelled:
          break
        }
      } catch {
        message = InAppPurchaseString.PurchaseFailed.message
      }

      setProcessing(false)
      if let message {
        showResultAlert(message: message)
      }
    }
  }
}


// MARK: - RestorePurchasesTableViewCellDelegate

extension InAppPurchaseViewController: RestorePurchasesTableViewCellDelegate {

  func restoreButtonAction() {

    guard !isProcessing else { return }

    setProcessing(true)

    Task {
      var message: String?

      do {
        try await adRemoval.restore()
        if isAdRemovalPurchased {
          message = InAppPurchaseString.RestoreCompleted.message
        } else {
          message = InAppPurchaseString.NothingToRestore.message
        }
      } catch StoreKitClientError.cancelled {
        // ユーザーが自分で取りやめたので、何も表示しない
      } catch {
        message = InAppPurchaseString.RestoreFailed.message
      }

      setProcessing(false)
      if let message {
        showResultAlert(message: message)
      }
    }
  }
}
