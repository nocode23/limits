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
            logger.error("Auth failed with status \(status, privacy: .public)")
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
            // `debugDescription` can echo fragments of the actual JSON payload,
            // so this must stay private rather than land in the unredacted log.
            logger.error("Failed to decode response: \(String(describing: decodingError), privacy: .private)")
            throw decodingError
        }
    }
}
