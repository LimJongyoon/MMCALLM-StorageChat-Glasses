/*
 
 홈화면에 있는 카메라 버튼과 연결되는 카메라
 
*/

import UIKit
import CoreML
import Vision
import Photos

// UIImage 확장: 이미지를 주어진 크기로 조정하는 메서드
extension UIImage {
    func resized(to targetSize: CGSize) -> UIImage {
        let size = self.size
        let widthRatio = targetSize.width / size.width
        let heightRatio = targetSize.height / size.height

        // 비율에 맞게 새로운 크기 계산
        let newSize: CGSize
        if widthRatio > heightRatio {
            newSize = CGSize(width: size.width * heightRatio, height: size.height * heightRatio)
        } else {
            newSize = CGSize(width: size.width * widthRatio, height: size.height * widthRatio)
        }

        // 새로운 크기로 이미지를 그리기
        UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
        self.draw(in: CGRect(origin: .zero, size: newSize))
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return newImage!
    }
    
    func resizeAndCrop(to targetSize: CGSize) -> UIImage? {
        // 비율 계산
        let widthRatio = targetSize.width / self.size.width
        let heightRatio = targetSize.height / self.size.height
        let scale = max(widthRatio, heightRatio) // 꽉 채우기 위해 큰 비율 사용
        
        // 새 크기 계산
        let newSize = CGSize(width: self.size.width * scale, height: self.size.height * scale)
        
        // 새 이미지 생성
        UIGraphicsBeginImageContextWithOptions(targetSize, false, 0)
        defer { UIGraphicsEndImageContext() }
        
        let xOffset = (newSize.width - targetSize.width) / 2
        let yOffset = (newSize.height - targetSize.height) / 2
        
        self.draw(in: CGRect(x: -xOffset, y: -yOffset, width: newSize.width, height: newSize.height))
        return UIGraphicsGetImageFromCurrentImageContext()
    }
}

class ACameraViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UIGestureRecognizerDelegate {
    
    @IBOutlet weak var imageView: UIImageView!
    @IBOutlet weak var label: UILabel! // 라벨을 숨길 예정이므로 스토리보드에서 숨기거나 삭제 가능
    
    var selectedImage: UIImage?
    var originalImage: UIImage?
    var croppedImage: UIImage? // 크롭된 이미지를 저장하는 변수
    var editedText: String?
    var editedTextColor: UIColor?
    var editedTextAlignment: NSTextAlignment?
    var editedBackgroundColor: UIColor?
    var autoOpenCamera = false // 자동으로 카메라를 열지 여부를 결정하는 플래그
    var whiteOverlayView: UIView?
    var tapeImageView: UIImageView? // 테이프 이미지를 참조하는 속성
    var currentPhoto: UIImage? // 현재 사진을 저장하는 속성
    var currentPaperName: String = "photo1" // 기본 인화지 이름
    var deviceInfo: [String: (title: String, artist: String, size: String, material: String, description: String)] = [:]

    
    let imagePicker = UIImagePickerController()
    let pencilButton = UIButton(type: .custom)
    
    override func viewDidLoad() {
        super.viewDidLoad()
//        if autoOpenCamera {
//            autoOpenCamera = false
//            takePhoto()
//        }
        print("ACameraViewController loaded") // 디버그 로그
        addWhiteOverlay()
        //reTakePhoto(UIButton())

        // 라벨 숨기기
        label.isHidden = true
        imageView.isHidden = true
        label.isHidden = true
        setupInitialSelectionButtons()

        
        // 이미지 뷰의 크기와 중앙 배치를 위한 오토레이아웃 설정
        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: view.centerXAnchor), // 화면 중앙에 수평으로 배치
            imageView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -50), // 화면 중앙에 +50 수직으로 배치
            imageView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.9), // 너비를 화면 너비의 80%로 설정
            imageView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.5) // 높이를 화면 높이의 40%로 설정
        ])
        
        
        //setupMoreButton()

        // 수정 버튼 추가
        //setupPencilButton()
        //setupBottomButtons()
        
        self.title = "AI 카메라"
        imagePicker.delegate = self
        
        if let image = selectedImage {
            imageView.contentMode = .scaleAspectFit
            imageView.image = image
            classifyImage(image: image)
        }
        
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        print("View Did Appear") // 디버그 로그
    }
    
    func setupInitialSelectionButtons() {
        // 1) 카메라 버튼 ─────────────────────────────────
        let captureButton = UIButton(type: .system)
        captureButton.setTitle("소장품 촬영", for: .normal)
        captureButton.titleLabel?.font = .boldSystemFont(ofSize: 18)
        captureButton.setTitleColor(.white, for: .normal)
        captureButton.backgroundColor = .black
        captureButton.layer.cornerRadius = 10
        captureButton.translatesAutoresizingMaskIntoConstraints = false
        captureButton.addTarget(self, action: #selector(takePhoto), for: .touchUpInside)

        //  🔑 아이콘을 “alwaysOriginal + 흰색” 으로 만든다
        let camSymbol = UIImage(systemName: "camera.fill",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .regular))?
                        .withTintColor(.white, renderingMode: .alwaysOriginal)
        captureButton.setImage(camSymbol, for: .normal)

        // 2) 갤러리 버튼 ────────────────────────────────
        let galleryButton = UIButton(type: .system)
        galleryButton.setTitle("갤러리에서 소장품 선택", for: .normal)
        galleryButton.titleLabel?.font = .boldSystemFont(ofSize: 18)
        galleryButton.setTitleColor(.white, for: .normal)
        galleryButton.backgroundColor = .darkGray
        galleryButton.layer.cornerRadius = 10
        galleryButton.translatesAutoresizingMaskIntoConstraints = false
        galleryButton.addTarget(self, action: #selector(selectFromGallery), for: .touchUpInside)

        let photoSymbol = UIImage(systemName: "photo.on.rectangle",
                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .regular))?
                          .withTintColor(.white, renderingMode: .alwaysOriginal)
        galleryButton.setImage(photoSymbol, for: .normal)

        // ─ StackView & 레이아웃 (변경 없음) ─
        let stack = UIStackView(arrangedSubviews: [captureButton, galleryButton])
        stack.axis = .vertical
        stack.spacing = 20
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack);  stack.tag = 999

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            captureButton.widthAnchor.constraint(equalToConstant: 250),
            captureButton.heightAnchor.constraint(equalToConstant: 150),
            galleryButton.widthAnchor.constraint(equalToConstant: 250),
            galleryButton.heightAnchor.constraint(equalToConstant: 150)
        ])

        // 아이콘-텍스트 수직 정렬
        DispatchQueue.main.async {
            captureButton.centerVertically(padding: 6)
            galleryButton.centerVertically(padding: 6)
        }
    }
    
    func loadDeviceInfoFromJSON() {
        guard let jsonData = loadJSONFromFile(named: "deviceInfo") else { return }
        
        for (mngno, artwork) in jsonData {
            if let artworkDict = artwork as? [String: Any],
               let title = artworkDict["title"] as? String,
               let artist = artworkDict["artist"] as? String,
               let size = artworkDict["size"] as? String,
               let material = artworkDict["material"] as? String,
               let description = artworkDict["description"] as? String {
                deviceInfo[mngno] = (title, artist, size, material, description)
            }
        }
    }
    
    func setupMoreButton() {
        let moreButton = UIButton(type: .system)

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 24, weight: .bold)
        let image = UIImage(systemName: "chevron.up", withConfiguration: symbolConfig)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)

        moreButton.setImage(image, for: .normal)
        moreButton.backgroundColor = .black
        moreButton.layer.cornerRadius = 5
        moreButton.clipsToBounds = true
        moreButton.translatesAutoresizingMaskIntoConstraints = false

        moreButton.addTarget(self, action: #selector(showImageOptions), for: .touchUpInside)
        view.addSubview(moreButton)

        NSLayoutConstraint.activate([
            moreButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            moreButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: 10),
            moreButton.widthAnchor.constraint(equalToConstant: 70),
            moreButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }


    
    @objc func showImageOptions() {
        let alert = UIAlertController(title: nil, message: "작업을 선택하세요", preferredStyle: .actionSheet)

        alert.addAction(UIAlertAction(title: "📸 다른 소장품 보기", style: .default) { _ in
            self.reTakePhoto(UIButton())
        })
        alert.addAction(UIAlertAction(title: "✏️ 텍스트 수정", style: .default) { _ in
            self.showEditTextAlert()
        })
        alert.addAction(UIAlertAction(title: "💾 이미지 저장", style: .default) { _ in
            self.savePhoto(UIButton())
        })
        alert.addAction(UIAlertAction(title: "취소", style: .cancel, handler: nil))

        // iPad 대응
        if let popover = alert.popoverPresentationController {
            popover.sourceView = self.view
            popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY - 100, width: 0, height: 0)
        }

        present(alert, animated: true)
    }

    func setupDetailButton() {
        let detailButton = UIButton(type: .system)

        if #available(iOS 15.0, *) {
            var config = UIButton.Configuration.plain()
            var titleAttr = AttributedString("작품 정보 보기")
            titleAttr.font = .boldSystemFont(ofSize: 18)
            titleAttr.foregroundColor = .black
            config.attributedTitle = titleAttr
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 24, bottom: 12, trailing: 24)
            detailButton.configuration = config
        } else {
            detailButton.setTitle("작품 정보 보기", for: .normal)
            detailButton.setTitleColor(.black, for: .normal)
            detailButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        }

        detailButton.backgroundColor = .white
        detailButton.layer.borderWidth = 2
        detailButton.layer.borderColor = UIColor.black.cgColor
        detailButton.layer.cornerRadius = 10
        detailButton.tintColor = .black
        detailButton.translatesAutoresizingMaskIntoConstraints = false
        detailButton.addTarget(self, action: #selector(showDetail), for: .touchUpInside)
        view.addSubview(detailButton)

        NSLayoutConstraint.activate([
            detailButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 30),
            detailButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -30),
            detailButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -65),
            detailButton.heightAnchor.constraint(equalToConstant: 65)
        ])
    }


    func setupBottomButtons() {
        // 기존 버튼 제거
        view.subviews.filter { $0.tag == 888 }.forEach { $0.removeFromSuperview() }

        // SF Symbol 기반 버튼 생성
        func makeButton(title: String, symbolName: String, action: Selector) -> UIButton {
            let button = UIButton(type: .system)

            if #available(iOS 15.0, *) {
                var config = UIButton.Configuration.plain()
                config.image = UIImage(systemName: symbolName)      // 아이콘
                config.title = title                                // 텍스트
                config.imagePlacement   = .top
                config.imagePadding     = 6
                config.contentInsets    = .init(top: 8, leading: 4, bottom: 8, trailing: 4)
                config.baseForegroundColor = .white
                config.background.backgroundColor = .darkGray


                config.titleTextAttributesTransformer =
                    UIConfigurationTextAttributesTransformer { attr in
                        var newAttr = attr
                        newAttr.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
                        return newAttr
                    }

                button.configuration = config

            } else {
                button.setTitle(title, for: .normal)
                button.setImage(UIImage(systemName: symbolName), for: .normal)
                button.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
                button.titleLabel?.textAlignment = .center
                button.titleLabel?.numberOfLines = 2
                button.contentHorizontalAlignment = .center
                button.contentVerticalAlignment   = .center
                button.titleEdgeInsets = .init(top: 40, left: -20, bottom: 0, right: 0)
                button.imageEdgeInsets = .init(top: -10, left: 0, bottom: 10,
                                               right: -button.titleLabel!.intrinsicContentSize.width)
            }

            // ───── 공통 외형 ─────
            button.backgroundColor = .white
            button.layer.cornerRadius = 30
            button.layer.borderWidth  = 0
            button.layer.borderColor  = UIColor.black.cgColor
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor .constraint(equalToConstant: 90).isActive = true
            button.heightAnchor.constraint(equalToConstant: 65).isActive = true

            button.addTarget(self, action: action, for: .touchUpInside)
            return button
        }

        // 버튼 4개 생성 (SF Symbols 이름)
        let buttons = [
            makeButton(title: "다른 소장품 복", symbolName: "camera.fill", action: #selector(reTakePhoto)),
            makeButton(title: "텍스트 수정", symbolName: "pencil", action: #selector(showEditTextAlert)),
            makeButton(title: "이미지 저장", symbolName: "square.and.arrow.down", action: #selector(savePhoto)),
        ]

        // StackView에 넣기
        let stackView = UIStackView(arrangedSubviews: buttons)
        stackView.axis = .horizontal
        stackView.spacing = 30
        stackView.alignment = .center
        stackView.distribution = .equalSpacing
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.tag = 888

        view.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stackView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -110), // ← 위치 조정
        ])

        let detailButton = UIButton(type: .system)

        if #available(iOS 15.0, *) {
            var config = UIButton.Configuration.plain()

            var titleAttr = AttributedString("작품 정보 보기")
            titleAttr.font = .boldSystemFont(ofSize: 18)
            titleAttr.foregroundColor = .black
            config.attributedTitle = titleAttr

            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 24, bottom: 12, trailing: 24)
            detailButton.configuration = config
        } else {
            detailButton.setTitle("작품 정보 보기", for: .normal)
            detailButton.setTitleColor(.black, for: .normal)
            detailButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        }

        // chatButton과 동일한 스타일
        detailButton.backgroundColor = .white
        detailButton.layer.borderWidth = 2 // 1 → 2로 수정
        detailButton.layer.borderColor = UIColor.black.cgColor
        detailButton.layer.cornerRadius = 10
        detailButton.tintColor = .black
        detailButton.translatesAutoresizingMaskIntoConstraints = false
        detailButton.addTarget(self, action: #selector(showDetail), for: .touchUpInside)
        view.addSubview(detailButton)



        // "작품 정보 보기" 버튼 오토레이아웃 설정
        NSLayoutConstraint.activate([
            detailButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 30),
            detailButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -30),
            detailButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -25),
            detailButton.heightAnchor.constraint(equalToConstant: 65)
        ])
    }

    @objc func selectFromGallery() {
        if UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
            imagePicker.sourceType = .photoLibrary
            present(imagePicker, animated: true, completion: nil)
        }
    }

    
    @objc func showDetail() {
        print("editedText: \(self.editedText ?? "nil")")

        guard let editedText = self.editedText,
                  let mngno = findMngnoFromJSON(editedText: editedText, jsonFileName: "deviceInfo"),
                  let jsonData = loadJSONFromFile(named: "deviceInfo"),
                  let artworkDict = jsonData[mngno] as? [String: Any],
                  let title = artworkDict["title"] as? String,
                  let artist = artworkDict["artist"] as? String,
                  let size = artworkDict["size"] as? String,
                  let material = artworkDict["material"] as? String,
                  let description = artworkDict["description"] as? String else {
                print("작품 정보를 찾을 수 없습니다.")
                return
        }

        let detailVC = DetailViewController()
        detailVC.selectedDeviceKey = mngno
        detailVC.selectedDeviceInfo = (
                title: title,
                artist: artist,
                size: size,
                material: material,
                description: description
            )
        self.navigationController?.pushViewController(detailVC, animated: true)
    }

    // 버튼 애니메이션 및 색상 변화
    @objc func animateButton(_ sender: UIButton) {
        // 배경색과 텍스트 색상 변경 (버튼 눌림 시)
        UIView.animate(withDuration: 0.1, animations: {
            sender.transform = CGAffineTransform(scaleX: 1.1, y: 1.1) // 버튼 확대
            sender.backgroundColor = .black // 배경색을 블랙으로 변경
            sender.setTitleColor(.white, for: .normal) // 텍스트 색상을 화이트로 변경
        }) { _ in
            // 원래 상태로 복원
            UIView.animate(withDuration: 0.1, animations: {
                sender.transform = .identity // 원래 크기로 복원
                sender.backgroundColor = .clear // 배경색을 다시 투명으로 변경
                sender.setTitleColor(.black, for: .normal) // 텍스트 색상을 다시 검정으로 변경
            })
        }
    }

    func addWhiteOverlay() {
        // 흰색 레이어를 화면 전체에 추가
        whiteOverlayView = UIView(frame: view.bounds)
        whiteOverlayView?.backgroundColor = .white
        whiteOverlayView?.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(whiteOverlayView!)

        // 흰색 레이어의 오토레이아웃 설정
        NSLayoutConstraint.activate([
            whiteOverlayView!.topAnchor.constraint(equalTo: view.topAnchor),
            whiteOverlayView!.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            whiteOverlayView!.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            whiteOverlayView!.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }
    
    @objc func showEditTextAlert() {
        // tapeImageView가 존재하면 제거
        if let tapeImageView = tapeImageView {
            tapeImageView.removeFromSuperview()
            self.tapeImageView = nil // 참조 초기화
        }

        // 텍스트 수정용 UIAlertController 표시
        let alertController = UIAlertController(title: "텍스트 수정", message: nil, preferredStyle: .alert)
        alertController.addTextField { textField in
            // 기존 텍스트를 텍스트 필드에 설정
            textField.text = self.editedText
        }
        
        let cancelAction = UIAlertAction(title: "취소", style: .cancel, handler: nil)
        let confirmAction = UIAlertAction(title: "확인", style: .default) { [weak self] _ in
            guard let self = self else { return }
            if let text = alertController.textFields?.first?.text {
                self.editedText = text
                self.addCaptionToImage(text)
            }
        }
        
        alertController.addAction(cancelAction)
        alertController.addAction(confirmAction)
        
        present(alertController, animated: true, completion: nil)
    }

    func classifyImage(image: UIImage) {
        guard let model = try? VNCoreMLModel(for: ImageClassifier().model) else { return }
        let request = VNCoreMLRequest(model: model) { (request, error) in
            guard let results = request.results as? [VNClassificationObservation],
                  let topResult = results.first else {
                DispatchQueue.main.async {
                    self.editedText = "분류할 수 없음"
                    self.addCaptionToImage("분류할 수 없음")
                }
                return
            }
            DispatchQueue.main.async {
                let classification = "\(topResult.identifier)" // %제거
                //let classification = "\(topResult.identifier) - \(Int(topResult.confidence * 100))%"
                self.editedText = classification
                self.addCaptionToImage(classification)
            }
        }
        guard let ciImage = CIImage(image: image) else { return }
        let handler = VNImageRequestHandler(ciImage: ciImage)
        DispatchQueue.global().async {
            try? handler.perform([request])
        }
    }
    
    func removeWhiteOverlay() {
        // 흰색 레이어를 페이드아웃하고 제거
        UIView.animate(withDuration: 0.5, animations: {
            self.whiteOverlayView?.alpha = 0
        }) { _ in
            self.whiteOverlayView?.removeFromSuperview() // 애니메이션 후 레이어 제거
        }
    }

    func addCaptionToImage(_ text: String) {
        // 크롭된 이미지를 사용하여 텍스트를 추가
        guard let image = self.croppedImage else { return }
        let textColor = editedTextColor ?? .black
        let textAlignment = editedTextAlignment ?? .center
        let backgroundColor = editedBackgroundColor ?? UIColor(white: 0.9, alpha: 1.0)
        
        // 이미지를 다시 그려서 중복되는 것을 방지
        let labeledImage = self.drawTextOnImage(
            text: text,
            inImage: image,
            textColor: textColor,
            textAlignment: textAlignment,
            backgroundColor: backgroundColor,
            paperName: currentPaperName // 현재 인화지 이름 전달
        )

        // 흰색 레이어 제거
        removeWhiteOverlay()

        // 이미지 뷰에 페이드인 애니메이션 적용 (위에서 아래로)
        imageView.image = labeledImage
        
        // 시작 시 살짝 위에 위치하게 함
        imageView.transform = CGAffineTransform(translationX: 0, y: 330) // y: -50으로 살짝 위로 이동
        
        UIView.animate(withDuration: 3.0, animations: {
            self.imageView.transform = .identity // 원래 위치로 복원 (y축 위치를 원래대로)
        })
        // 마스크 레이어 설정 (위에서 아래로 페이드인 효과를 위한 마스크)
        let maskLayer = CAGradientLayer()
        maskLayer.frame = imageView.bounds
        maskLayer.colors = [UIColor.black.cgColor, UIColor.clear.cgColor] // 위쪽은 보이고, 아래쪽은 투명
        maskLayer.startPoint = CGPoint(x: 0.5, y: 0.0) // 위쪽에서 시작
        maskLayer.endPoint = CGPoint(x: 0.5, y: 1.5)   // 아래로 끝남
        maskLayer.locations = [0.0, 0.0] // 애니메이션 시작할 때는 투명
        
        imageView.layer.mask = maskLayer // 마스크를 이미지 뷰에 적용

        // 마스크 애니메이션 (위에서 아래로 드러나게)
         let maskAnimation = CABasicAnimation(keyPath: "locations")
         maskAnimation.fromValue = [0.0, 0.0] // 시작은 투명 (보이지 않음)
         maskAnimation.toValue = [0.0, 1.0]   // 10초 후 전체가 보임
         maskAnimation.duration = 4.5 // 10초 동안 애니메이션
         maskAnimation.fillMode = .forwards // 애니메이션이 끝난 후에도 상태 유지
         maskAnimation.isRemovedOnCompletion = false // 애니메이션이 완료된 후에도 유지
         
         maskLayer.add(maskAnimation, forKey: "maskAnimation")
         
         // 애니메이션이 끝나면 마스크 제거 (완전히 보이게 하기 위함)
         DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
             self.imageView.layer.mask = nil // 10초 후 마스크 제거
             self.setupMoreButton()
             self.setupDetailButton()

         }
    }
    
    func drawTextOnImage(
        text: String,
        inImage: UIImage,
        textColor: UIColor,
        textAlignment: NSTextAlignment,
        backgroundColor: UIColor,
        paperName: String
    ) -> UIImage {
        let textSize: CGFloat = 130
        let textFont = UIFont.boldSystemFont(ofSize: textSize)

        let scale = UIScreen.main.scale
        let padding: CGFloat = 150
        let bottomPadding: CGFloat = 600
        let textPadding: CGFloat = 200

        let imageSize = CGSize(width: inImage.size.width + padding * 2, height: inImage.size.height + padding + bottomPadding)

        UIGraphicsBeginImageContextWithOptions(imageSize, false, scale)
        let context = UIGraphicsGetCurrentContext()

        // ✅ Step 1: 인화지 배경 그리기
        if let photoImage = UIImage(named: paperName) {
            let aspectWidth = imageSize.width / photoImage.size.width
            let aspectHeight = imageSize.height / photoImage.size.height
            let aspectRatio = max(aspectWidth, aspectHeight)

            let newWidth = photoImage.size.width * aspectRatio
            let newHeight = photoImage.size.height * aspectRatio

            let photoImageRect = CGRect(
                x: (imageSize.width - newWidth) / 2,
                y: (imageSize.height - newHeight) / 2,
                width: newWidth,
                height: newHeight
            )

            photoImage.draw(in: photoImageRect, blendMode: .normal, alpha: 0.8)
        }

        // 반투명 밝은 회색 덮기
        let overlayRect = CGRect(origin: .zero, size: imageSize)
        context?.setFillColor(UIColor(white: 0.95, alpha: 0.4).cgColor)
        context?.fill(overlayRect)

        // 검정 테두리 그리기
        context?.setStrokeColor(UIColor.black.cgColor)
        context?.setLineWidth(30)
        context?.stroke(overlayRect)

        // 사진 그리기
        let imageRect = CGRect(x: padding, y: padding, width: inImage.size.width, height: inImage.size.height)
        inImage.draw(in: imageRect)

        // 텍스트 그리기
        let textRect = CGRect(x: padding, y: inImage.size.height + padding + textPadding, width: inImage.size.width, height: bottomPadding)

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = textAlignment

        let attributedString = NSAttributedString(string: text, attributes: [
            .font: textFont,
            .foregroundColor: textColor,
            .paragraphStyle: paragraphStyle
        ])

        attributedString.draw(in: textRect)

        // 최종 이미지 반환
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return newImage!
    }

    @IBAction func reTakePhoto(_ sender: UIButton) {

        guard let nav = navigationController,
              // 스토리보드 ID를 “ACameraViewController”로 미리 지정해 두세요
              let newVC = storyboard?.instantiateViewController(
                            withIdentifier: "ACameraViewController"
                          ) as? ACameraViewController
        else { return }

        // 현재 VC 자리(스택 마지막)를 새 인스턴스로 교체
        var stack = nav.viewControllers
        stack[stack.count - 1] = newVC
        nav.setViewControllers(stack, animated: false)     // - 애니메이션 off
    }

    @objc func savePhoto(_ sender: UIButton) {
        guard let image = imageView.image else {
            showAlert("저장 실패", "이미지가 없습니다.")
            return
        }

        // 🛠 PhotoKit 방식으로 직접 저장
        PHPhotoLibrary.requestAuthorization { status in
            if status == .authorized || status == .limited {
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }) { success, error in
                    DispatchQueue.main.async {
                        if success {
                            self.showAlert("저장 완료", "사진 앱에 저장되었습니다.")
                        } else {
                            self.showAlert("저장 실패", error?.localizedDescription ?? "알 수 없는 오류")
                        }
                    }
                }
            } else {
                DispatchQueue.main.async {
                    self.showAlert("권한 없음", "사진 저장 권한이 없습니다.")
                }
            }
        }
    }

    func showAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "확인", style: .default))
        self.present(alert, animated: true)
    }

    
    @objc func goToHome() {
        self.navigationController?.popToRootViewController(animated: true)
    }
    
    @objc func takePhoto() {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            if let _ = presentedViewController as? UIImagePickerController {
                // 이미 UIImagePickerController가 표시되어 있는 경우 다시 표시하지 않음
                return
            }
            
            imagePicker.sourceType = .camera
            present(imagePicker, animated: true, completion: nil)
        } else {
            let alert = UIAlertController(title: "카메라 사용 불가", message: "카메라를 사용할 수 없습니다.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "확인", style: .default, handler: nil))
            present(alert, animated: true, completion: nil)
        }
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true, completion: nil)
        // 기존 초기 버튼 숨기기
        if let initialButtons = self.view.viewWithTag(999) {
            initialButtons.removeFromSuperview()
        }
        //setupBottomButtons()
        //setupDetailButton()
        //setupMoreButton()

        // UI 다시 보이기
        self.imageView.isHidden = false
        self.label.isHidden = true
        //self.setupBottomButtons()
        //self.setupDetailButton()
        //self.setupMoreButton()

        
        guard let image = info[.originalImage] as? UIImage else {
            print("이미지를 받아오지 못했습니다.")
            return
        }
        
        // 원본 이미지 저장
        self.originalImage = image
        
        // 중앙을 기준으로 3000x3000 크기로 크롭
        let croppedImage = cropToCenter(image: image, targetSize: 3000)
        
        // 크롭된 이미지 저장
        self.croppedImage = croppedImage
        
        // `currentPhoto`에 크롭된 이미지 저장
        self.currentPhoto = croppedImage
        
        // 크롭한 이미지를 이미지뷰에 표시
        self.selectedImage = croppedImage
        self.imageView.image = croppedImage
        
        // 이미지 분류 시작
        classifyImage(image: croppedImage)
    }

    // 중앙을 기준으로 위와 아래에서 각각 동일한 크기를 크롭하는 함수
    func cropToCenter(image: UIImage, targetSize: CGFloat) -> UIImage {
        guard let cgImage = image.cgImage else {
            print("CGImage 변환 실패")
            return image
        }

        let originalHeight = CGFloat(cgImage.height)
        let originalWidth = CGFloat(cgImage.width)
        
        // 목표 크기를 넘지 않는 최소값을 사용하여 크기 설정
        let cropSize = min(targetSize, originalWidth, originalHeight)
        
        // 중앙에서 시작하는 크롭 위치 계산
        let cropX = (originalWidth - cropSize) / 2
        let cropY = (originalHeight - cropSize) / 2
        
        // 크롭할 영역 설정
        let cropRect = CGRect(x: cropX, y: cropY, width: cropSize, height: cropSize)
        
        // 이미지 크롭
        guard let croppedCGImage = cgImage.cropping(to: cropRect) else {
            print("이미지 크롭 실패")
            return image // 실패 시 원본 반환
        }
        
        // 크롭된 이미지 반환
        let croppedImage = UIImage(cgImage: croppedCGImage,
                                   scale: image.scale,
                                   orientation: image.imageOrientation)

        return croppedImage.resized(to: CGSize(width: targetSize, height: targetSize))
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true, completion: nil)
    }
    
    func loadJSONFromFile(named fileName: String) -> [String: Any]? {
        guard let path = Bundle.main.path(forResource: fileName, ofType: "json") else {
            print("JSON 파일을 찾을 수 없습니다: \(fileName).json")
            return nil
        }
        
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            return json
        } catch {
            print("JSON 파싱 실패: \(error.localizedDescription)")
            return nil
        }
    }
    
    func parseEditedText(_ text: String) -> String? {
        let pattern = #"(.+?)\("#
        let regex = try? NSRegularExpression(pattern: pattern, options: [])

        if let match = regex?.firstMatch(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count)) {
            let nsText = text as NSString
            let title = nsText.substring(with: match.range(at: 1))
            print("Parsed Title: \(title)")

            return title.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        print("Parsed Title: Failed")

        return nil
    }
    func findMngnoFromJSON(editedText: String, jsonFileName: String) -> String? {
        guard let jsonData = loadJSONFromFile(named: jsonFileName) else {
            print("JSON 데이터 로드 실패")
            return nil
        }

        guard let title = parseEditedText(editedText) else {
            print("텍스트에서 작품 제목 추출 실패")
            return nil
        }

        for (mngno, artwork) in jsonData {
                if let artworkDict = artwork as? [String: Any],
                   let jsonTitle = artworkDict["title"] as? String {
                    print("Checking \(jsonTitle) vs \(title)")
                    if jsonTitle == title {
                        print("Found matching artwork: \(mngno)")
                        return mngno
                    }
                }
            }
        print("일치하는 작품 없음")
        return nil
    }
}

extension UIButton {
    func centerVertically(padding: CGFloat = 4) {
        guard
          let imageSize  = imageView?.intrinsicContentSize,   // ← intrinsic 사용
          let titleLabel = titleLabel,
          let text       = titleLabel.text
        else { return }

        let titleSize = (text as NSString).size(
            withAttributes: [.font: titleLabel.font ?? .systemFont(ofSize: 17)])

        let totalHeight = imageSize.height + titleSize.height + padding

        imageEdgeInsets = UIEdgeInsets(
            top: -(totalHeight - imageSize.height),
            left: 0,
            bottom: 0,
            right: -titleSize.width)

        titleEdgeInsets = UIEdgeInsets(
            top: 0,
            left: -imageSize.width,
            bottom: -(totalHeight - titleSize.height),
            right: 0)

        // 🆕 가로 가운데용 인셋
        let horizontalInset = max(0, (bounds.width - max(imageSize.width, titleSize.width)) / 2)
        contentEdgeInsets = UIEdgeInsets(
            top: (totalHeight - imageSize.height),
            left: horizontalInset,
            bottom: titleSize.height,
            right: horizontalInset)
    }
}
