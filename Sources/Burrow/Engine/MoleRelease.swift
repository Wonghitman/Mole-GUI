import Foundation

struct MoleRelease: Decodable {
    let tag_name: String

    func newerVersion(than installed: String) throws -> String? {
        func parts(_ version: String) throws -> [Int] {
            let digits = version.split(separator: ".", omittingEmptySubsequences: false)
            guard digits.count == 3 else { throw URLError(.cannotParseResponse) }
            return try digits.map {
                guard $0.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int($0) else {
                    throw URLError(.cannotParseResponse)
                }
                return n
            }
        }
        let latest = tag_name.prefix(1).lowercased() == "v" ? String(tag_name.dropFirst()) : tag_name
        return try parts(installed).lexicographicallyPrecedes(parts(latest)) ? latest : nil
    }

    static func check() async throws -> String? {
        let url = URL(string: "https://api.github.com/repos/tw93/Mole/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue("Burrow", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Self.self, from: data).newerVersion(than: Mole.version)
    }
}
