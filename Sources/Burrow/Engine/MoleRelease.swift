import Foundation

struct MoleRelease: Decodable {
    let tag_name: String

    static func parts(_ version: String) throws -> [Int] {
        let digits = version.split(separator: ".", omittingEmptySubsequences: false)
        guard digits.count == 3 else { throw URLError(.cannotParseResponse) }
        return try digits.map {
            guard $0.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int($0) else {
                throw URLError(.cannotParseResponse)
            }
            return n
        }
    }

    func newerVersion(than installed: String) throws -> String? {
        let latest = tag_name.prefix(1).lowercased() == "v" ? String(tag_name.dropFirst()) : tag_name
        return try Self.parts(installed).lexicographicallyPrecedes(Self.parts(latest)) ? latest : nil
    }

    static func check(engine: MoleEngine) async throws -> String? {
        // Homebrew may ship a release later than GitHub.
        let url = URL(string: engine.homebrew ? "https://formulae.brew.sh/api/formula/mole.json"
                                             : "https://api.github.com/repos/tw93/Mole/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue("Burrow", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try available(data, engine: engine)
    }

    static func available(_ data: Data, engine: MoleEngine) throws -> String? {
        struct Formula: Decodable {
            struct Versions: Decodable { let stable: String }
            let versions: Versions
        }
        let decoder = JSONDecoder()
        let release = try engine.homebrew
            ? Self(tag_name: decoder.decode(Formula.self, from: data).versions.stable)
            : decoder.decode(Self.self, from: data)
        return try release.newerVersion(than: engine.version)
    }
}
