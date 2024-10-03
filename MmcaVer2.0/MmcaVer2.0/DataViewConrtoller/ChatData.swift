import Foundation

// 전역 변수로 대화 내용 저장 (간단한 싱글톤 패턴)
class ChatData {
    static var shared = ChatData()
    var messages: [ChatMessage] = []
}

struct ChatMessage {
    let role: String  // "voice" or "text"
    let message: String
}
