//
//  InAppPurchaseTableViewCell.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/16.
//

// MARK: - InAppPurchaseTableViewCellDelegate

@MainActor
protocol InAppPurchaseTableViewCellDelegate: AnyObject {

  func inAppPurchaseTransitionButtonAction()
}

import UIKit

class InAppPurchaseTableViewCell: UITableViewCell {


  // MARK: - Properties

  @IBOutlet weak var shadowLayerView: ShadowLayerView!
  @IBOutlet weak var mainBackgroundView: MainBackgroundView!
  @IBOutlet weak var inAppPurchaseLabel: UILabel!
  @IBOutlet weak var transitionButton: UIButton! {
    didSet {
      transitionButton.tintColor = .darkGray
    }
  }

  weak var delegate: InAppPurchaseTableViewCellDelegate?


    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
      MainActor.assumeIsolated {
        contentView.backgroundColor = .systemGray6
      }
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }


  // MARK: - Methods

  @IBAction func transitionButtonAction(_ sender: Any) {
    delegate?.inAppPurchaseTransitionButtonAction()
  }
}
