import Foundation

/// Mirrors the (undocumented) response shape of
/// `GET https://chatgpt.com/backend-api/wham/usage`. Only the fields we
/// actually use are modeled; unknown keys are ignored by Codable.
///
/// Unlike Claude's endpoint, resets are raw Unix timestamps (seconds), not
/// ISO 8601 strings, and the window length is reported directly rather than
/// needing to be inferred.
struct ChatGPTUsageResponse: Decodable {
    struct RateLimit: Decodable {
        struct Window: Decodable {
            let usedPercent: Int
            let limitWindowSeconds: Int
            let resetAt: Double

            enum CodingKeys: String, CodingKey {
                case usedPercent = "used_percent"
                case limitWindowSeconds = "limit_window_seconds"
                case resetAt = "reset_at"
            }
        }

        let primaryWindow: Window?
        let secondaryWindow: Window?

        enum CodingKeys: String, CodingKey {
            case primaryWindow = "primary_window"
            case secondaryWindow = "secondary_window"
        }
    }

    let rateLimit: RateLimit

    enum CodingKeys: String, CodingKey {
        case rateLimit = "rate_limit"
    }
}
