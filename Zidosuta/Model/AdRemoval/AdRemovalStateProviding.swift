//
//  AdRemovalStateProviding.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/15.
//

import Foundation

@MainActor
protocol AdRemovalStateProviding: AnyObject {
  var state: AdRemovalState { get }
}
