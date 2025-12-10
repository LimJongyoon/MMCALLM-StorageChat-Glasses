import UIKit

class HomeViewController: UIViewController {
    
    @IBOutlet weak var infoButton: UIButton!
    @IBOutlet weak var searchButton: UIButton!
    @IBOutlet weak var cameraButton: UIButton!
    @IBOutlet weak var mediaWallButton: UIButton!
    var homeImageView: UIImageView!
    var titleLabel: UILabel!

    override func viewDidLoad() {
        super.viewDidLoad()
            
        // 1. 화면 전체에 홈 이미지 추가
        homeImageView = UIImageView(frame: view.bounds)
        homeImageView.image = UIImage(named: "Home")
        homeImageView.contentMode = .scaleAspectFill
        view.addSubview(homeImageView)
        
        // 2. 중앙에 "청주" 텍스트 라벨 추가
        titleLabel = UILabel()
        titleLabel.text = "청주"
        titleLabel.textAlignment = .center
        titleLabel.font = UIFont.systemFont(ofSize: 50, weight: .bold)
        titleLabel.textColor = .black
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)
        
        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        
        // 3. 애니메이션 실행
        animateHomeImage()

        
        setupButtonStyle(button: infoButton, title: "내 주위 소장품", systemImageName: "info.circle")
        setupButtonStyle(button: searchButton, title: "소장품 검색", systemImageName: "magnifyingglass")
        setupButtonStyle(button: cameraButton, title: "라벨 카메라", systemImageName: "camera")
        setupButtonStyle(button: mediaWallButton, title: "미디어월 연결", systemImageName: "photo.on.rectangle")
        
        setButtonSize(button: infoButton)
        setButtonSize(button: searchButton)
        setButtonSize(button: cameraButton)
        setButtonSize(button: mediaWallButton)
    }
    
    func animateHomeImage() {
        UIView.animate(withDuration: 1.5, delay: 0.7, options: .curveEaseInOut, animations: {
            self.titleLabel.transform = CGAffineTransform(scaleX: 0.2, y: 0.2).translatedBy(x: 0, y: -self.view.frame.height-1000)
            
            // 투명하게 만들기 (페이드 아웃)
            self.homeImageView.alpha = 0
            self.titleLabel.alpha = 0
        }, completion: { _ in
            // 애니메이션 완료 후 이미지와 텍스트 제거
            self.homeImageView.removeFromSuperview()
            self.titleLabel.removeFromSuperview()
        })
    }
    
    func setupButtonStyle(button: UIButton, title: String, systemImageName: String) {
        
        button.layer.cornerRadius = 10
        button.layer.borderWidth = 2
        button.layer.borderColor = UIColor.black.cgColor
        button.clipsToBounds = true
        
        button.backgroundColor = .white
        
        var config = UIButton.Configuration.plain()
        config.title = title
        config.image = UIImage(systemName: systemImageName)
        config.imagePlacement = .top
        config.imagePadding = 8
        config.titleAlignment = .center
        button.configuration = config
    }
    
    func setButtonSize(button: UIButton) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 100).isActive = true
        button.widthAnchor.constraint(equalToConstant: 100).isActive = true
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateGradientFrame(button: infoButton)
        updateGradientFrame(button: searchButton)
        updateGradientFrame(button: cameraButton)
        updateGradientFrame(button: mediaWallButton)
    }
    
    func updateGradientFrame(button: UIButton) {
        if let gradientLayer = button.layer.sublayers?.first as? CAGradientLayer {
            gradientLayer.frame = button.bounds
        }
    }
    
    @IBAction func titleButton(_ sender: Any) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let initialVC = storyboard.instantiateViewController(withIdentifier: "InitialViewController") as? InitialViewController {
            initialVC.modalPresentationStyle = .fullScreen
            self.present(initialVC, animated: true, completion: nil)
        }
    }
    
    @IBAction func infoButtonTapped(_ sender: UIButton) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let infoVC = storyboard.instantiateViewController(withIdentifier: "InfoViewController") as? InfoViewController {
            self.navigationController?.pushViewController(infoVC, animated: true)
        }
    }
    
    @IBAction func searchButtonTapped(_ sender: UIButton) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let SearchVC = storyboard.instantiateViewController(withIdentifier: "SearchViewController") as? SearchViewController {
            self.navigationController?.pushViewController(SearchVC, animated: true)
        }
    }
    
    @IBAction func cameraButtonTapped(_ sender: UIButton) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let cameraVC = storyboard.instantiateViewController(withIdentifier: "ACameraViewController") as? ACameraViewController {
            cameraVC.autoOpenCamera = true
            self.navigationController?.pushViewController(cameraVC, animated: true)
        }
    }
    
    @IBAction func mediaWallButtonTapped(_ sender: Any) {
        let alert = UIAlertController(title: nil, message: "준비중입니다", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "확인", style: .default, handler: nil))
        self.present(alert, animated: true, completion: nil)
    }
}
