//
//  AdDisplayPolicyTests.swift
//  ZidosutaTests
//
//  Created by 川島真之 on 2026/12/15.
//

import XCTest
@testable import Zidosuta

class AdDisplayPolicyTests: XCTestCase {

  // MARK: - TestCases（showsAd）

  // 未購入のときは広告を表示することをテスト
  func testShowsAdWhenNotPurchased() {
    // 未購入ならshowsAdはTrue（広告を表示すべき）を返すことをテスト
    XCTAssertTrue(AdDisplayPolicy.showsAd(for: .notPurchased))
  }

  // 購入済みのときは広告を表示しないことをテスト
  func testDoesNotShowAdWhenPurchased() {
    // 購入済みならshowsAdはfalse(広告を表示しない）を返すことをテスト
    XCTAssertFalse(AdDisplayPolicy.showsAd(for: .purchased))
  }

  // 判定前（unknown）は広告を表示しないことをテスト
  func testDoesNotShowAdWhenUnknown() {
    // 判定前ならfalseを返すことをテスト
    XCTAssertFalse(AdDisplayPolicy.showsAd(for: .unknown))
  }

  // MARK: - TestCases（updatedShowsAd）

  // 判定前（unknown）は、広告ありの表示を変えないことをテスト
  func testUpdatedShowsAdKeepsShowingWhenUnknown() {
    // 判定前ならnil（現在の広告ありの状態を維持する）を返すことをテスト
    XCTAssertNil(AdDisplayPolicy.updatedShowsAd(current: true, state: .unknown))
  }

  // 判定前（unknown）は、広告なしの表示を変えないことをテスト
  func testUpdatedShowsAdKeepsHiddenWhenUnknown() {
    // 判定前ならnil（現在の広告なしの状態を維持する）を返すことをテスト
    XCTAssertNil(AdDisplayPolicy.updatedShowsAd(current: false, state: .unknown))
  }

  // 広告ありの表示中に購入済みになったら、広告なしに切り替えることをテスト
  func testUpdatedShowsAdHidesWhenPurchased() {
    // 表示中に購入済みになったらfalse（広告を表示すべきでない）を返すことをテスト
    XCTAssertEqual(AdDisplayPolicy.updatedShowsAd(current: true, state: .purchased), false)
  }

  // 広告なしの表示中に購入済みのままなら、変えないことをテスト
  func testUpdatedShowsAdKeepsHiddenWhenPurchased() {
    // 非表示中に購入済みだった場合、nil（現在の非表示の状態を維持する）を返すことをテスト
    XCTAssertNil(AdDisplayPolicy.updatedShowsAd(current: false, state: .purchased))
  }

  // 広告ありの表示中に未購入のままなら、変えないことをテスト
  func testUpdatedShowsAdKeepsShowingWhenNotPurchased() {
    // 表示中に広告が未購入だった場合に、nil（現在の表示状態を維持する）を返すことをテスト
    XCTAssertNil(AdDisplayPolicy.updatedShowsAd(current: true, state: .notPurchased))
  }

  // 広告なしの表示中に未購入と分かったら、広告ありに切り替えることをテスト（返金・タイムアウト後の判定）
  func testUpdatedShowsAdShowsWhenNotPurchased() {
    // 非表示中に実は未購入だった場合に、true（広告を表示すべき）を返すことをテスト
    XCTAssertEqual(AdDisplayPolicy.updatedShowsAd(current: false, state: .notPurchased), true)
  }
}
