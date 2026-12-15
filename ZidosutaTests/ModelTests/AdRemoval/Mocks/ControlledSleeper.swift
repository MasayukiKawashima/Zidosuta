//
//  ControlledSleeper.swift
//  ZidosutaTests
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation

/// テストが fire() を呼ぶまで戻らない sleep。
/// AdRemovalManager の init の sleep に渡し、実時間を待たずにタイムアウトの順番を制御する。
///
/// - 受け取った秒数は使わない。いつ戻るかは、テストが fire() で決める。
/// - Task のキャンセルも見ない。キャンセルされたタイマーも fire() まで待ち続けるので、
///   テストの終わり（tearDown）で fire() を呼んで、残った待ちを戻しておく。
/// - sleep は AdRemovalManager のタイマーの Task から、テストの本体とは別に呼ばれるので、状態はロックで守る。
final class ControlledSleeper: @unchecked Sendable {

  // MARK: - Properties

  private let lock = NSLock()
  /// sleep が呼ばれて、fire() を待っている continuation
  private var continuations: [CheckedContinuation<Void, Never>] = []

  /// sleep が呼ばれて、合図を待っている数。
  /// テストでは、これが 1 になる（＝タイマーが動き出した）のを待ってから操作する
  var sleepingCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return continuations.count
  }

  /// AdRemovalManager の init の sleep に渡す
  var sleep: @Sendable (TimeInterval) async -> Void {
    { [self] _ in
      await withCheckedContinuation { continuation in
        lock.lock()
        continuations.append(continuation)
        lock.unlock()
      }
    }
  }

  // MARK: - Control

  /// 待っている sleep をすべて戻す（タイムアウトさせる）
  func fire() {
    lock.lock()
    let pending = continuations
    continuations.removeAll()
    lock.unlock()
    // ロックの外で再開する（再開した先の処理が、ロックを取りに来ても止まらないように）
    pending.forEach { $0.resume() }
  }
}
