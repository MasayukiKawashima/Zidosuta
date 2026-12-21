//
//  SettingsView.swift
//  Zidosuta
//
//  Created by 川島真之 on 2023/06/09.
//

import UIKit

class SettingsView: UIView, NibLoadable {


  // MARK: - Properties

  private let cellIdentifiers = ["NotificationTableViewCell", "DeleteDataTableViewCell", "TermsOfUseTableViewCell", "PrivacyPolicyTableViewCell", "ContactTableViewCell", "UpdatesTableViewCell", "InAppPurchaseTableViewCell"]

  // 行が画面に収まらない端末でのコピーライトのフッターの高さ（これ以上は縮めない）
  private let minimumCopyrightFooterHeight: CGFloat = 50

  @IBOutlet weak var tableView: UITableView! {
    didSet {
      setUpTableView()
    }
  }

  @IBOutlet weak var copyrightView: UIView!

  @IBOutlet weak var versionLabel: UILabel! {
    didSet {
      versionLabel.textColor = .darkGray
    }
  }

  @IBOutlet weak var copyrightLabel: UILabel! {
    didSet {
      copyrightLabel.textColor = .darkGray
    }
  }


  // MARK: - LifeCycle

  override init(frame: CGRect) {

    super.init(frame: frame)
    nibInit()

    versionLabel.text = AppInfoString.makeAppVersionText()
    copyrightLabel.text = AppInfoString.makeCopyrightText()
  }

  required init?(coder aDecoder: NSCoder) {

    super.init(coder: aDecoder)
    nibInit()

  }

  override func layoutSubviews() {

    super.layoutSubviews()
    // tableView の大きさが確定するのは layoutSubviews 以降のため、このタイミングで高さを調整する
    adjustCopyrightFooterHeight()
  }


  // MARK: - Methods

  private func setUpTableView() {

    for identifier in cellIdentifiers {
      let nib = UINib(nibName: identifier, bundle: nil)
      tableView.register(nib, forCellReuseIdentifier: identifier)
    }

    tableView.autoresizingMask = [.flexibleHeight, .flexibleWidth]

    tableView.separatorStyle = .none
    tableView.backgroundColor = .systemGray6
    tableView.contentInset = UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)
  }

  // コピーライトを画面の下端に固定すると、小さい端末では行の表示領域がその分狭くなってしまう。
  // それを避けるためコピーライトは TableView の中（tableFooterView）に置いているが、
  // そのままだと最後の行の直後に表示され、画面の下部が空いてしまう。
  // そこで余っている空きの分だけフッターを縦に伸ばし、フッター下端に置いた文字を画面の最下部に見せる。
  // 行が画面に収まらない端末ではフッターを最小の高さにして、行と一緒にスクロールさせる。
  private func adjustCopyrightFooterHeight() {

    guard let footerView = tableView.tableFooterView else { return }

    // 見えている高さは tableView のサイズに依存するため、計算前に親ビューのレイアウトを確定させる
    tableView.superview?.layoutIfNeeded()

    // bounds の高さから上下の inset を除いた、実際に見えている領域の高さ
    let visibleHeight = tableView.bounds.height - tableView.adjustedContentInset.top - tableView.adjustedContentInset.bottom
    // フッターは一番下にあるので、その frame.minY がフッターより上の内容（行など）の高さにあたる
    let contentAboveFooterHeight = footerView.frame.minY
    // 空きがあればその分フッターを伸ばし、空きが無ければ最小の高さにする
    let fittedHeight = visibleHeight - contentAboveFooterHeight
    // わずかでも余ると収まる端末でスクロールできてしまうため、小数点以下は切り捨てる
    let newHeight = max(floor(fittedHeight), minimumCopyrightFooterHeight)

    // 高さが同じなのに設定し直すと layoutSubviews が繰り返し呼ばれてしまうため、変わったときだけ更新する
    guard footerView.frame.height != newHeight else { return }
    footerView.frame.size.height = newHeight
    // frame を変えるだけでは tableView に反映されないため、tableFooterView に入れ直して高さを確定させる
    tableView.tableFooterView = footerView
  }
}
