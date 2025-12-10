/*
 
 소장품 검색 할수있는 창
 
*/

import UIKit

class SearchViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIGestureRecognizerDelegate {
    var tableView = UITableView()
    var searchBar = UISearchBar()
    var filteredDeviceInfo: [(key: String, value: (title: String, artist: String, size: String, material: String, description: String))] = []
    var deviceInfo: [String: (title: String, artist: String, size: String, material: String, description: String)] = [:]
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        //setupCustomNavigationButton()
        
        self.title = "소장품 검색"

        
        // 배경색을 흰색으로 설정
        self.view.backgroundColor = .white
        
        // "작품 검색하기" 레이블 설정
//        let searchLabel = UILabel()
//        searchLabel.text = "작품 검색하기"
//        searchLabel.textAlignment = .left
//        searchLabel.font = UIFont.systemFont(ofSize: 30, weight: .bold)
//        searchLabel.frame = CGRect(x: 20, y: 100, width: self.view.bounds.width, height: 50)
//        self.view.addSubview(searchLabel)
        
        // 검색 바 설정
        searchBar.frame = CGRect(x: 0, y: 160, width: self.view.bounds.width, height: 50)
        searchBar.delegate = self
        self.view.addSubview(searchBar)
        
        // 테이블 뷰 설정
        tableView.frame = CGRect(x: 0, y: 220, width: self.view.bounds.width, height: self.view.bounds.height - 220)
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "SearchCell")
        self.view.addSubview(tableView)
        
        // 디바이스 정보를 설정
        deviceInfo = [
            "MMCA001": ("우제류를 위하여", "신현중(1995)", "195x155x45mm", "청동", "신현중(1953- )의 <뿔 있는 우제류를 위하여>(1995)는 인류 문명의 원형에 대한 탐구를 우제류 연작을 통해 형상화한 작품입니다."),
            "06616": ("마두", "권진규(1952)", "31.4×64.2×15.6mm", "안산암", "권진규(1922-1973) 작가님께서는 함경남도 함흥에서 태어나셨고, 일본 무사시노미술대학에서 조각을 공부하셨습니다. 이 작품은 말을 소재로 하여 제작된 작품입니다."),
            "07812": ("트리", "권오상(2013)", "274x184x167mm", "종이, 에폭시, 폴리스티렌", "작품은 크리스마스 트리를 소재로 한 작품으로, 여러 물건들을 트리에 붙여 복잡한 구성을 만드셨습니다."),
            "작품3": ("환상의 정원", "이정현(2021)", "300x400mm", "캔버스, 아크릴", "이 작품은 화려한 색감으로 이루어진 환상의 정원을 표현하며, 관람객에게 잃어버린 동심을 불러일으키고자 했습니다."),
            "작품4": ("여름의 숨결", "김수연(2019)", "150x200mm", "종이, 수채화", "자연의 아름다움을 수채화로 표현한 작품으로, 여름의 따뜻한 기운을 담고 있습니다."),
            "작품5": ("소리의 기억", "박주호(2020)", "500x700mm", "혼합 재료", "이 작품은 음악과 소리의 형태를 통해 인간의 기억을 시각적으로 나타낸 것입니다."),
            "작품6": ("광채", "윤지혜(2022)", "80x100mm", "유리, 금속", "빛과 색을 활용하여 물질의 경계를 탐구하는 작품입니다."),
            "작품7": ("상상의 비행", "정민수(2018)", "250x250mm", "목재, 혼합 재료", "어린 시절의 꿈을 담은 비행의 자유를 주제로 한 조각 작품입니다."),
            "작품8": ("기억의 흔적", "이하늘(2023)", "200x300mm", "철, 아크릴", "과거와 현재의 경계를 탐구하며, 기억의 다양한 층을 시각적으로 표현한 작품입니다.")
        ]
        
        // 필터된 데이터 초기화
        filteredDeviceInfo = Array(deviceInfo)
        
        // 화면 탭 제스처 추가
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        self.view.addGestureRecognizer(tapGesture)
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }
    
    
    // 키보드 숨기기 메소드
    @objc func dismissKeyboard() {
        searchBar.resignFirstResponder()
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
    
    // UISearchBarDelegate 메소드 - 검색 바 텍스트가 변경될 때 호출
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        filterContentForSearchText(searchText)
    }
    
    // UISearchBarDelegate 메소드 - 검색 버튼 클릭 시 호출
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
    
    // 검색 텍스트에 따라 데이터 필터링
    func filterContentForSearchText(_ searchText: String) {
        if searchText.isEmpty {
            filteredDeviceInfo = Array(deviceInfo)
        } else {
            filteredDeviceInfo = deviceInfo.filter {
                $0.value.title.contains(searchText) ||
                $0.value.artist.contains(searchText) ||
                $0.value.size.contains(searchText) ||
                $0.value.material.contains(searchText)
            }
        }
        print("Filtered device info count: \(filteredDeviceInfo.count)") // 필터링된 배열의 크기 확인
        tableView.reloadData()
    }
    
    // UITableViewDataSource 메소드 - 섹션 수 반환
    func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }
    
    // UITableViewDataSource 메소드 - 행 수 반환
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredDeviceInfo.count
    }
    
    // UITableViewDataSource 메소드 - 셀 반환
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SearchCell", for: indexPath)
        
        // 셀의 기존 서브뷰 제거
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        // 셀을 감싸는 UIView 추가
        let containerView = UIView()
        containerView.backgroundColor = UIColor.lightGray.withAlphaComponent(0.0) // 연한 회색
        containerView.layer.cornerRadius = 10 // 둥근 모서리
        containerView.layer.masksToBounds = true // 마스크 설정
        containerView.translatesAutoresizingMaskIntoConstraints = false

        // 추가된 UIView를 셀에 추가
        cell.contentView.addSubview(containerView)
        NSLayoutConstraint.activate([
            containerView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 10),
            containerView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -10),
            containerView.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 5), // 간격 조정
            containerView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -5) // 간격 조정
        ])

        // 이미지 파일을 Assets에서 찾기
        let device = filteredDeviceInfo[indexPath.row]
        let image: UIImage? = UIImage(named: device.key ?? "EmptyQuestionMark")

        // UIImageView를 containerView에 추가
        let imageView = UIImageView(image: image)
        imageView.layer.cornerRadius = 10
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(imageView)

        // 이미지뷰의 제약 조건 설정
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 15),
            imageView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 5),
            imageView.widthAnchor.constraint(equalToConstant: 80),
            imageView.heightAnchor.constraint(equalToConstant: 80)
        ])

        // 셀 텍스트 설정
        let titleLabel = UILabel()
        titleLabel.text = device.value.title
        titleLabel.font = UIFont.boldSystemFont(ofSize: 17)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(titleLabel)

        // 제목 레이블의 제약 조건 설정
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -7)
        ])

        // 작가, 크기, 재질 정보 레이블 추가
        let detailLabel = UILabel()
        detailLabel.text = "\(device.value.artist)"
        detailLabel.font = UIFont.systemFont(ofSize: 14)
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(detailLabel)

        // 상세 레이블의 제약 조건 설정
        NSLayoutConstraint.activate([
            detailLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 0),
            detailLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -10),
            detailLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -24) // 컨테이너 뷰 하단에 간격 적용
        ])
        let detailLabel2 = UILabel()
        detailLabel2.text = "\(device.value.size), \(device.value.material)"
        detailLabel2.font = UIFont.systemFont(ofSize: 14)
        detailLabel2.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(detailLabel2)

        // 상세 레이블의 제약 조건 설정
        NSLayoutConstraint.activate([
            detailLabel2.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
            detailLabel2.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 0),
            detailLabel2.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -10),
            detailLabel2.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: 8) // 컨테이너 뷰 하단에 간격 적용
        ])

        return cell
    }

    // UITableViewDelegate 메소드 - 셀 높이 반환
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 100
    }
    
    // UITableViewDelegate 메소드 - 셀 선택 시 호출
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        // 필터된 데이터 확인
        print("Filtered Device Info: \(filteredDeviceInfo)")
        print("Selected index: \(indexPath.row), Filtered count: \(filteredDeviceInfo.count)")

        guard !filteredDeviceInfo.isEmpty else {
            print("Filtered device info is empty")
            return
        }

        // 인덱스 범위 확인 후 선택된 디바이스 접근
        if indexPath.row < filteredDeviceInfo.count {
            let detailVC = DetailViewController()
            let selectedDevice = filteredDeviceInfo[indexPath.row]
            
            detailVC.selectedDeviceInfo = selectedDevice.value
            detailVC.deviceInfo = deviceInfo
            
            print("Selected Device Info: \(selectedDevice.value)") // 디버그 로그
            
            if let navController = self.navigationController {
                navController.pushViewController(detailVC, animated: true)
            } else {
                print("Navigation Controller is nil") // 디버그 로그
            }
        } else {
            print("Index \(indexPath.row) is out of bounds for filteredDeviceInfo with count \(filteredDeviceInfo.count)")
        }
    }

    @objc func goToHome() {
        self.navigationController?.popToRootViewController(animated: true)
    }
}
