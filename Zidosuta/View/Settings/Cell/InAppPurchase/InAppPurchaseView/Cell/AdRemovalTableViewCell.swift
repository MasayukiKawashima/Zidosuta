//
//  AdRemovalTableViewCell.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/16.
//

// MARK: - AdRemovalTableViewCellDelegate

@MainActor
protocol AdRemovalTableViewCellDelegate: AnyObject {

  func purchaseButtonAction()
}

import UIKit

class AdRemovalTableViewCell: UITableViewCell {


  // MARK: - Properties

  @IBOutlet weak var shadowLayerView: ShadowLayerView!
  @IBOutlet weak var mainBackgroundView: MainBackgroundView!
  @IBOutlet weak var titleLabel: UILabel!
  @IBOutlet weak var statusLabel: UILabel!
  @IBOutlet weak var purchaseButton: UIButton! {
    didSet {
      purchaseButton.tintColor = .darkGray
    }
  }

  weak var delegate: AdRemovalTableViewCellDelegate?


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

  @IBAction func purchaseButtonAction(_ sender: Any) {
    delegate?.purchaseButtonAction()
  }
}
