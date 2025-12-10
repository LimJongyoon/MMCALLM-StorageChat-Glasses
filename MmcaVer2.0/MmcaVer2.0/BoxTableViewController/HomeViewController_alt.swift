import UIKit

class HomeViewController: UIViewController {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
    }
    
    
    @IBAction func infoButtonTapped(_ sender: UIButton) {
        if let tabBar = tabBarController {
            tabBar.selectedIndex = 1 // InfoViewController의 인덱스는 1입니다.
        }
    }
    
    
    @IBAction func searchButtonTapped(_ sender: UIButton) {
        if let tabBar = tabBarController {
            tabBar.selectedIndex = 2 // SearchViewController의 인덱스는 2입니다.
        }
    }
    
    
    @IBAction func cameraButtonTapped(_ sender: UIButton) {
        // 스토리보드에서 CamViewController 인스턴스화
        if let cameraVC = UIStoryboard(name: "main", bundle: nil).instantiateViewController(withIdentifier: "CamViewController") as? CamViewController {
            // CamViewController를 모달 방식으로 표시
            present(cameraVC, animated: true, completion: nil)
            
        }
    }
}
