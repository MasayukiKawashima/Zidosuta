//
//  InAppPurchaseString.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/16.
//

import Foundation

enum InAppPurchaseString {

  static let okActionTitle = "OK"

  enum AdRemoval {

    static let pricePlaceholder = "¥ ---"
    static let purchasedStatus = "購入済み"
    static let footerText = """
    広告非表示を購入すると、アプリ内の広告が表示されなくなります。
    お支払いは一度だけで、月額料金などはかかりません。
    以前に購入された方は、「購入の復元」から広告を非表示にできます。
    """
  }

  enum PurchasePending {

    static let message = "購入の承認待ちです。\n承認されると、広告が表示されなくなります。"
  }

  enum PurchaseFailed {

    static let message = "購入できませんでした。\n通信状況を確認して、もう一度お試しください。"
  }

  enum RestoreCompleted {

    static let message = "購入を復元しました。\n広告が表示されなくなります。"
  }

  enum NothingToRestore {

    static let message = "復元できる購入が見つかりませんでした。\n購入時と同じApple Accountでサインインしているかご確認ください。"
  }

  enum RestoreFailed {

    static let message = "購入を復元できませんでした。\n通信状況を確認して、もう一度お試しください。"
  }
}
