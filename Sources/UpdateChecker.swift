import Cocoa

// MARK: - GitHub Releases 轻量级自动与手动更新检测引擎（零第三方 SDK 依赖）
struct GitHubReleaseResponse: Decodable {
    let tag_name: String
    let html_url: String
    let body: String?
}

enum UpdateCheckOutcome {
    case upToDate(currentVersion: String)
    case updateAvailable(currentVersion: String, latestVersion: String, releaseURL: URL, notes: String)
    case repoNotConfigured(currentVersion: String)
    case failed(message: String)
}

enum UpdateChecker {
    static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.1.0"
    }

    static var bundledDefaultRepoSlug: String {
        (Bundle.main.infoDictionary?["StageShieldGitHubRepo"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    static func check(repoSlug: String, completion: @escaping (UpdateCheckOutcome) -> Void) {
        let current = currentAppVersion
        let effectiveSlug = repoSlug.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? bundledDefaultRepoSlug
            : repoSlug.trimmingCharacters(in: .whitespacesAndNewlines)

        // 支持用户粘贴完整 https://github.com/owner/repo 链接或直接填 owner/repo
        let cleanedSlug = normalizeSlug(effectiveSlug)
        guard !cleanedSlug.isEmpty, cleanedSlug.contains("/") else {
            DispatchQueue.main.async {
                completion(.repoNotConfigured(currentVersion: current))
            }
            return
        }

        guard let apiURL = URL(string: "https://api.github.com/repos/\(cleanedSlug)/releases/latest") else {
            DispatchQueue.main.async {
                completion(.failed(message: L10n.tr("仓库路径格式无效", "儲存庫路徑格式無效", "Invalid repository slug format")))
            }
            return
        }

        var request = URLRequest(url: apiURL)
        request.timeoutInterval = 10
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("StageShield/\(current)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                DispatchQueue.main.async {
                    completion(.failed(message: error.localizedDescription))
                }
                return
            }

            let httpCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            if httpCode == 404 {
                DispatchQueue.main.async {
                    completion(.failed(message: L10n.tr(
                        "未找到该仓库或尚未发布首个 GitHub Release (HTTP 404)",
                        "找不到該儲存庫或尚未發佈首個 GitHub Release (HTTP 404)",
                        "Repository or published GitHub Release not found (HTTP 404)"
                    )))
                }
                return
            }

            guard (200...299).contains(httpCode), let data = data,
                  let release = try? JSONDecoder().decode(GitHubReleaseResponse.self, from: data),
                  let url = URL(string: release.html_url) else {
                DispatchQueue.main.async {
                    completion(.failed(message: "HTTP \(httpCode)"))
                }
                return
            }

            let latestClean = cleanVersion(release.tag_name)
            let isNewer = compareSemanticVersion(latestClean, isGreaterThan: cleanVersion(current))
            DispatchQueue.main.async {
                if isNewer {
                    completion(.updateAvailable(
                        currentVersion: current,
                        latestVersion: latestClean,
                        releaseURL: url,
                        notes: release.body ?? ""
                    ))
                } else {
                    completion(.upToDate(currentVersion: current))
                }
            }
        }.resume()
    }

    private static func normalizeSlug(_ raw: String) -> String {
        var s = raw
        if let range = s.range(of: "github.com/") {
            s = String(s[range.upperBound...])
        }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        if s.hasSuffix(".git") {
            s = String(s.dropLast(4))
        }
        let parts = s.split(separator: "/")
        guard parts.count >= 2 else { return "" }
        return "\(parts[0])/\(parts[1])"
    }

    private static func cleanVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("v") {
            s = String(s.dropFirst())
        }
        return s
    }

    private static func compareSemanticVersion(_ lhs: String, isGreaterThan rhs: String) -> Bool {
        let leftParts = lhs.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
        let rightParts = rhs.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
        let maxCount = max(leftParts.count, rightParts.count)
        for idx in 0..<maxCount {
            let l = idx < leftParts.count ? leftParts[idx] : 0
            let r = idx < rightParts.count ? rightParts[idx] : 0
            if l != r { return l > r }
        }
        return false
    }
}
