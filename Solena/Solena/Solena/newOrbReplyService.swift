import Foundation

// Simple reply service protocol to allow mocking
protocol OrbReplyServicing {
    func send(text: String) async throws -> String
}

struct OrbReplyService: OrbReplyServicing {
    // Set this to your backend URL
    static let endpointURLString = "https://YOUR_ENDPOINT_HERE/reply"

    func send(text: String) async throws -> String {
        guard let url = URL(string: Self.endpointURLString) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = ["text": text]
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let json = try JSONSerialization.jsonObject(with: data, options: [])
        if let dict = json as? [String: Any], let reply = dict["reply"] as? String {
            return reply
        } else {
            throw URLError(.cannotParseResponse)
        }
    }
}

// Mock service for development without a backend
struct MockOrbReplyService: OrbReplyServicing {
    func send(text: String) async throws -> String {
        try await Task.sleep(nanoseconds: 600_000_000) // 0.6s
        return "Thanks — I hear: \(text)"
    }
}
