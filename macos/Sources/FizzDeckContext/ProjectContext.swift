import Foundation

package struct ProjectContext: Codable, Sendable {
    package static let version = 1
    package static let sessionLimit = 120

    package let schemaVersion: Int
    package let project: String
    package let grant: UUID
    package let snapshotAt: Date
    package let sessions: Sessions
    package let status: Status

    package init(project: String, grant: UUID, snapshotAt: Date, sessions: Sessions, status: Status) {
        schemaVersion = Self.version
        self.project = project
        self.grant = grant
        self.snapshotAt = snapshotAt
        self.sessions = sessions
        self.status = status
    }

    package struct Sessions: Codable, Sendable {
        package let indexedAt: Date?
        package let linked: Bool
        package let records: [Session]
        package let truncated: Bool

        package init(indexedAt: Date?, linked: Bool, records: [Session], truncated: Bool) {
            self.indexedAt = indexedAt
            self.linked = linked
            self.records = records
            self.truncated = truncated
        }
    }

    package struct Session: Codable, Sendable {
        package let ref: String
        package let agent: String
        package let model: String?
        package let startedAt: Date?
        package let updatedAt: Date
        package let summary: String?
        package let summarySource: String?
        package let openingRequest: String?
        package let lastRequest: String?
        package let error: String?
        package let endedWithError: Bool
        package let files: [String]

        package init(ref: String, agent: String, model: String?, startedAt: Date?, updatedAt: Date,
                     summary: String?, summarySource: String?, openingRequest: String?, lastRequest: String?, error: String?,
                     endedWithError: Bool, files: [String]) {
            self.ref = ref
            self.agent = agent
            self.model = model
            self.startedAt = startedAt
            self.updatedAt = updatedAt
            self.summary = summary
            self.summarySource = summarySource
            self.openingRequest = openingRequest
            self.lastRequest = lastRequest
            self.error = error
            self.endedWithError = endedWithError
            self.files = files
        }
    }

    package struct Status: Codable, Sendable {
        package let git: Git?
        package let doctor: Doctor?
        package let service: Service?
        package let protection: Protection?

        package init(git: Git?, doctor: Doctor?, service: Service?, protection: Protection?) {
            self.git = git
            self.doctor = doctor
            self.service = service
            self.protection = protection
        }
    }

    package struct Git: Codable, Sendable {
        package let observedAt: Date
        package let branch: String?
        package let head: String?
        package let lastCommitAt: Date?
        package let trackedChanges: Int?
        package let untrackedChanges: Int?
        package let ahead: Int?
        package let behind: Int?

        package init(observedAt: Date, branch: String?, head: String?, lastCommitAt: Date?,
                     trackedChanges: Int?, untrackedChanges: Int?, ahead: Int?, behind: Int?) {
            self.observedAt = observedAt
            self.branch = branch
            self.head = head
            self.lastCommitAt = lastCommitAt
            self.trackedChanges = trackedChanges
            self.untrackedChanges = untrackedChanges
            self.ahead = ahead
            self.behind = behind
        }
    }

    package struct Doctor: Codable, Sendable {
        package let reportUpdatedAt: Date
        package let focusedCheckedAt: Date?
        package let idleCheckedAt: Date?
        package let lightweightCheckedAt: Date?
        package let findings: [Finding]

        package init(reportUpdatedAt: Date, focusedCheckedAt: Date?, idleCheckedAt: Date?,
                     lightweightCheckedAt: Date?, findings: [Finding]) {
            self.reportUpdatedAt = reportUpdatedAt
            self.focusedCheckedAt = focusedCheckedAt
            self.idleCheckedAt = idleCheckedAt
            self.lightweightCheckedAt = lightweightCheckedAt
            self.findings = findings
        }

        package struct Finding: Codable, Sendable {
            package let kind: String
            package let severity: String
            package let title: String?

            package init(kind: String, severity: String, title: String?) {
                self.kind = kind
                self.severity = severity
                self.title = title
            }
        }
    }

    package struct Service: Codable, Sendable {
        package let configuredAt: Date?
        package let previewPort: Int?
        package let portObservedAt: Date?
        package let portIsOpen: Bool?
        package let launchObservedAt: Date?
        package let appLaunchRunning: Bool?

        package init(configuredAt: Date?, previewPort: Int?, portObservedAt: Date?, portIsOpen: Bool?,
                     launchObservedAt: Date?, appLaunchRunning: Bool?) {
            self.configuredAt = configuredAt
            self.previewPort = previewPort
            self.portObservedAt = portObservedAt
            self.portIsOpen = portIsOpen
            self.launchObservedAt = launchObservedAt
            self.appLaunchRunning = appLaunchRunning
        }
    }

    package struct Protection: Codable, Sendable {
        package let versionControlObservedAt: Date?
        package let gitPresent: Bool?
        package let marksObservedAt: Date?
        package let latestMarkAt: Date?
        package let latestCheckpoint: Checkpoint?

        package init(versionControlObservedAt: Date?, gitPresent: Bool?, marksObservedAt: Date?,
                     latestMarkAt: Date?, latestCheckpoint: Checkpoint?) {
            self.versionControlObservedAt = versionControlObservedAt
            self.gitPresent = gitPresent
            self.marksObservedAt = marksObservedAt
            self.latestMarkAt = latestMarkAt
            self.latestCheckpoint = latestCheckpoint
        }

        package struct Checkpoint: Codable, Sendable {
            package let createdAt: Date
            package let pinned: Bool
            package let baseline: Bool
            package let expiresAt: Date?

            package init(createdAt: Date, pinned: Bool, baseline: Bool, expiresAt: Date?) {
                self.createdAt = createdAt
                self.pinned = pinned
                self.baseline = baseline
                self.expiresAt = expiresAt
            }
        }
    }
}
