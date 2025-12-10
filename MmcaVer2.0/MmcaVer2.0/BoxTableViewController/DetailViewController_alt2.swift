import UIKit
import CoreBluetooth
import AVFoundation


protocol ChatVoiceSwitchingDelegate: AnyObject {
    func switchToVoice()
    func switchToChat()
}

class DetailViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, UIGestureRecognizerDelegate {
    var peripheral: CBPeripheral?
    var rssiValue: NSNumber?
    var deviceInfo: [String: (title: String, artist: String, size: String, material: String, description: String)] = [:]
    var selectedDeviceInfo: (title: String, artist: String, size: String, material: String, description: String)?
    var selectedDeviceKey: String = ""
    let tableView = UITableView()
    var messages: [String] = []
    var isPlaying = false
    var playButton: UIButton!
    var chatButton: UIButton! // 채팅 버튼을 선언합니다.
    var audioPlayer: AVAudioPlayer? // 오디오 플레이어를 클래스 속성으로 선언
    var progressLayer = CAShapeLayer()
    var timer: Timer? // 진행 바 업데이트용 타이머
    var currentPlaybackTime: TimeInterval = 0.0

    func playAudio(for id: String) {
        let mp3FileName = "S\(id)"
        if let url = Bundle.main.url(forResource: mp3FileName, withExtension: "mp3") {
            print("MP3 파일 경로: \(url)")
            do {
                audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer?.prepareToPlay()
                audioPlayer?.play()
                print("오디오 재생 시작")  // 재생 성공 여부를 로그로 확인
            } catch {
                print("오디오 플레이어 초기화 오류: \(error.localizedDescription)")
            }
        } else {
            print("MP3 파일을 찾을 수 없습니다: \(mp3FileName)")
        }
    }
    
    // MARK: - Reusable child view controllers (created only once)
    private lazy var voiceVC: VoiceViewController = {
        let vc = VoiceViewController()
        vc.delegate = self          // DetailVC will receive callbacks
        return vc
    }()

    private lazy var chatVC: ChatViewController = {
        let vc = ChatViewController()
        vc.delegate = self
        return vc
    }()

    private var didPresentInitial = false   // guard flag


    override func viewDidLoad() {
        super.viewDidLoad()
        
        // AVAudioSession 설정
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .mixWithOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("오디오 세션 활성화 오류: \(error.localizedDescription)")
        }
        
        // 테이블 뷰 설정
        tableView.separatorStyle = .none
        tableView.frame = CGRect(x: 0, y: 0, width: self.view.bounds.width, height: self.view.bounds.height)
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ChatCell")
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(tableView)
        
        // 데이터 설정
        if let peripheral = peripheral, let _ = rssiValue, let info = deviceInfo[peripheral.name ?? ""] {
            messages = [
                info.title,
                "\(info.artist), \(info.size), \(info.material)",
                info.description
            ]
        } else if let selectedDeviceInfo = selectedDeviceInfo {
            // selectedDeviceInfo가 nil일 경우 사용
            messages = [
                selectedDeviceInfo.title,
                "\(selectedDeviceInfo.artist), \(selectedDeviceInfo.size), \(selectedDeviceInfo.material)",
                selectedDeviceInfo.description
            ]
        } else {
            // deviceInfo가 비어있을 경우 기본값 설정
            messages = [
                "정보가 없습니다.",
                "아티스트 정보가 없습니다.",
                "크기 및 재료 정보가 없습니다."
            ]
        }
        // "AI도슨트와 채팅하기" 버튼 설정
        setupChatButton()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // 자동으로 토글 재생/일시정지 호출
        togglePlayPause() // 호출하여 한 번 눌리게 합니다.
        togglePlayPause() // 호출하여 한 번 눌리게 합니다.
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        // 뷰가 사라질 때 오디오 정지
        if isPlaying {
            audioPlayer?.stop() // 오디오 정지
            isPlaying = false // 재생 상태 업데이트
            playButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal) // 버튼 아이콘 업데이트
            stopTimer() // 타이머 중지
        }
    }
    
    // 테이블 뷰 섹션 설정
    func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }
    
    // 테이블 뷰 셀 개수 설정
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 4 // 이미지 셀 + 3 데이터 셀
    }
    
    // 테이블 뷰 셀 설정
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ChatCell", for: indexPath)
        
        // 첫 번째 셀: 원형 이미지 + 진행 바 + 재생 버튼
        if indexPath.row == 0 {
            let imageViewSize: CGFloat = 220
            let centerX = cell.contentView.frame.width / 2 - imageViewSize / 2
            
            // 원형 이미지 뷰 설정
            let imageView = UIImageView(frame: CGRect(x: centerX, y: 10, width: imageViewSize, height: imageViewSize))
            imageView.layer.cornerRadius = imageViewSize / 2
            imageView.clipsToBounds = true
            imageView.image = UIImage(named: (peripheral?.name ?? selectedDeviceKey))
            imageView.contentMode = .scaleAspectFit
            cell.contentView.addSubview(imageView)
            
            // 원형 진행 바 추가
            let center = CGPoint(x: cell.contentView.frame.width / 2, y: imageViewSize / 2 + 10)
            let circularPath = UIBezierPath(arcCenter: center, radius: imageViewSize / 2 + 20, startAngle: -CGFloat.pi / 2, endAngle: 1.5 * CGFloat.pi, clockwise: true)
            progressLayer.path = circularPath.cgPath
            progressLayer.strokeColor = UIColor.black.cgColor
            progressLayer.lineWidth = 5
            progressLayer.fillColor = UIColor.clear.cgColor
            progressLayer.lineCap = .round
            progressLayer.strokeEnd = 0 // 초기 진행률 0
            cell.contentView.layer.addSublayer(progressLayer)
            
            // 5초 뒤로 가는 버튼 추가 (좌측)
            let backwardButton = UIButton(frame: CGRect(x: 0, y: 10, width: imageViewSize / 2, height: imageViewSize / 2))
            backwardButton.setImage(UIImage(systemName: "gobackward.5"), for: .normal)
            backwardButton.tintColor = .lightGray // 회색으로 변경
            backwardButton.transform = CGAffineTransform(scaleX: 2, y: 2) // 이미지 크기를 3배로 확대
            backwardButton.center = CGPoint(x: cell.contentView.frame.width / 2 - 160, y: imageViewSize / 2 + 10)
            backwardButton.addTarget(self, action: #selector(skipBackward), for: .touchUpInside)
            cell.contentView.addSubview(backwardButton)

            // 5초 앞으로 가는 버튼 추가 (우측)
            let forwardButton = UIButton(frame: CGRect(x: 0, y: 10, width: imageViewSize / 2, height: imageViewSize / 2))
            forwardButton.setImage(UIImage(systemName: "goforward.5"), for: .normal)
            forwardButton.tintColor = .lightGray // 회색으로 변경
            forwardButton.transform = CGAffineTransform(scaleX: 2, y: 2) // 이미지 크기를 3배로 확대
            forwardButton.center = CGPoint(x: cell.contentView.frame.width / 2 + 160, y: imageViewSize / 2 + 10)
            forwardButton.addTarget(self, action: #selector(skipForward), for: .touchUpInside)
            cell.contentView.addSubview(forwardButton)
            cell.contentView.addSubview(forwardButton)

            // 재생 버튼 (중앙)
            playButton = UIButton(frame: CGRect(x: centerX, y: 10, width: imageViewSize / 3, height: imageViewSize / 3))
            playButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
            playButton.tintColor = UIColor(white: 1.0, alpha: 0.7)
            playButton.transform = CGAffineTransform(scaleX: 3, y: 3)
            playButton.center = CGPoint(x: cell.contentView.frame.width / 2, y: imageViewSize / 2 + 10)
            playButton.addTarget(self, action: #selector(togglePlayPause), for: .touchUpInside)
            cell.contentView.addSubview(playButton)

        // 두 번째 셀: Title과 Artist
        } else if indexPath.row == 1 {
            cell.textLabel?.text = messages[0] // Title, Artist
            cell.textLabel?.font = UIFont.boldSystemFont(ofSize: 20)
            cell.textLabel?.textAlignment = .center
            
        // 세 번째 셀: Size와 Material
        } else if indexPath.row == 2 {
            cell.textLabel?.text = messages[1] // Size, Material
            cell.textLabel?.font = UIFont.systemFont(ofSize: 14)
            cell.textLabel?.textAlignment = .center
        
        // 네 번째 셀: Description
        } else if indexPath.row == 3 {
            let descriptionContainer = UIScrollView() // 스크롤 가능하도록 UIScrollView 추가
            descriptionContainer.translatesAutoresizingMaskIntoConstraints = false
            descriptionContainer.showsVerticalScrollIndicator = true // 스크롤 바 표시
            descriptionContainer.isScrollEnabled = false // 기본적으로 스크롤 비활성화

            let descriptionLabel = UILabel()
            descriptionLabel.text = messages[2] // Description
            descriptionLabel.font = UIFont.systemFont(ofSize: 16)
            descriptionLabel.numberOfLines = 0
            descriptionLabel.textAlignment = .justified
            descriptionLabel.lineBreakMode = .byWordWrapping
            descriptionLabel.translatesAutoresizingMaskIntoConstraints = false

            cell.contentView.addSubview(descriptionContainer)
            descriptionContainer.addSubview(descriptionLabel)

            // Auto Layout 제약 조건 설정
            NSLayoutConstraint.activate([
                descriptionContainer.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 40),
                descriptionContainer.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -40),
                descriptionContainer.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 10),
                descriptionContainer.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: 10),
                
                descriptionContainer.heightAnchor.constraint(equalToConstant: 170), // 고정 크기 설정

                descriptionLabel.leadingAnchor.constraint(equalTo: descriptionContainer.leadingAnchor),
                descriptionLabel.trailingAnchor.constraint(equalTo: descriptionContainer.trailingAnchor),
                descriptionLabel.topAnchor.constraint(equalTo: descriptionContainer.topAnchor),
                descriptionLabel.widthAnchor.constraint(equalTo: descriptionContainer.widthAnchor) // 가로 크기 고정
            ])

            // 설명 길이에 따라 스크롤 활성화 여부 결정
            DispatchQueue.main.async {
                let contentHeight = descriptionLabel.sizeThatFits(CGSize(width: descriptionContainer.frame.width, height: CGFloat.greatestFiniteMagnitude)).height
                if contentHeight > 200 { // 200 이상이면 스크롤 가능하도록 설정
                    descriptionContainer.isScrollEnabled = true
                    descriptionContainer.contentSize = CGSize(width: descriptionContainer.frame.width, height: contentHeight)
                }
            }
        }

        if indexPath.row == 1 {
             let lightGrayBox = UIView(frame: CGRect(x: 20, y: 0, width: tableView.frame.width - 40, height: 290)) // 높이는 2, 3, 4번째 셀을 감싸도록 조정
             lightGrayBox.backgroundColor = UIColor.lightGray.withAlphaComponent(0.2)
             lightGrayBox.layer.cornerRadius = 10 // 모서리 둥글게
             lightGrayBox.clipsToBounds = true
             cell.contentView.addSubview(lightGrayBox) // 박스를 셀의 contentView에 추가
             cell.sendSubviewToBack(lightGrayBox) // 박스를 가장 뒤로 보냄
         }
        return cell
    }
    
    // 테이블 셀 높이 설정
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if indexPath.row == 0 {
            return 260 // 첫 번째 셀의 높이 설정
        } else {
            return UITableView.automaticDimension
        }
    }

    @objc func togglePlayPause() {
        if isPlaying {
            // 일시정지 시 현재 진행 시간 저장
            currentPlaybackTime = audioPlayer?.currentTime ?? 0.0
            audioPlayer?.pause()
            playButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
            stopTimer()
        } else {
            // 재생 시 저장된 시간부터 재생
            if let peripheralName = peripheral?.name ?? selectedDeviceKey as String? {
                if audioPlayer == nil {
                    playAudio(for: peripheralName) // 처음 재생 시
                }
                audioPlayer?.currentTime = currentPlaybackTime // 진행률 복원
                audioPlayer?.play()
            }
            playButton.setImage(UIImage(systemName: "pause.circle.fill"), for: .normal)
            startTimer()
        }
        isPlaying.toggle()
    }

    @objc func skipBackward() {
        // 현재 시간이 5초 이상일 경우에만 뒤로 이동
        if let player = audioPlayer {
            currentPlaybackTime = max(currentPlaybackTime - 4, 0) // 현재 시간을 5초 뒤로
            player.currentTime = currentPlaybackTime // player의 currentTime 업데이트
            updateProgress() // 진행 바 업데이트
        }
    }

    @objc func skipForward() {
        if let player = audioPlayer {
            currentPlaybackTime = min(currentPlaybackTime + 4, player.duration) // 현재 시간에서 5초 앞으로
            player.currentTime = currentPlaybackTime // player의 currentTime 업데이트
            updateProgress() // 진행 바 업데이트
        }
    }

    // 타이머 시작
    func startTimer() {
        timer = Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(updateProgress), userInfo: nil, repeats: true)
    }

    // 타이머 중지
    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // 진행 상황 업데이트
    @objc func updateProgress() {
        guard let player = audioPlayer else { return }
        let progress = player.currentTime / player.duration
//        print("진행률: \(progress)")  // 진행률 로그로 확인
        progressLayer.strokeEnd = CGFloat(progress)
    }

    // Chat 버튼 관련 함수
    @objc func chatButtonTapped() {
        // 뷰가 사라질 때 오디오 정지
        if isPlaying {
            audioPlayer?.stop() // 오디오 정지
            isPlaying = false // 재생 상태 업데이트
            playButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal) // 버튼 아이콘 업데이트
            stopTimer() // 타이머 중지
        }
        let voiceVC = VoiceViewController()
        voiceVC.mngno = peripheral?.name
        let navController = UINavigationController(rootViewController: voiceVC)
        navController.modalPresentationStyle = .formSheet
        navController.preferredContentSize = CGSize(width: 600, height: 800)
        self.present(navController, animated: true, completion: nil)
    }

    // 기존에 있던 함수들 (setupChatButton, addShadowAnimation, resizeImage, setupTapGesture) 유지
    func setupChatButton() {
        chatButton = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        
        var attributedTitle = AttributedString("")
        attributedTitle.font = .boldSystemFont(ofSize: 14)
        attributedTitle.foregroundColor = .black
        config.attributedTitle = attributedTitle
        
        if let logoImage = UIImage(named: "AIDlogo")?.withRenderingMode(.alwaysOriginal) {
            let resizedImage = resizeImage(image: logoImage, targetSize: CGSize(width: 160, height: 160))
            config.image = resizedImage
        }
        config.imagePadding = 10
        config.imagePlacement = .top
        config.baseForegroundColor = .darkGray
        chatButton.configuration = config
        chatButton.translatesAutoresizingMaskIntoConstraints = false
        chatButton.addTarget(self, action: #selector(chatButtonTapped), for: .touchUpInside)
        
        self.view.addSubview(chatButton)
        NSLayoutConstraint.activate([
            chatButton.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
            chatButton.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -40),
            chatButton.widthAnchor.constraint(equalToConstant: 250),
            chatButton.heightAnchor.constraint(equalToConstant: 80)
        ])
        
        addShadowAnimation()
    }

    private func addShadowAnimation() {
        chatButton.layer.shadowColor = UIColor.black.cgColor
        chatButton.layer.shadowOpacity = 0.8
        chatButton.layer.shadowOffset = CGSize(width: 5, height: 5)
        chatButton.layer.shadowRadius = 10
        
        let shadowAnimation = CABasicAnimation(keyPath: "shadowRadius")
        shadowAnimation.fromValue = 5
        shadowAnimation.toValue = 15
        shadowAnimation.duration = 1
        shadowAnimation.autoreverses = true
        shadowAnimation.repeatCount = .infinity
        chatButton.layer.add(shadowAnimation, forKey: "shadowPulse")
        
        chatButton.titleLabel?.layer.shadowColor = UIColor.black.cgColor
        chatButton.titleLabel?.layer.shadowOpacity = 0.7
        chatButton.titleLabel?.layer.shadowOffset = CGSize(width: 2, height: 2)
        chatButton.titleLabel?.layer.shadowRadius = 4
    }

    func resizeImage(image: UIImage, targetSize: CGSize) -> UIImage {
        let size = image.size
        let widthRatio  = targetSize.width  / size.width
        let heightRatio = targetSize.height / size.height
        var newSize: CGSize
        if(widthRatio > heightRatio) {
            newSize = CGSize(width: size.width * heightRatio, height: size.height * heightRatio)
        } else {
            newSize = CGSize(width: size.width * widthRatio, height: size.height * widthRatio)
        }
        
        let rect = CGRect(origin: .zero, size: newSize)
        UIGraphicsBeginImageContextWithOptions(newSize, false, UIScreen.main.scale)
        image.draw(in: rect)
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return newImage!
    }

}
