//
//  AdTableViewCell.swift
//  Zidosuta
//
//  Created by 川島真之 on 2023/05/28.
//

import UIKit
import GoogleMobileAds

class AdTableViewCell: UITableViewCell {


  // MARK: - Properties

  @IBOutlet weak var bannerContainerView: UIView!
  @IBOutlet weak var placeholderView: UIView!
  @IBOutlet weak var placeholderLogo: UIImageView!

  private weak var addedBannerView: UIView?
  
  /// バナーを設定済みか。同じセルでバナーを作り直さないために使う
  var hasBanner: Bool {
    addedBannerView != nil
    }


  // MARK: - LifeCycle

  override func awakeFromNib() {

    super.awakeFromNib()
    // Initialization code
  }

  override func setSelected(_ selected: Bool, animated: Bool) {

    super.setSelected(selected, animated: animated)

    // Configure the view for the selected state
  }

  // MARK: - Methods

  /// バナーを placeholderView の手前に重ねる。入れ替え時も placeholderView は残す
  func setBanner(_ banner: UIView) {

    addedBannerView?.removeFromSuperview()
    banner.translatesAutoresizingMaskIntoConstraints = false
    // placeholderView より後に追加するので、バナーが手前に重なる（この重ね順が前提）
    bannerContainerView.addSubview(banner)
    NSLayoutConstraint.activate([
      banner.topAnchor.constraint(equalTo: bannerContainerView.topAnchor),
      banner.bottomAnchor.constraint(equalTo: bannerContainerView.bottomAnchor),
      banner.leadingAnchor.constraint(equalTo: bannerContainerView.leadingAnchor),
      banner.trailingAnchor.constraint(equalTo: bannerContainerView.trailingAnchor)
    ])
    addedBannerView = banner
  }
}
