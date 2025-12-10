
/* 내 주위 소장품 블루투스 연동된 리스트가 뜸 */
import UIKit
import CoreBluetooth
import AVFoundation

class InfoViewController: UIViewController, CBCentralManagerDelegate, UITableViewDataSource, UITableViewDelegate, UIGestureRecognizerDelegate {

    
    // MARK: - Map overlay UI
    private var mapButton: UIButton!
    private var overlayView: UIView?           // dimmed background
    private var mapImageView: UIImageView?     // map image
    private var closeButton: UIButton?         // X button

    
    // MARK: - Sound state
    private var nearPlayer: AVAudioPlayer?
    /// Current set of UUIDs that are showing the "nearby" badge (usually 0 or 1)
    private var currentBadgeIDs = Set<UUID>()

    var centralManager: CBCentralManager!
    var discoveredPeripherals: [CBPeripheral] = []
    var rssiValues: [CBPeripheral: NSNumber] = [:]
    var refreshProgressBar = UIProgressView(progressViewStyle: .default)
    var progressTimer: Timer?
    var lastRefreshTime = Date()
    var smoothedRSSIValues: [CBPeripheral: Double] = [:]
    var rssiRankLabel = UILabel()
    var fixedSlots: [CBPeripheral?] = [nil, nil]  // 고정된 2개 슬롯

    // “가까움(−90 dBm 이상)” 표시용, “가장 강한 하나” 표시용
    var strongProximityIDs = Set<UUID>()   // 가까운 것들(−90 이상)
    var strongestID: UUID?                 // 가장 강한 하나(가장 크게 표시)

    // 임계값
    let hideThreshold = -95.0              // 이보다 약하면 숨김
    let strongThreshold = -90.0            // 이 이상이면 “가까움”

    
    let rssiSmoothingAlpha: Double = 0.7  // 반응 속도 조절 (정확 0.1 ~ 0.9 빠름)

    
    let allowedDeviceNames: [String] = [
        "f03956", // 1. 미륵불
        "f06685", // 2. 번역된 도자기
        "f08164", // 3. 내일의 꽃
        "f05301", // 4. 말
        "f04027", // 5. 관계항
        "f07541", // 6. 생각하는 사람
        "f07812", // 7. 트리
        "f04423", // 8. 비상
        "f02107"  // 9. 개미 라후루미
    ]
    
    let rssiCorrectionMap: [String: Double] = [
        "f03956": -1.0,
        "f06685": -3.0,
        "f08164": -0.0,
        "f05301": -1.0,
        "f04027": -4.0,
        "f07541": -0.5,
        "f07812": -1.0,
        "f04423": -0.0,
        "f02107": -3.0
    ]

    
    // deviceInfo를 JSON에서 로드하도록 변경
    var deviceInfo: [String: (title: String, artist: String, size: String, material: String, description: String)] = [:]
    
    let tableView = UITableView()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        centralManager = CBCentralManager(delegate: self, queue: nil)
        self.title = "내 주위 소장품"
        
        tableView.separatorStyle = .none
        tableView.frame = CGRect(x: 0, y: 160, width: self.view.bounds.width, height: self.view.bounds.height - 160)
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.delegate = self
        tableView.dataSource = self
        self.view.addSubview(tableView)
        
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        
        // JSON 파일에서 데이터 불러오기
        loadDeviceInfo()
        setupRefreshProgressBar()
        startProgressBarTimer()
        
        rssiRankLabel.numberOfLines = 0
        rssiRankLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        rssiRankLabel.textColor = .darkGray
        rssiRankLabel.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(rssiRankLabel)

        NSLayoutConstraint.activate([
            rssiRankLabel.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 20),
            rssiRankLabel.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -20),
            rssiRankLabel.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])
        
        setupMapButton()

        // Prevent table rows from being hidden under the bottom button
        tableView.contentInset.bottom = 110
        tableView.scrollIndicatorInsets.bottom = 110

    }
    
    func setupRefreshProgressBar() {
        refreshProgressBar.translatesAutoresizingMaskIntoConstraints = false
        refreshProgressBar.trackTintColor = UIColor.lightGray.withAlphaComponent(0.3)
        refreshProgressBar.progressTintColor = UIColor.systemGray
        refreshProgressBar.progress = 0.0

        self.view.addSubview(refreshProgressBar)

        NSLayoutConstraint.activate([
            refreshProgressBar.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor, constant: 5),
            refreshProgressBar.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -20),
            refreshProgressBar.widthAnchor.constraint(equalToConstant: 60),
            refreshProgressBar.heightAnchor.constraint(equalToConstant: 4)
        ])
    }

    func startProgressBarTimer() {
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let elapsed = Date().timeIntervalSince(self.lastRefreshTime)
            let progress = Float(min(elapsed / 2.0, 1.0))
            self.refreshProgressBar.setProgress(progress, animated: true)

            if elapsed >= 2.0 { //n 초주기 업데이트
                self.refreshProgressBar.setProgress(0.0, animated: false)
                self.lastRefreshTime = Date()
                self.sortAndFilterPeripherals()
                self.animateTableUpdate()
            }
        }
    }

    
    func loadDeviceInfo() {
        if let url = Bundle.main.url(forResource: "deviceInfo", withExtension: "json") {
            do {
                let data = try Data(contentsOf: url)
                let jsonObject = try JSONSerialization.jsonObject(with: data, options: []) as? [String: [String: String]]
                
                if let json = jsonObject {
                    for (key, value) in json {
                        if let mngno = value["mngno"],
                           let title = value["title"],
                           let artist = value["artist"],
                           let size = value["size"],
                           let material = value["material"],
                           let description = value["description"] {
                            deviceInfo[key] = (title, artist, size, material, description)
                        }
                    }
                }
            } catch {
                print("Failed to load JSON: \(error)")
            }
        }
    }

    
    func setupCustomNavigationButton() {
        // 홈 버튼과 chevron.left 이미지 추가
        let homeChevron = UIBarButtonItem(image: UIImage(systemName: "chevron.left"), style: .plain, target: self, action: #selector(goToHome))
        let homeButton = createCustomButton(title: " 홈 ", image: nil, action: #selector(goToHome))
        let customHomeButton = UIBarButtonItem(customView: homeButton)
        
        self.navigationItem.leftBarButtonItems = [homeChevron, customHomeButton]
    }
    
    func createCustomButton(title: String, image: String?, action: Selector) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.title = title
        config.baseForegroundColor = .black
        config.background.backgroundColor = .white
        config.background.strokeColor = .gray
        config.background.strokeWidth = 1
        config.background.cornerRadius = 5
        config.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 7, bottom: 5, trailing: 7)
        
        let button = UIButton(configuration: config, primaryAction: nil)
        if let imageName = image {
            button.setImage(UIImage(systemName: imageName), for: .normal)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
        
        return button
    }
    
    func truncateTitle(_ title: String) -> String {
        let maxLength = 7
        if title.count > maxLength {
            let truncated = title.prefix(maxLength - 3)
            return "\(truncated)..."
        } else {
            return title
        }
    }

    // CBCentralManagerDelegate 프로토콜 메소드 - 블루투스 상태 업데이트 시 호출
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            // 블루투스가 켜져 있으면 주변 기기 스캔 시작
            let options = [CBCentralManagerScanOptionAllowDuplicatesKey: true] as [String: Any]
            central.scanForPeripherals(withServices: nil, options: options)
        } else {
            // 블루투스가 켜져 있지 않은 경우 추가 처리
        }
    }
    
    // CBCentralManagerDelegate 프로토콜 메소드 - 주변 기기 발견 시 호출
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        guard let peripheralName = peripheral.name, !peripheralName.isEmpty else { return }

        if !allowedDeviceNames.contains(peripheralName) {
            return
        }

        if RSSI.doubleValue < hideThreshold {
            // 너무 약하면 목록/맵에서 제거
            if let index = discoveredPeripherals.firstIndex(of: peripheral) {
                discoveredPeripherals.remove(at: index)
            }
            rssiValues.removeValue(forKey: peripheral)
            smoothedRSSIValues.removeValue(forKey: peripheral)
            return
        }

        if !discoveredPeripherals.contains(peripheral) {
            discoveredPeripherals.append(peripheral)
        }

        // Smooth RSSI update
        let previousSmoothed = smoothedRSSIValues[peripheral] ?? RSSI.doubleValue
        let correction = rssiCorrectionMap[peripheral.name ?? ""] ?? 0.0
        let correctedRSSI = RSSI.doubleValue + correction

        let updatedSmoothed = (1 - rssiSmoothingAlpha) * previousSmoothed + rssiSmoothingAlpha * correctedRSSI

        smoothedRSSIValues[peripheral] = updatedSmoothed

        rssiValues[peripheral] = RSSI  // 그냥 RSSI 보관
    }

    
    // 기존 discoveredPeripherals는 순서 보존을 위한 3개 슬롯으로 작동
    func sortAndFilterPeripherals() {
        // 1) 후보 구성: 허용 이름 & −95 이상(너무 약하면 숨김)
        let candidates = smoothedRSSIValues
            .filter { allowedDeviceNames.contains($0.key.name ?? "") } // 허용된 이름만
            .filter { $0.value >= hideThreshold }                       // −95 미만은 숨김
            .sorted { $0.value > $1.value }                             // 강한 순 정렬

        // 2) 근접 그룹 분리: −90 이상은 “가까움”
        let strong = candidates.filter { $0.value >= strongThreshold }
        let normal = candidates.filter { $0.value < strongThreshold }

        // 3) 최종 노출 순서: 가까움 먼저 → 나머지, 최대 2개
        let ordered = (strong + normal).prefix(2).map { $0.key }

        // 4) 슬롯 안정성 유지 로직 삭제하고, 강한 순서대로 바로 채움  ← [교체]
        var newFixedSlots = [CBPeripheral?](repeating: nil, count: 2)
        for (i, p) in ordered.enumerated() {
            if i < 2 { newFixedSlots[i] = p }
        }

        // 5) 저장 및 테이블 데이터 갱신
        fixedSlots = newFixedSlots
        discoveredPeripherals = fixedSlots.compactMap { $0 }

        // 6) 셀 강조를 위한 플래그 갱신(−90 이상은 “가까움”, 그 중 가장 강한 하나)
        strongProximityIDs = Set(strong.map { $0.key.identifier })
        strongestID = strong.first?.key.identifier

        // >>> ADD: Play Near.mp3 only when a new "badge" appears
        // Determine which IDs should show the "nearby" badge right now (max 1)
        var newBadgeIDs = Set<UUID>()
        if let sid = strongestID, strongProximityIDs.contains(sid) {
            newBadgeIDs.insert(sid)
        }

        // Compute entering badge IDs (newly badged this tick)
        let entering = newBadgeIDs.subtracting(currentBadgeIDs)

        // Update current set before playing (to avoid double triggers in the same tick)
        currentBadgeIDs = newBadgeIDs

        // If any ID just entered the "nearby/strongest" state, play sound once
        if !entering.isEmpty {
            playNearSoundOnce()
        }

        // 7) (디버깅) RSSI 순위 라벨
        var rankText = "RSSI Rank:\n"
        for (i, entry) in smoothedRSSIValues
            .sorted(by: { $0.value > $1.value })
            .prefix(9)
            .enumerated() {
            let id = entry.key.name ?? "Unknown"
            let title = deviceInfo[id]?.title ?? "(no title)"
            let rssi = Int(entry.value)
            rankText += "\(i + 1). \(title) (\(id)): \(rssi) dBm\n"
        }
        //디버깅 하고싶으면 해제
        //rssiRankLabel.text = rankText
    }

    func animateTableUpdate() {
        UIView.transition(with: tableView,
                          duration: 0.3,
                          options: [.transitionCrossDissolve, .allowUserInteraction],
                          animations: {
                              self.tableView.reloadData()
                          },
                          completion: nil)
    }

    // UITableViewDataSource 프로토콜 메소드 - 섹션 수 반환
    func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }
    
    // UITableViewDataSource 프로토콜 메소드 - 주변 기기 수 반환
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let named = discoveredPeripherals.filter { allowedDeviceNames.contains($0.name ?? "") }
        return min(named.count, 2)   // 최대 2개
    }
    
    // UITableViewDataSource 프로토콜 메소드 - 테이블 뷰 셀 반환
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        // ⬇︎ 기존 dequeue 라인 유지(커스텀 셀 안 쓰고 그대로 카드 UI 구성)
        let namedPeripherals = discoveredPeripherals.filter { allowedDeviceNames.contains($0.name ?? "") }
        let cell = tableView.dequeueReusableCell(withIdentifier: "BLECell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "BLECell")
        cell.selectionStyle = .none

        // ⬇︎ 재사용 서브뷰 제거 (유지)
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        // ⬇︎ 카드 컨테이너
        let containerView = UIView()
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.backgroundColor = UIColor.lightGray.withAlphaComponent(0.25)
        containerView.layer.cornerRadius = 10
        containerView.layer.masksToBounds = true
        cell.contentView.addSubview(containerView)

        NSLayoutConstraint.activate([
            containerView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 20),
            containerView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -20),
            containerView.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 15),
            containerView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: 0)
        ])

        // ⬇︎ 현재 주변 기기 + 근접 상태 판단(여기가 핵심 추가)
        let peripheral = namedPeripherals[indexPath.row]
        let peripheralName = peripheral.name ?? ""
        let isStrong = strongProximityIDs.contains(peripheral.identifier)         // −90 dBm 이상인지
        let isPrimary = (strongestID == peripheral.identifier)                    // 가까운 애들 중 최강인지

        // ⬇︎ 이미지/타이틀 크기: 일반 / 가까움 / 최가까움
        let baseImageSize: CGFloat = 90
        let strongImageSize: CGFloat = 110
        let strongestImageSize: CGFloat = 150
        let imageSize: CGFloat = isStrong ? (isPrimary ? strongestImageSize : strongImageSize) : baseImageSize

        let baseTitleFont = UIFont.boldSystemFont(ofSize: 17)
        let strongTitleFont = UIFont.boldSystemFont(ofSize: 19)
        let strongestTitleFont = UIFont.boldSystemFont(ofSize: 21)
        let titleFont = isStrong ? (isPrimary ? strongestTitleFont : strongTitleFont) : baseTitleFont

        // ⬇︎ 카드 강조(보더/배경)
        if isStrong {
            containerView.layer.borderWidth = 0
            containerView.layer.borderColor = UIColor.systemBlue.withAlphaComponent(isPrimary ? 0.7 : 0.4).cgColor
            containerView.backgroundColor = UIColor.systemGray5
        } else {
            containerView.layer.borderWidth = 0
            containerView.layer.borderColor = UIColor.clear.cgColor
            containerView.backgroundColor = UIColor.lightGray.withAlphaComponent(0.25)
        }

        // ⬇︎ 이미지(이름 폴백 적용)
        let imgName = (UIImage(named: peripheralName) != nil) ? peripheralName : "EmptyQuestionMark"
        let imageView = UIImageView(image: UIImage(named: imgName))
        imageView.layer.cornerRadius = 10
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(imageView)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 10),
            imageView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 10),
            // ⬇︎ 여기 두 줄이 “90 고정”이 아니라 상태별 imageSize로 바뀐 부분
            imageView.widthAnchor.constraint(equalToConstant: imageSize),
            imageView.heightAnchor.constraint(equalToConstant: imageSize)
        ])

        // ⬇︎ 작품 메타
        let info = deviceInfo[peripheralName]

        if let info = info {
            // 제목
            let titleLabel = UILabel()
            titleLabel.text = info.title
            titleLabel.font = titleFont   // ⬅︎ 상태별 폰트 적용(여기 수정 포인트)
            titleLabel.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview(titleLabel)

            NSLayoutConstraint.activate([
                titleLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
                titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 30),
                titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -10)
            ])

            // 작가
            let detailLabel = UILabel()
            detailLabel.text = "\(info.artist)"
            detailLabel.font = UIFont.systemFont(ofSize: 14)
            detailLabel.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview(detailLabel)

            NSLayoutConstraint.activate([
                detailLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
                detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 0),
                detailLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20)
            ])

            // 사이즈/재질  ⬅︎ **겹침 버그 수정 포인트**: topAnchor를 titleLabel → detailLabel로 변경
            let detailLabel2 = UILabel()
            detailLabel2.text = "\(info.size), \(info.material)"
            detailLabel2.font = UIFont.systemFont(ofSize: 14)
            detailLabel2.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview(detailLabel2)

            NSLayoutConstraint.activate([
                detailLabel2.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
                detailLabel2.topAnchor.constraint(equalTo: detailLabel.bottomAnchor, constant: 0),
                detailLabel2.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20)
            ])

            // ⬇︎ “가까움” 배지(가까운 경우에만 추가)
            if isStrong && isPrimary {
                let badgeLabel = UILabel()
                badgeLabel.text = "  소장품이 근처에 있어요!  "
                badgeLabel.font = UIFont.boldSystemFont(ofSize: 12)
                badgeLabel.textColor = .white
                badgeLabel.backgroundColor = .systemBlue
                badgeLabel.layer.cornerRadius = 10
                badgeLabel.clipsToBounds = true
                badgeLabel.translatesAutoresizingMaskIntoConstraints = false
                containerView.addSubview(badgeLabel)

                NSLayoutConstraint.activate([
                    badgeLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
                    badgeLabel.topAnchor.constraint(equalTo: detailLabel2.bottomAnchor, constant: 6),
                    badgeLabel.heightAnchor.constraint(equalToConstant: 20)
                ])
            } else {
                // 일반 모드에서는 컨테이너 하단 여백만 보장
                NSLayoutConstraint.activate([
                    detailLabel2.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -10)
                ])
            }
        } else {
            // 메타 없을 때 기본 라벨(거의 사용 안 할 거라 간단히)
            cell.textLabel?.text = peripheralName
            cell.detailTextLabel?.text = "RSSI: \(rssiValues[peripheral] ?? 0)"
        }

        return cell
    }

    // UITableViewDelegate 프로토콜 메소드 - 셀 높이 반환
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        // ⬇︎ 상태별로 높이 다르게(애니메이션 없음)
        let named = discoveredPeripherals.filter { allowedDeviceNames.contains($0.name ?? "") }
        let p = named[indexPath.row]
        let id = p.identifier
        let isStrong = strongProximityIDs.contains(id)
        let isPrimary = (strongestID == id)

        if isStrong {
            return isPrimary ? 190 : 145   // 최가까움 더 큼
        } else {
            return 125                     // 기본
        }
    }

    
    // UITableViewDelegate 프로토콜 메소드 - 셀 선택 시 호출
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        // DetailViewController 인스턴스 생성
        let detailVC = DetailViewController()
        
        // 선택된 주변 기기 정보 전달
        let namedPeripherals = discoveredPeripherals.filter { allowedDeviceNames.contains($0.name ?? "") }
        let selectedPeripheral = namedPeripherals[indexPath.row]
        detailVC.peripheral = selectedPeripheral // 선택된 주변 기기를 DetailViewController에 전달
        detailVC.rssiValue = rssiValues[selectedPeripheral] ?? 0 // 선택된 주변 기기의 RSSI 값을 전달
        detailVC.deviceInfo = deviceInfo // deviceInfo 딕셔너리를 DetailViewController로 전달
        // DetailViewController로 전환
        self.navigationController?.pushViewController(detailVC, animated: true)
    }
    @objc func goToHome() {
        self.navigationController?.popToRootViewController(animated: true)
    }
    
    /// Play "Near.mp3" exactly once per entry into the primary-near state.
    private func playNearSoundOnce() {
        // Get file URL
        guard let url = Bundle.main.url(forResource: "Near", withExtension: "mp3") else {
            print("Near.mp3 not found in bundle")
            return
        }
        do {
            // Prepare and play
            nearPlayer = try AVAudioPlayer(contentsOf: url)
            nearPlayer?.prepareToPlay()
            nearPlayer?.play()
        } catch {
            print("Failed to play Near.mp3: \(error)")
        }
    }
    
    // MARK: - Bottom map button
    private func setupMapButton() {
        // Create button
        mapButton = UIButton(type: .system)
        mapButton.translatesAutoresizingMaskIntoConstraints = false
        // Style (dark on light; tweak to your theme)
        mapButton.setTitle("소장품 지도 보기", for: .normal)
        mapButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        mapButton.backgroundColor = .white
        mapButton.setTitleColor(.black, for: .normal)
        mapButton.layer.cornerRadius = 10
        mapButton.layer.borderWidth = 1
        mapButton.layer.borderColor = UIColor.gray.withAlphaComponent(0.4).cgColor
        mapButton.layer.shadowColor = UIColor.black.cgColor
        mapButton.layer.shadowOpacity = 0.1
        mapButton.layer.shadowRadius = 6
        mapButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        mapButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 20, bottom: 8, right: 20)

        // Action
        mapButton.addTarget(self, action: #selector(didTapMapButton), for: .touchUpInside)

        view.addSubview(mapButton)

        // Pin to bottom-safe area, centered; height ~36
        NSLayoutConstraint.activate([
            mapButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            mapButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            mapButton.heightAnchor.constraint(equalToConstant: 44),
            mapButton.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            mapButton.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20)
        ])
    }

    @objc private func didTapMapButton() {
        showMapOverlay()
    }

    // MARK: - Overlay
    private func showMapOverlay() {
        guard overlayView == nil else { return } // already shown

        // 1) Dimmed background
        let overlay = UIView(frame: view.bounds)
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        overlay.alpha = 0.0

        // Tap outside to dismiss
        let bgTap = UITapGestureRecognizer(target: self, action: #selector(dismissMapOverlay))
        overlay.addGestureRecognizer(bgTap)

        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        self.overlayView = overlay

        // 2) Map image
        // NOTE: Put "location" image asset into Assets.xcassets (universal, 2x/3x). Name: "location"
        let imageView = UIImageView(image: UIImage(named: "location2"))
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 12
        imageView.backgroundColor = .systemBackground

        overlay.addSubview(imageView)
        // Center and size within safe area (max 85% of width/height)
        let maxWidth = overlay.widthAnchor.constraint(equalTo: overlay.widthAnchor, multiplier: 0.85)
        maxWidth.priority = .defaultLow // not used directly; using constants below for simplicity

        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            imageView.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: 20),
            imageView.trailingAnchor.constraint(lessThanOrEqualTo: overlay.trailingAnchor, constant: -20),
            imageView.topAnchor.constraint(greaterThanOrEqualTo: overlay.topAnchor, constant: 40),
            imageView.bottomAnchor.constraint(lessThanOrEqualTo: overlay.bottomAnchor, constant: -40),
            imageView.widthAnchor.constraint(lessThanOrEqualToConstant: 900),
            imageView.heightAnchor.constraint(lessThanOrEqualToConstant: 600),
            imageView.widthAnchor.constraint(lessThanOrEqualTo: overlay.widthAnchor, multiplier: 0.9),
            imageView.heightAnchor.constraint(lessThanOrEqualTo: overlay.heightAnchor, multiplier: 0.9)
        ])
        self.mapImageView = imageView

        // 3) Close (X) button on top-right of the image
        let close = UIButton(type: .system)
        close.translatesAutoresizingMaskIntoConstraints = false
        close.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        close.tintColor = .white
        close.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        close.layer.cornerRadius = 16
        close.clipsToBounds = true
        close.addTarget(self, action: #selector(dismissMapOverlay), for: .touchUpInside)

        overlay.addSubview(close)
        NSLayoutConstraint.activate([
            close.widthAnchor.constraint(equalToConstant: 32),
            close.heightAnchor.constraint(equalToConstant: 32),
            close.trailingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 6),
            close.topAnchor.constraint(equalTo: imageView.topAnchor, constant: -6)
        ])
        self.closeButton = close

        // 4) Fade in
        UIView.animate(withDuration: 0.22) {
            overlay.alpha = 1.0
        }
    }

    @objc private func dismissMapOverlay() {
        guard let overlay = overlayView else { return }
        UIView.animate(withDuration: 0.18, animations: {
            overlay.alpha = 0.0
        }, completion: { _ in
            self.closeButton?.removeFromSuperview()
            self.mapImageView?.removeFromSuperview()
            overlay.removeFromSuperview()
            self.closeButton = nil
            self.mapImageView = nil
            self.overlayView = nil
        })
    }
}

이거 수정하고 이렇게됨
