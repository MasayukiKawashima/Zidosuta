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
    case specifiedCommercialTransactionsTableViewCell

    var sectionNumber: Int {
      switch self {
      case .adRemovalTableViewCell, .restorePurchasesTableViewCell:
        return 0
      case .specifiedCommercialTransactionsTableViewCell:
        return 1
      }
    }

    var identifier: String {
      switch self {
      case .adRemovalTableViewCell:
        return "AdRemovalTableViewCell"
      case .restorePurchasesTableViewCell:
        return "RestorePurchasesTableViewCell"
      case .specifiedCommercialTransactionsTableViewCell:
        return "SpecifiedCommercialTransactionsTableViewCell"
      }
    }

    // セクションの数を返すプロパティ
    static var numberOfSections: Int {

      return Set(InAppPurchaseViewCell.allCases.map {$0.sectionNumber}).count
    }

    // セクションごとのケースを返すメソッド
    static func cases(forSection section: Int) -> [InAppPurchaseViewCell] {

      return InAppPurchaseViewCell.allCases.filter {$0.sectionNumber == section}
    }
  }


  // MARK: - LifeCycle

  override func viewWillAppear(_ animated: Bool) {

    super.viewWillAppear(animated)

    // 購入状態の変化は通知されないので、表示のたびに読み直す
    inAppPurchaseView.tableView.reloadData()
    // 前回の表示で価格の取得に失敗していた場合の再取得も兼ねる
    loadAdRemovalPrice()
  }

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

  // セクション数の設定
  func numberOfSections(in tableView: UITableView) -> Int {

    return InAppPurchaseViewCell.numberOfSections
  }

  // セル数の設定
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {

    return InAppPurchaseViewCell.cases(forSection: section).count
  }

  // 各セルの内容の設定
  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {

    // 現在設定しているセクションのセルを取得
    let sectionCells = InAppPurchaseViewCell.cases(forSection: indexPath.section)
    // 現在設定している行に対応するセルを取得
    let cellType = sectionCells[indexPath.row]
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

    case .specifiedCommercialTransactionsTableViewCell:
      let cell = preCastCell as! SpecifiedCommercialTransactionsTableViewCell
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

  // 説明文のフッターを表示（セクション0だけ）
  func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {

    // 特定商取引法に基づく表記のセクションには説明文を出さない
    if section == 0 {
      return setUpDescriptionFooterView()
    }
    return nil
  }

  // フッターの高さを設定
  func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {

    // セクション0は説明文に合わせて可変、セクション1には余分な余白を作らない
    if section == 0 {
      return UITableView.automaticDimension
    }
    return 0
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
      // 説明文と、その下の行（特定商取引法に基づく表記）の間に余白を作る
      textView.bottomAnchor.constraint(equalTo: footerView.bottomAnchor, constant: -16)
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


// MARK: - SpecifiedCommercialTransactionsTableViewCellDelegate

extension InAppPurchaseViewController: SpecifiedCommercialTransactionsTableViewCellDelegate {

  func specifiedCommercialTransactionsTransitionButtonAction() {

    let storyBoard = UIStoryboard(name: "Settings", bundle: nil)
    guard let termsDisplayViewController = storyBoard.instantiateViewController(withIdentifier: "TermsDisplay") as? TermsDisplayViewController else { return }
    termsDisplayViewController.termsType = .specifiedCommercialTransactions
    navigationController?.pushViewController(termsDisplayViewController, animated: true)
  }
}
