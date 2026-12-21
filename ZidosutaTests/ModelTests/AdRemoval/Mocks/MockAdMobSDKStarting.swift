//
//  MockAdMobSDKStarting.swift
//  ZidosutaTests
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation
@testable import Zidosuta

/// AdMobSDKStarting のモック。startIfNeeded の呼ばれた回数を数える
@MainActor
final class MockAdMobSDKStarting: AdMobSDKStarting {

  private(set) var startCallCount = 0

  func startIfNeeded() {
    startCallCount += 1
  }
}
