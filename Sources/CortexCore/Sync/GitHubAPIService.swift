import Foundation

public struct GitHubUser: Codable, Sendable {
    public let login: String
    public let name: String?
}

public struct GitHubRepo: Codable, Sendable {
    public let id: Int
    public let name: String
    public let fullName: String
    public let isPrivate: Bool
    public let htmlUrl: String
    
    enum CodingKeys: String, CodingKey {
        case id, name
        case fullName = "full_name"
        case isPrivate = "private"
        case htmlUrl = "html_url"
    }
}

public enum GitHubAPIError: LocalizedError, Sendable {
    case invalidToken
    case networkError(String)
    case repoNotFound
    case creationFailed(String)
    
    public var errorDescription: String? {
        switch self {
        case .invalidToken:
            return "GitHub Personal Access Token is invalid or unauthorized (HTTP 401/403)."
        case .networkError(let msg):
            return "Network error: \(msg)"
        case .repoNotFound:
            return "Repository was not found on GitHub."
        case .creationFailed(let msg):
            return "Failed to auto-create GitHub repository: \(msg)"
        }
    }
}

public final class GitHubAPIService: Sendable {
    public static let shared = GitHubAPIService()
    
    private let baseURL = URL(string: "https://api.github.com")!
    
    public init() {}
    
    private func makeRequest(endpoint: String, method: String = "GET", token: String, body: Data? = nil) -> URLRequest {
        let url = baseURL.appendingPathComponent(endpoint)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("CortexOS-MacApp/1.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = body
        return request
    }
    
    /// Verifies the token and returns the authenticated user
    public func getAuthenticatedUser(token: String) async throws -> GitHubUser {
        let req = makeRequest(endpoint: "user", token: token)
        let (data, response) = try await URLSession.shared.data(for: req)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw GitHubAPIError.networkError("Invalid HTTP response")
        }
        
        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            throw GitHubAPIError.invalidToken
        }
        
        guard httpResponse.statusCode == 200 else {
            throw GitHubAPIError.networkError("HTTP \(httpResponse.statusCode)")
        }
        
        let decoder = JSONDecoder()
        return try decoder.decode(GitHubUser.self, from: data)
    }
    
    /// Checks if a repository exists
    public func repoExists(owner: String, repo: String, token: String) async throws -> Bool {
        let req = makeRequest(endpoint: "repos/\(owner)/\(repo)", token: token)
        let (_, response) = try await URLSession.shared.data(for: req)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            return false
        }
        
        return httpResponse.statusCode == 200
    }
    
    /// Auto-creates a new private repository on GitHub for the user
    public func createPrivateRepo(name: String, token: String) async throws -> GitHubRepo {
        let payload: [String: Any] = [
            "name": name,
            "private": true,
            "description": "Cortex OS Automated Memory Vault",
            "auto_init": true
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: payload)
        let req = makeRequest(endpoint: "user/repos", method: "POST", token: token, body: bodyData)
        
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw GitHubAPIError.networkError("Invalid HTTP response")
        }
        
        guard httpResponse.statusCode == 201 else {
            let msg = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw GitHubAPIError.creationFailed(msg)
        }
        
        let decoder = JSONDecoder()
        return try decoder.decode(GitHubRepo.self, from: data)
    }
}
