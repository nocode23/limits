import Foundation

/// Mirrors the (undocumented) response shape of
/// `GET https://claude.ai/api/organizations/{id}/usage`.
/// Only the fields we actually use are modeled; unknown keys are ignored by Codable.
struct UsageResponse: Decodable {
    let limits: [RateLimit]

    struct RateLimit: Decodable {
        let group: String
        let kind: String
        let percent: Int
        let isActive: Bool
        let resetsAt: Date?
        let severity: String

        enum CodingKeys: String, CodingKey {
            case group, kind, percent, severity
            case isActive = "is_active"
            case resetsAt = "resets_at"
        }
    }
}

struct OrganizationResponse: Decodable {
    let uuid: String
}
