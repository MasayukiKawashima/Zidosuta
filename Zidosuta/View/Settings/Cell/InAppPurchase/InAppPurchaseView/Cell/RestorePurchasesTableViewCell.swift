//
//  RestorePurchasesTableViewCell.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/16.
//

// MARK: - RestorePurchasesTableViewCellDelegate

@MainActor
protocol RestorePurchasesTableViewCellDelegate: AnyObject {

  func restoreButtonAction()
}

import UIKit

class RestorePurchasesTableViewCell: UITableViewCell {


  // MARK: - Properties

  @IBOutlet weak var shadowLayerView: ShadowLayerView!
  @IBOutlet weak var mainBackgroundView: MainBackgroundView!
  @IBOutlet weak var titleLabel: UILabel!
  @IBOutlet weak var restoreButton: UIButton! {
    didSet {
      restoreButton.tintColor = .darkGray
    }
  }

  weak var delegate: RestorePurchasesTableViewCellDelegate?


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

  @IBAction func restoreButtonAction(_ sender: Any) {
    delegate?.restoreButtonAction()
  }
}
