import Testing
@testable import Limits

@Suite("Web session domain security")
@MainActor
struct WebSessionSecurityTests {
    @Test func acceptsExactAndSubdomains() {
        #expect(ChatGPTWebSession.belongsToDomain("chatgpt.com", expected: "chatgpt.com"))
        #expect(ChatGPTWebSession.belongsToDomain("auth.openai.com", expected: "openai.com"))
        #expect(ClaudeWebSession.belongsToDomain(".claude.ai", expected: "claude.ai"))
    }

    @Test func rejectsLookalikeAndSuffixInjectionDomains() {
        #expect(!ChatGPTWebSession.belongsToDomain("chatgpt.com.example.org", expected: "chatgpt.com"))
        #expect(!ChatGPTWebSession.belongsToDomain("fakeopenai.com", expected: "openai.com"))
        #expect(!ClaudeWebSession.belongsToDomain("claude.ai.attacker.test", expected: "claude.ai"))
    }
}
