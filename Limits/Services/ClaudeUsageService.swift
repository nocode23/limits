import Foundation
import os

enum UsageServiceError: Error {
    case notAuthenticated
    case noOrganization
    case invalidResponse
}

@MainActor
final class ClaudeUsageService {
    private let session: ClaudeWebSession
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "ClaudeUsageService")
    private var cachedOrganizationID: String?

    init(session: ClaudeWebSession) {
        self.session = session
    }

    /// Must be called on disconnect — otherwise a later login under a
    /// different Claude account would keep querying the previous account's
    /// organization id.
    func invalidateCachedOrganization() {
        cachedOrganizationID = nil
    }

    func fetchUsage() async throws -> UsageSnapshot {
        let organizationID = try await resolveOrganizationID()
        let response: UsageResponse = try await fetchDecoded(
            urlString: "https://claude.ai/api/organizations/\(organizationID)/usage"
        )
        logger.info("Fetched usage: \(response.limits.count, privacy: .public) limit entries")
        return UsageSnapshot(response: response, fetchedAt: Date())
    }

    private func resolveOrganizationID() async throws -> String {
        if let cachedOrganizationID {
            return cachedOrganizationID
        }
        let organizations: [OrganizationResponse] = try await fetchDecoded(
            urlString: "https://claude.ai/api/organizations"
        )
        guard let first = organizations.first else {
            throw UsageServiceError.noOrganization
        }
        logger.info("Resolved organization id")
        cachedOrganizationID = first.uuid
        return first.uuid
    }

    private func fetchDecoded<T: Decodable>(urlString: String) async throws -> T {
        let (status, data) = try await session.fetchJSON(urlString: urlString)
        if status == 401 || status == 403 {
            logger.error("Auth failed with status \(status, privacy: .public)")
            throw UsageServiceError.notAuthenticated
        }
        guard (200...299).contains(status) else {
            logger.error("Unexpected status code \(status, privacy: .public)")
            throw UsageServiceError.invalidResponse
        }
        do {
            return try makeDecoder().decode(T.self, from: data)
        } catch let decodingError as DecodingError {
            // `debugDescription` can echo fragments of the actual JSON payload,
            // so this must stay private rather than land in the unredacted log.
            logger.error("Failed to decode response: \(String(describing: decodingError), privacy: .private)")
            throw decodingError
        }
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = ISO8601.parse(string) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(string)")
            }
            return date
        }
        return decoder
    }
}
