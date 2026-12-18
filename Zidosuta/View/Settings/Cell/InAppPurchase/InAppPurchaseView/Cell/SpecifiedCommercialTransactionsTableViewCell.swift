//
//  SpecifiedCommercialTransactionsTableViewCell.swift
//  Zidosuta
//
//  Created by 川島真之 on 2026/12/18.
//

// MARK: - SpecifiedCommercialTransactionsTableViewCellDelegate

@MainActor
protocol SpecifiedCommercialTransactionsTableViewCellDelegate: AnyObject {

  func specifiedCommercialTransactionsTransitionButtonAction()
}

import UIKit

class SpecifiedCommercialTransactionsTableViewCell: UITableViewCell {


  // MARK: - Properties

  @IBOutlet weak var shadowLayerView: ShadowLayerView!
  @IBOutlet weak var mainBackgroundView: MainBackgroundView!
  @IBOutlet weak var titleLabel: UILabel!
  @IBOutlet weak var transitionButton: UIButton!

  weak var delegate: SpecifiedCommercialTransactionsTableViewCellDelegate?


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
    delegate?.specifiedCommercialTransactionsTransitionButtonAction()
  }
}
