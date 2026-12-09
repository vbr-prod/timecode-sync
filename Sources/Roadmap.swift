import SwiftUI

enum RoadmapStatus: String, CaseIterable {
    case developing = "roadmap:in-progress"
    case planned = "roadmap:planned"
    case idea

    var title: String {
        switch self {
        case .developing: "En développement"
        case .planned: "Prévu"
        case .idea: "Idées à étudier"
        }
    }
}

struct RoadmapIssue: Decodable, Identifiable {
    struct Label: Decodable {
        let name: String
    }

    struct Reactions: Decodable {
        let thumbsUp: Int

        enum CodingKeys: String, CodingKey {
            case thumbsUp = "+1"
        }
    }

    let number: Int
    let title: String
    let summary: String?
    let labels: [Label]
    let reactions: Reactions
    let pullRequest: [String: String?]?

    enum CodingKeys: String, CodingKey {
        case number, title, labels, reactions
        case summary = "body_text"
        case pullRequest = "pull_request"
    }

    var id: Int { number }
    var url: URL { GitHubRoadmap.issuesURL.appendingPathComponent(String(number)) }

    var status: RoadmapStatus {
        let names = labels.map(\.name)
        if names.contains(RoadmapStatus.developing.rawValue) { return .developing }
        if names.contains(RoadmapStatus.planned.rawValue) { return .planned }
        return .idea
    }
}

enum GitHubRoadmap {
    static let issuesURL = URL(string: "https://github.com/vbr-prod/timecode-sync/issues")!
    static let ideasURL = URL(string: "https://github.com/vbr-prod/timecode-sync/issues?q=is%3Aissue+is%3Aopen+label%3Aenhancement")!
    static let suggestionURL = URL(string: "https://github.com/vbr-prod/timecode-sync/issues/new?template=feature-request.yml")!
    private static let apiURL = URL(string: "https://api.github.com/repos/vbr-prod/timecode-sync/issues")!

    static func load(session: URLSession = .shared) async throws -> [RoadmapIssue] {
        var issues: [RoadmapIssue] = []
        var page = 1
        let pageSize = 100
        while true {
            var url = URLComponents(url: apiURL, resolvingAgainstBaseURL: false)!
            url.queryItems = [
                URLQueryItem(name: "state", value: "open"),
                URLQueryItem(name: "labels", value: "enhancement"),
                URLQueryItem(name: "per_page", value: String(pageSize)),
                URLQueryItem(name: "page", value: String(page))
            ]
            var request = URLRequest(url: url.url!, timeoutInterval: 15)
            request.setValue("application/vnd.github.text+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let batch = try JSONDecoder().decode([RoadmapIssue].self, from: data)
            issues.append(contentsOf: batch.filter { $0.pullRequest == nil })
            if batch.count < pageSize { break }
            page += 1
        }
        return issues.sorted {
            if $0.reactions.thumbsUp == $1.reactions.thumbsUp { return $0.number < $1.number }
            return $0.reactions.thumbsUp > $1.reactions.thumbsUp
        }
    }
}

struct RoadmapView: View {
    let onBack: () -> Void

    @State private var issues: [RoadmapIssue] = []
    @State private var loading = true
    @State private var failed = false
    @State private var refreshID = 0

    var body: some View {
        VStack(spacing: 12) {
            ScreenHeader(title: "Feuille de route", backTitle: "Accueil", back: onBack)
            HStack {
                Link("Voir sur GitHub", destination: GitHubRoadmap.ideasURL)
                Spacer()
                Link("Suggérer une fonctionnalité", destination: GitHubRoadmap.suggestionURL)
                    .buttonStyle(ConsoleButtonStyle(kind: .primary))
            }
            if failed {
                Text("Impossible de charger la feuille de route.")
                    .foregroundStyle(InterfaceStyle.warning)
            }
            if issues.isEmpty {
                Spacer()
                if loading {
                    ProgressView("Chargement de la feuille de route…")
                } else if !failed {
                    Text("Aucune fonctionnalité ouverte pour le moment.")
                        .foregroundStyle(InterfaceStyle.muted)
                }
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(RoadmapStatus.allCases, id: \.self) { status in
                            let group = issues.filter { $0.status == status }
                            if !group.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(status.title)
                                        .font(InterfaceStyle.heading)
                                        .accessibilityAddTraits(.isHeader)
                                    ForEach(group) { issue in issueRow(issue) }
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button("Actualiser") { refreshID += 1 }
                .buttonStyle(ConsoleButtonStyle())
                .disabled(loading)
        }
        .workspaceFrame()
        .task(id: refreshID) {
            loading = true
            failed = false
            defer { loading = false }
            do {
                issues = try await GitHubRoadmap.load()
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private func issueRow(_ issue: RoadmapIssue) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Link(issue.title, destination: issue.url)
                    .font(.system(size: 13, weight: .semibold))
                if let summary = issue.summary, !summary.isEmpty {
                    Text(summary)
                        .font(.system(size: 12))
                        .foregroundStyle(InterfaceStyle.muted)
                        .lineLimit(3)
                }
            }
            Spacer()
            Link(destination: issue.url) {
                Label(issue.reactions.thumbsUp.formatted(), systemImage: "hand.thumbsup")
            }
            .buttonStyle(ConsoleButtonStyle())
            .accessibilityLabel("Votes pour \(issue.title) sur GitHub")
            .accessibilityValue(issue.reactions.thumbsUp.formatted())
            .help("Ouvrir sur GitHub pour voter avec 👍")
        }
        .padding(10)
        .controlPanel()
    }
}
