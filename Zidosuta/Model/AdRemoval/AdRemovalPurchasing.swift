//
//  AdRemovalPurchasing.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation

@MainActor
protocol AdRemovalPurchasing: AdRemovalStateProviding {
  func displayPrice() async throws -> String?
  func purchase() async throws -> PurchaseOutcome
  func restore() async throws
}
