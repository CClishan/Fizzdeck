import Foundation

package struct ProjectContextListing: Codable, Sendable {
    package let project: String
    package let grant: UUID
    package let snapshotAt: Date?
    package let lastActivityAt: Date?
    package let indexedSessionCount: Int?
    package let sessionCountTruncated: Bool
}

package struct ProjectTranscripts: Codable, Sendable {
    package static let supportedAgents: Set<String> = ["codex", "claude"]
    package static let sessionLimit = 30
    package static let projectBytes = 2 * 1024 * 1024

    package let project: String
    package let scope: UUID
    package let indexedAt: Date?
    package let snapshotAt: Date
    package let sessions: [String: Conversation]

    package init(project: String, scope: UUID, indexedAt: Date?, snapshotAt: Date, sessions: [String: Conversation]) {
        self.project = project
        self.scope = scope
        self.indexedAt = indexedAt
        self.snapshotAt = snapshotAt
        self.sessions = sessions
    }

    package struct Conversation: Codable, Sendable {
        package let revision: String
        package let messages: [Message]
        package let sourceTruncated: Bool

        package init(revision: String, messages: [Message], sourceTruncated: Bool) {
            self.revision = revision
            self.messages = messages
            self.sourceTruncated = sourceTruncated
        }
    }

    package struct Message: Codable, Equatable, Sendable {
        package let role: String
        package let text: String

        package init(role: String, text: String) {
            self.role = role
            self.text = text
        }
    }
}

package struct ProjectMemory: Codable, Sendable {
    package static let limit = 8
    package static let maxBytes = 64 * 1024

    package struct Selection: Codable, Equatable, Identifiable, Sendable {
        package let id: UUID
        package let path: String
        package let addedAt: Date
        package let bytes: Int
    }

    package let project: String
    package let grant: UUID
    package let id: UUID
    package let text: String
}
