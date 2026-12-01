struct DiscoveryRevealOrder {
    struct Arrival: Identifiable {
        let project: DiscoveredProject
        let startsAt: ContinuousClock.Instant

        var id: String { project.path }
    }

    private(set) var arrivals: [Arrival] = []
    private var paths: Set<String> = []

    mutating func record(_ projects: [DiscoveredProject], at now: ContinuousClock.Instant = ContinuousClock.now) {
        let spacing: Duration = .milliseconds(95)
        // A dense burst settles together after the opening beat; it can't delay the result controls.
        let latestStart = now + .milliseconds(620)
        var next = max(now, arrivals.last.map { $0.startsAt + spacing } ?? now)
        for project in projects where paths.insert(project.path).inserted {
            let start = min(next, latestStart)
            arrivals.append(Arrival(project: project, startsAt: start))
            next = start + spacing
        }
    }

    mutating func retain(_ projects: [DiscoveredProject]) {
        let allowed = Set(projects.map(\.path))
        arrivals.removeAll { !allowed.contains($0.id) }
        paths = Set(arrivals.map(\.id))
    }
}
