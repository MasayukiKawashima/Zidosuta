//
//  TopViewController.swift
//  Zidosuta
//
//  Created by 川島真之 on 2023/05/23.
//

import UIKit
import PhotosUI
import RealmSwift

class TopViewController: UIViewController {


  // MARK: - Properties

  private var topView = TopView()

  private var navigationBarCover: UIView?
  private var viewCover: UIView?
  private var tabBarCover: UIView?

  var topDateManager = TopDateManager()

  private var documentDirectoryFileURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

  private let realm = try! Realm()

  private var notificationToken: NotificationToken?
  // 全データ削除後の更新処理のためプロパティ
  private var shouldReloadDataAfterDeletion: Bool = false
  // 初回レイアウトが完了しているかどうか
  // 全データ削除後のテーブルビューのリロードをするかどうかの分岐などで使用する
  private var isViewFirstLayoutFinished = false

  override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
    return .portrait
  }
  override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation {
    return .portrait
  }

  private var tabBarHeight: CGFloat {
    return tabBarController?.tabBar.frame.size.height ?? 49.0
  }
  private var navigationBarHeight: CGFloat {
    return self.navigationController?.navigationBar.frame.size.height ?? 44.0
  }
  private var statusBarHeight: CGFloat {
    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
       let statusBarFrame = windowScene.statusBarManager?.statusBarFrame {
      return statusBarFrame.height
    }
    return 0
  }

  // コンテンツ部分の高さ。画面の高さからナビバー・ステータスバー・タブバーを引いた高さ
  private var contentHeight: CGFloat {
    return view.frame.height - navigationBarHeight - statusBarHeight - tabBarHeight
  }
  // 各セルの高さ
  private var weightTableViewCellHeight: CGFloat = 70.0
  private var memoTableViewCellHeight: CGFloat = 47.0
  private var photoTableViewCellHeight: CGFloat {
     // 広告ありのときは、広告セルの分だけ写真セルを縮める
     let adHeight = shouldShowAd ? adTableViewCellHeight : 0
     // 広告なしのときは、写真セルの下に余白を空ける
     let bottomSpace = shouldShowAd ? 0 : photoBottomSpaceWithoutAd
     return contentHeight - weightTableViewCellHeight - memoTableViewCellHeight - adHeight - bottomSpace
   }
  private var adTableViewCellHeight: CGFloat = 53.0

  // 広告なしのときに写真セルの下に空ける余白
  private var photoBottomSpaceWithoutAd: CGFloat = 5
  // 行構成
  // numberOfRowsInSection・cellForRowAt・heightForRowAt・estimatedHeightForRowAt はすべてこれを見る
  private var tableViewRows: [TopPageCell] {
    if shouldShowAd {
      return [.weightTableViewCell, .memoTableViewCell, .photoTableViewCell, .adTableViewCell]
    }
    return [.weightTableViewCell, .memoTableViewCell, .photoTableViewCell]
  }

  private var adBannerProvider: AdMobBannerProviding = AdMobService.shared
  // 広告非表示の購入状態を読む
  private var adStateProvider: AdRemovalStateProviding = AdRemovalManager.shared
  // 広告を表示するかどうか
  private var shouldShowAd = true


  // MARK: - Enums

  // セル周り設定用の列挙体
  enum TopPageCell {
    case weightTableViewCell
    case memoTableViewCell
    case photoTableViewCell
    case adTableViewCell
  }

  // テキストフィールドのタグの意味を示す列挙体
  enum TopPageTextFieldType: Int {
    case weight = 3
    case memo = 4
  }


  // MARK: - LifeCycle

  override func viewDidLoad() {

    super.viewDidLoad()

    // tableViewの設定より前に、現在の購入状態から広告の有無を決める
    shouldShowAd = AdDisplayPolicy.showsAd(for: adStateProvider.state)

    topView.tableView.delegate = self
    topView.tableView.dataSource = self
    // キーボードの表示と非表示の監視
    NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)

    // スクロールできないようにする
    topView.tableView.isScrollEnabled = false
    // tableViewCellの高さの自動設定
    topView.tableView.estimatedRowHeight = UITableView.automaticDimension
    topView.tableView.rowHeight = UITableView.automaticDimension
    // セル間の区切り線を非表示
    topView.tableView.separatorStyle = .none

    setupRealmObserver()
  }

  // Realm内のDateDataの全データ削除後のTableViewのリロードを行うためのDateDataを監視のセットアップを行うメソッド
  private func setupRealmObserver() {

    let dateData = realm.objects(DateData.self)

    notificationToken = dateData.observe { changes in
      switch changes {
      case .update:
        // DateDataが空でありかつ、!self.shouldReloadDataAfterDeletionがtrue（shouldReloadDataAfterDeletioがfalseの場合にtrueとなる）であるということは
        // 全てのDateDataが削除されたということなので、shouldReloadDataAfterDeletionをtrueにして、データ削除後のリロードが必要な状況であることを明示する
        if dateData.isEmpty && !self.shouldReloadDataAfterDeletion {
          self.shouldReloadDataAfterDeletion = true
        }
      case .initial:
        return
      case .error(let error):
        print("RealmObject監視でのエラー: \(error)")
      }
    }
  }

  override func viewWillAppear(_ animated: Bool) {

    super.viewWillAppear(animated)

    // 設定タブから戻ったときなど、表示の直前に広告非表示の購入状態の変化を反映する
    if let newValue = AdDisplayPolicy.updatedShowsAd(current: shouldShowAd, state: adStateProvider.state) {
      shouldShowAd = newValue
      // 初回レイアウト前なら、このあとの初回表示で新しい値が使われるのでリロードは不要
      if isViewFirstLayoutFinished {
        topView.tableView.reloadData()
      }
    }

    if shouldReloadDataAfterDeletion {
      // レイアウトが完了しているかどうか
      // この分岐をしないと、Viewのレイアウトが完了していない状態でtableView.reloadData()を実行してしまい
      // cellの高さを計算する時に不正な値が算出されてしまいアプリがクラッシュしてしまうことがある
      if isViewFirstLayoutFinished {
        // レイアウト更新後にリロードを実行
        self.topView.tableView.reloadData()
        self.shouldReloadDataAfterDeletion = false
      }
    }
  }

  override func loadView() {

    view = topView
  }

  override func viewDidLayoutSubviews() {

    super.viewDidLayoutSubviews()
    // 初回レイアウトが完了
    isViewFirstLayoutFinished = true
  }
}


// MARK: - UITableViewDelegate,UITableViewDataSource

// TableViewの設定
extension TopViewController: UITableViewDelegate, UITableViewDataSource {

  // TableViewのセクション内のセルの数
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {

    return tableViewRows.count
  }

  func numberOfSections(in tableView: UITableView) -> Int {

    return 1
  }

  // 各セルを内容を設定し表示
  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {

    switch tableViewRows[indexPath.row] {
    case .weightTableViewCell:
      let cell = tableView.dequeueReusableCell(withIdentifier: "WeightTableViewCell", for: indexPath) as! WeightTableViewCell
      // セルの選択時のハイライトを非表示にする
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      cell.weightTextField.delegate = self
      cell.delegate = self

      let dateDataRealmSearcher = DateDataRealmSearcher()
      let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: topDateManager.date)

      // 検索結果が0件か、該当するデータの体重が0の場合は""をセットする
      if results.isEmpty || results.first!.weight == 0 {
        cell.weightTextField.text = ""
      } else {
        let weightString = String(results.first!.weight)
        cell.weightTextField.text = weightString
      }

      return cell

    case .memoTableViewCell:
      let cell = tableView.dequeueReusableCell(withIdentifier: "MemoTableViewCell", for: indexPath) as! MemoTableViewCell
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      cell.memoTextField.delegate = self
      cell.delegate = self

      let dateDataRealmSearcher = DateDataRealmSearcher()
      let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: topDateManager.date)

      if results.isEmpty {
        cell.memoTextField.text = ""
      } else {
        cell.memoTextField.text = results.first!.memoText
      }

      return cell

    case .photoTableViewCell:
      let cell = tableView.dequeueReusableCell(withIdentifier: "PhotoTableViewCell", for: indexPath) as! PhotoTableViewCell
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      // 写真セルのデリゲート
      cell.delegate = self
      // テキストカラーをダークグレイに再設定
      // 写真読み込み時にテキストカラーが.redに変更されるため
      cell.commentLabel.textColor = .darkGray

      let dateDataRealmSearcher = DateDataRealmSearcher()
      let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: topDateManager.date)
      if results.isEmpty {
        cell.photoImageView.image = nil
      } else if results.first!.photoFileURL != "" {
        let documentPath = documentDirectoryFileURL.appendingPathComponent(results.first!.photoFileURL)
        let filePath = documentPath.path
        if let photoImage = UIImage(contentsOfFile: filePath) {
          let cgImage = photoImage.cgImage
          let imageOrientation = UIImage.Orientation(rawValue: results.first!.imageOrientationRawValue)
          let orientedPhotoImage = UIImage(cgImage: cgImage!, scale: 1.0, orientation: imageOrientation!)
          cell.photoImageView.image = orientedPhotoImage
        } else { // 画像ファイルの読み込みに失敗した時の処理
          cell.photoImageView.image = nil
          cell.commentLabel.text = "読み込みエラー。写真の再セットをお願いします。"
          cell.commentLabel.textColor = .red
        }
      } else {
        cell.photoImageView.image = nil
      }
      return cell

    case .adTableViewCell:
      let cell = tableView.dequeueReusableCell(withIdentifier: "AdTableViewCell", for: indexPath) as! AdTableViewCell
      cell.selectionStyle = UITableViewCell.SelectionStyle.none
      // 同じセルではバナーを作り直さない（プレースホルダーは隠さず、届いた広告が手前に重なる）
      if !cell.hasBanner,
         let banner = adBannerProvider.makeBannerView(for: .topScreenBanner,
                                                      width: view.frame.size.width,
                                                      rootViewController: self) {
        cell.setBanner(banner)
      }
      return cell
    }
  }

  // 各セルの高さの推定値を設定
  func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {

    return cellHeight(of: tableViewRows[indexPath.row])
  }

  // セルの高さの設定
  func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {

    return cellHeight(of: tableViewRows[indexPath.row])
  }

  // セルの種類に応じた高さ
  // 広告なしのときは、写真セルを伸ばす（高さの計算は photoTableViewCellHeight）
  private func cellHeight(of cell: TopPageCell) -> CGFloat {

    switch cell {
    case .weightTableViewCell:
      return weightTableViewCellHeight

    case .memoTableViewCell:
      return memoTableViewCellHeight

    case .photoTableViewCell:
      return photoTableViewCellHeight

    case .adTableViewCell:
      return adTableViewCellHeight
    }
  }

  // 表示中の写真セルを返す
  // 写真セルの位置は行構成（tableViewRows）から求める
  private func visiblePhotoTableViewCell() -> PhotoTableViewCell? {

    guard let row = tableViewRows.firstIndex(of: .photoTableViewCell) else { return nil }
    let indexPath = IndexPath(row: row, section: 0)
    return topView.tableView.cellForRow(at: indexPath) as? PhotoTableViewCell
  }
}


// MARK: - WeightTableViewCellDelegate, MemoTableViewCellDelegate

// エンターを押したらキーボードを閉じる処理
extension TopViewController: WeightTableViewCellDelegate, MemoTableViewCellDelegate {

  // notificationCenterのメソッド
  func weightTableViewCellDidRequestKeyboardDismiss(_ cell: WeightTableViewCell) {

    view.endEditing(true)
  }
  func memoTableViewCellDidRequestKeyboardDismiss(_ cell: MemoTableViewCell) {

    view.endEditing(true)
  }
}


// MARK: - PhotoTableViewCellDelegate, UIImagePickerControllerDelegate, PHPickerViewControllerDelegate,UINavigationControllerDelegate

// 写真セル内のボタン押下時処理
extension TopViewController: PhotoTableViewCellDelegate, UIImagePickerControllerDelegate, PHPickerViewControllerDelegate, UINavigationControllerDelegate {

  // 拡大ボタンが押された時の処理
  func expandButtonAction(photoImage: UIImage) {

    showPhotoModal(photoImage: photoImage)
  }
  // 削除ボタンが押された時の処理
  func deleteButtonAction(in cell: PhotoTableViewCell) {

    let alert = UIAlertController(title: nil, message: TopAlertString.PhotoDelete.message, preferredStyle: .alert)
    let okAction = UIAlertAction(title: TopAlertString.PhotoDelete.deleteActionTitle, style: .destructive) { _ in
      self.deleteAlertAction(cell)
    }
    let cancelAction = UIAlertAction(title: TopAlertString.PhotoDelete.cancelActionTitle, style: .cancel)

    alert.addAction(cancelAction)
    alert.addAction(okAction)
    present(alert, animated: true)
  }

  // 削除ボタンが押された時の確認のアラート
  private func deleteAlertAction(_ cell: PhotoTableViewCell) {

    let dateDataRealmSearcher = DateDataRealmSearcher()
    let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: topDateManager.date)
    let resultsCount = results.count

    let realm = try! Realm()
    if resultsCount != 0 {
      if results.first!.photoFileURL != "" {
        // ドキュメント内の写真を削除する
        let documentPath = documentDirectoryFileURL.appendingPathComponent(results.first!.photoFileURL)
        do {
          try FileManager.default.removeItem(at: documentPath)
        } catch {
          print("ファイルの削除に失敗しました: \(error)")
        }
        // Realmからも写真パスと写真の方向データを削除する
        try! realm.write {
          results.first!.photoFileURL = ""
          results.first!.imageOrientationRawValue = Int()
        }
        // Viewから写真を削除し
        cell.photoImageView.image = nil
      }
    }
  }

  // 写真挿入ボタンとやり直しボタンを押した時の処理
  func insertButtonAction(in cell: PhotoTableViewCell) {

    showPhotoSelectionActionSheet(cell: cell)
  }
  // 写真がダブルタップされた時の処理
  func photoDoubleTapAction(photoImage: UIImage) {

    showPhotoModal(photoImage: photoImage)
  }

  // モーダル表示するメソッド
  private func showPhotoModal(photoImage: UIImage) {

    let storyboard = UIStoryboard(name: "Top", bundle: nil)
    if let photoModalVC = storyboard.instantiateViewController(withIdentifier: "PhotoModalVC") as? PhotoModalViewController {
      photoModalVC.modalPresentationStyle = .fullScreen
      photoModalVC.photoModalView.photoImageView.image = photoImage
      self.present(photoModalVC, animated: true, completion: nil)
    }
  }
  // カメラでキャンセルしたときのデリゲートメソッド
  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {

    picker.dismiss(animated: true, completion: nil)
  }

  // アクションシートの表示
  private func showPhotoSelectionActionSheet(cell: PhotoTableViewCell) {

    let actionSheet = UIAlertController(title: TopActionSheet.PhotoSelection.title, message: nil, preferredStyle: .actionSheet)

    actionSheet.view.accessibilityIdentifier = "photoSelectionSheet"

    let cameraAction = UIAlertAction(title: TopActionSheet.PhotoSelection.cameraActionTitle, style: .default) { action in
      // カメラ起動前にアクセス権限の状態を確認
      let status = AVCaptureDevice.authorizationStatus(for: .video)
      switch status {
        // 許可済み、未決定の場合
      case .authorized, .notDetermined:
        self.showImagePicker(sourceType: .camera)
        // 不許可の場合
      case .denied:
        self.showCameraPermissionAlert()
      case.restricted:
        // 制限の場合
        self.showCameraUnavailableAlert()
      @unknown default:
        return
      }
    }

    let photoLibraryAction = UIAlertAction(title: TopActionSheet.PhotoSelection.photoLibraryActionTitle, style: .default) { action in
      self.showPHPicker(sourceType: .images)
    }
    let cancelAction = UIAlertAction(title: TopActionSheet.PhotoSelection.cancelActionTitle, style: .cancel)

    actionSheet.addAction(cameraAction)
    actionSheet.addAction(photoLibraryAction)
    actionSheet.addAction(cancelAction)

    // iOS26以降ではアクションシートのUIがふきだし風に変わっているため
    // ふきだしのポップアップの設定をしないといけない（しないとアラートみたいなUIで表示されてしまう）
    if #available(iOS 26, *) {
      if let popover = actionSheet.popoverPresentationController {
        popover.sourceView = cell.insertButton
        popover.permittedArrowDirections = [.down]
      }
    }


    self.present(actionSheet, animated: true, completion: nil)
  }

  // ImagePickerControllerの表示
  private func showImagePicker(sourceType: UIImagePickerController.SourceType) {

    if UIImagePickerController.isSourceTypeAvailable(sourceType) {
      let imagePicker = UIImagePickerController()
      imagePicker.sourceType = sourceType
      imagePicker.delegate = self
      self.present(imagePicker, animated: true, completion: nil)
    }
  }

  // PHPickerViewControllerの表示
  private func showPHPicker(sourceType: PHPickerFilter) {

    var configuration = PHPickerConfiguration()
    configuration.filter = sourceType
    configuration.selectionLimit = 1
    configuration.preferredAssetRepresentationMode = .current

    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self
    self.present(picker, animated: true, completion: nil)
  }

  // UIImagePickerController内で画像を選択したときの処理
  func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {

    if let pickedImage = info[.originalImage] as? UIImage {

      let imageInfo = createImageInfo()

      // 取得した写真の保存処理
      saveImageToDocument(pickedImage: pickedImage, path: imageInfo.path)

      // 現在のページの日付のRealmObjectが存在するか検索
      let dateDataRealmSearcher = DateDataRealmSearcher()
      let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: topDateManager.date)

      handlePhotoStorageAndRealm(results: results, pickedImage: pickedImage, imageInfo: imageInfo)
      // 取得した写真の表示処理
      // 現在表示されている写真セルに選択した写真を表示する
      if let photoTableViewCell = visiblePhotoTableViewCell() {
        photoTableViewCell.photoImageView.image = pickedImage
      }
    }
    // UIImagePickerControllerを閉じる
    picker.dismiss(animated: true, completion: nil)
  }

  // PHPickerViewController内でで画像を選択した際の処理
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {

    if let itemProvider = results.first?.itemProvider, itemProvider.canLoadObject(ofClass: UIImage.self) {
      itemProvider.loadObject(ofClass: UIImage.self) { [weak self] image, _ in
        guard let self = self,
              let pickedImage = image as? UIImage else { return }

        // UI更新とRealm操作はメインスレッドで実行
        DispatchQueue.main.async {
          let imageInfo = self.createImageInfo()
          self.saveImageToDocument(pickedImage: pickedImage, path: imageInfo.path)

          let dateDataRealmSearcher = DateDataRealmSearcher()
          let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: self.topDateManager.date)

          self.handlePhotoStorageAndRealm(results: results, pickedImage: pickedImage, imageInfo: imageInfo)

          // UI更新
          if let photoTableViewCell = self.visiblePhotoTableViewCell() {
            photoTableViewCell.photoImageView.image = pickedImage
          }
          // 画像セット後にピッカーを閉じる
          picker.dismiss(animated: true)
        }
      }
    } else {
      // 画像が選択されなかった場合はそのままピッカーを閉じる
      picker.dismiss(animated: true)
    }
  }

  // ドキュメントディレクトリへ写真を保存するためのファイル名とフルパスを作成する処理
  private func createImageInfo() -> (fileName: String, path: URL) {

    let fileName = "\(NSUUID().uuidString)"
    // ファイル名
    let photoFileName = fileName
    // フルパス
    let path = documentDirectoryFileURL.appendingPathComponent(fileName)

    return (fileName: photoFileName, path: path)
  }

  // 写真選択後のドキュメントディレクトリとRealmのハンドリング
  private func handlePhotoStorageAndRealm(results: Results<DateData>, pickedImage: UIImage, imageInfo: (fileName: String, path: URL)) {

    // 検索結果の件数を確認
    let resultsCount = results.count
    // 現在のページの日付のRealmObjectが存在するか確認
    if resultsCount != 0 {
      // 存在した場合
      // そのRealmObjectのphotoFileURLに古い写真のFileURLが登録されていたら
      if results.first!.photoFileURL != "" {
        // その古い写真を削除する
        let documentPath = documentDirectoryFileURL.appendingPathComponent(results.first!.photoFileURL)
        do {
          try FileManager.default.removeItem(at: documentPath)
        } catch {
          print("ファイルの削除に失敗しました: \(error)")
        }
      }
      try! realm.write {
        results.first!.photoFileURL = imageInfo.fileName
        results.first!.imageOrientationRawValue = pickedImage.imageOrientation.rawValue
      }
    }
    // 存在しなかった場合
    // 新しいRealObjectを現在のページの日付で登録
    let dateData = DateData()
    dateData.imageOrientationRawValue = pickedImage.imageOrientation.rawValue
    dateData.photoFileURL = imageInfo.fileName
    dateData.date = topDateManager.date
    try! realm.write {
      realm.add(dateData)
    }
  }

  // 写真をドキュメントに保存するメソッド
  private func saveImageToDocument(pickedImage: UIImage, path: URL) {

    let pngImageData = pickedImage.pngData()
    do {
      try pngImageData!.write(to: path)
    } catch {
      print("画像をドキュメントに保存できませんでした")
    }
  }

  // カメラへのアクセスを許可するよう促すアラート
  private func showCameraPermissionAlert() {

    let alert = UIAlertController(
      title: TopAlertString.CameraPermission.title,
      message: TopAlertString.CameraPermission.message,
      preferredStyle: .alert
    )

    alert.addAction(UIAlertAction(title: TopAlertString.okActionTitle, style: .default))
    present(alert, animated: true)
  }

  // カメラが使用できない旨のアラート
  private func showCameraUnavailableAlert() {

    let alert = UIAlertController(
      title: nil,
      message: TopAlertString.CameraUnavailable.message,
      preferredStyle: .alert
    )

    alert.addAction(UIAlertAction(title: TopAlertString.okActionTitle, style: .default))
    present(alert, animated: true)
  }
}

// 各TextFieldのイベント処理
extension TopViewController: UITextFieldDelegate {

  // 各種カバービューを作成し配置
  private func createCoverViews() {

    addNavigationBarCover()
    addViewCover()
    addTabBarCover()
  }
  // カバービューを削除
  private func removeCoverViews() {

    navigationBarCover?.removeFromSuperview()
    navigationBarCover = nil

    viewCover?.removeFromSuperview()
    viewCover = nil

    tabBarCover?.removeFromSuperview()
    tabBarCover = nil
  }

  // 個別のカバービューの生成と配置
  private func addNavigationBarCover() {

    guard navigationBarCover == nil, let navigationBar = navigationController?.navigationBar else { return }

    let coverView = UIView(frame: navigationBar.bounds)
    coverView.backgroundColor = UIColor.clear
    coverView.isUserInteractionEnabled = true

    let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
    coverView.addGestureRecognizer(tapGesture)

    navigationBar.addSubview(coverView)
    navigationBarCover = coverView
  }

  private func addViewCover() {

    guard viewCover == nil else { return }

    let coverView = UIView(frame: view.bounds)
    coverView.backgroundColor = UIColor.clear
    coverView.isUserInteractionEnabled = true

    let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
    coverView.addGestureRecognizer(tapGesture)

    view.addSubview(coverView)
    viewCover = coverView
  }

  private func addTabBarCover() {

    guard tabBarCover == nil, let tabBar = tabBarController?.tabBar else { return }

    let coverView = UIView(frame: tabBar.bounds)
    coverView.backgroundColor = UIColor.clear
    coverView.isUserInteractionEnabled = true

    let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
    coverView.addGestureRecognizer(tapGesture)

    tabBar.addSubview(coverView)
    tabBarCover = coverView
  }

  @objc private func dismissKeyboard() {

    view.endEditing(true)
  }

  @objc private func keyboardWillShow(_ notification: Notification) {

    // カバービューの生成と配置をする
    // textFieldDidBeginEditing(_ textField: UITextField)でも同様の処理を行う
    createCoverViews()
  }

  @objc private func keyboardWillHide(_ notification: Notification) {

    // カバービューの削除
    // textFieldDidEndEditingでも同様の処理を行う
    removeCoverViews()
  }

  func textFieldDidBeginEditing(_ textField: UITextField) {

    // 各種カバービューがまだ生成されていなかったら、カバービューの生成と配置をする
    // カバービューの生成と配置自体はkeyboardWillShow(_ notification: Notification)でも行っている
    if navigationBarCover == nil && viewCover == nil && tabBarCover == nil {
      createCoverViews()
    }
  }

  // リターンが押されたとき
  func textFieldShouldReturn(_ textField: UITextField) -> Bool {

    textField.resignFirstResponder()
    return true
  }

  // テキストフィールドの編集が終了した時
  func textFieldDidEndEditing(_ textField: UITextField) {

    guard let text = textField.text else { return }
    guard let result = textFieldValidate(textField) else { return }
    guard let type = TopPageTextFieldType(rawValue: textField.tag) else { return }

    switch result {
    case .valid:
      let dateDataRealmSearcher = DateDataRealmSearcher()
      let results = dateDataRealmSearcher.searchForDateDataInRealm(currentDate: topDateManager.date)

      switch type {
      case .weight:
        handleWeightTextFieldEditing(with: results, text: text)
      case .memo:
        handleMemoTextFieldEditing(with: results, text: text)
      }
    case .invalid(let error):
      showValidationErrorAlert(errorText: error.localizedDescription, textField: textField)
    }
    // カバービューの削除
    // keyboardWillHide(_ notification: Notification)でも同様の処理を行う
    removeCoverViews()
  }

  // テキストフィールドのバリデート
  private func textFieldValidate(_ textField: UITextField) -> ValidationResult? {

    guard let type = TopPageTextFieldType(rawValue: textField.tag) else { return nil }

    switch type {
    case .weight:
      let weightInputValidator = WeightInputValidator(text: textField.text!)
      switch weightInputValidator.validate() {
      case .valid:
        print("体重は問題なし")
        return .valid
      case .invalid(let error):
        return .invalid(error)
      }

    case .memo:
      let memoInputValidator = MemoInputValidator(text: textField.text!)
      switch memoInputValidator.validate() {
      case .valid:
        print("メモは問題なし")
        return .valid
      case .invalid(let error):
        return .invalid(error)
      }
    }
  }

  // バリデーションエラーのアラートを表示する
  private func showValidationErrorAlert(errorText: String, textField: UITextField) {

    let alert = UIAlertController(title: "", message: errorText, preferredStyle: .alert)

    let attributedTitle = NSAttributedString(string: TopAlertString.ValidationError.title, attributes: [
      .foregroundColor: UIColor.red,
      .font: UIFont.boldSystemFont(ofSize: 18) // ボールドフォント
    ])
    alert.setValue(attributedTitle, forKey: "attributedTitle")

    let okAction = UIAlertAction(title: TopAlertString.okActionTitle, style: .default) { _ in

      textField.becomeFirstResponder()
      // テキストを空にする
      textField.text = ""
      // アラートを閉じる
      alert.dismiss(animated: true, completion: nil)
    }
    alert.addAction(okAction)

    self.present(alert, animated: true, completion: nil)
  }

  private func handleWeightTextFieldEditing(with results: Results<DateData>, text: String) {

    let realm = try! Realm()
    // 空文字（"")でないかを確認
    if !text.isEmpty {
      // 空文字でなかった場合
      let weightDouble = Double(text)!
      // Realmのデータがあるかどうかで分岐
      if results.isEmpty {
        // データが無い場合
        let dateData = DateData()
        dateData.date = topDateManager.date
        dateData.weight = weightDouble
        try! realm.write {
          realm.add(dateData)
        }
        print("新しい体重データが作成されました")
      } else {
        // データがある場合
        try! realm.write {
          results[0].weight = weightDouble
          print("体重データを更新しました")
        }
      }
    } else {
      // 空文字でRealmのデータもない場合
      if results.isEmpty {
        print("体重データなし。体重が未入力です")
      } else {
        // Realmのデータはある場合
        // Realmのデータはあるのに、テキストフィールドを空にした　→ データを消去したいということ
        try! realm.write {
          results[0].weight = 0
          print("体重データを消去しました")
        }
      }
    }
  }

  private func handleMemoTextFieldEditing(with results: Results<DateData>, text: String) {

    let realm = try! Realm()
    // テキストが空文字じゃないかを確認
    if !text.isEmpty {
      // 空文字じゃなければ
      // Realmのデータがあるかを確認
      if results.isEmpty {
        // データがなければ
        let dateData = DateData()
        dateData.date = topDateManager.date
        dateData.memoText = text
        try! realm.write {
          realm.add(dateData)
        }
        print("新しいメモデータが作成されました")
      } else {
        // データあれば
        try! realm.write {
          results[0].memoText = text
          print("メモデータを更新しました")
        }
      }
    } else {
      // Realmのデータがない場合
      if results.isEmpty {
        print("メモデータなし。メモが未入力です")
      } else {
        // Realmのデータはある場合
        // Realmのデータはあるのに、テキストフィールドを空にした　→ データを消去したいということ
        try! realm.write {
          results[0].memoText = ""
          print("メモデータを消去しました")
        }
      }
    }
  }
}
