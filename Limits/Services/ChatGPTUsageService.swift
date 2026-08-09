import Foundation
import os

@MainActor
final class ChatGPTUsageService {
    private let session: ChatGPTWebSession
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "ChatGPTUsageService")

    init(session: ChatGPTWebSession) {
        self.session = session
    }

    func fetchUsage() async throws -> ChatGPTUsageSnapshot {
        let (status, data) = try await session.fetchAuthorizedJSON(path: "/backend-api/wham/usage")
        if status == 401 || status == 403 {
            let preview = String(data: data.prefix(300), encoding: .utf8) ?? "<non-utf8 body>"
            logger.error("Auth failed with status \(status, privacy: .public): \(preview, privacy: .public)")
            throw UsageServiceError.notAuthenticated
        }
        guard (200...299).contains(status) else {
            logger.error("Unexpected status code \(status, privacy: .public)")
            throw UsageServiceError.invalidResponse
        }
        do {
            let response = try JSONDecoder().decode(ChatGPTUsageResponse.self, from: data)
            logger.info("Fetched usage: primary=\(response.rateLimit.primaryWindow != nil, privacy: .public) secondary=\(response.rateLimit.secondaryWindow != nil, privacy: .public)")
            return ChatGPTUsageSnapshot(response: response, fetchedAt: Date())
        } catch let decodingError as DecodingError {
            logger.error("Failed to decode response: \(String(describing: decodingError), privacy: .public)")
            throw decodingError
        }
    }
}
