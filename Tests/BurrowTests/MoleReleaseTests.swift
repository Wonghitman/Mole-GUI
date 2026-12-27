import Testing
@testable import Burrow

struct MoleReleaseTests {
    @Test func compareTags() throws {
        let release = MoleRelease(tag_name: "V1.78.0")
        #expect(try release.newerVersion(than: "1.65.0") == "1.78.0")
        #expect(try release.newerVersion(than: "1.78.0") == nil)
        #expect(try release.newerVersion(than: "2.0.0") == nil)
        #expect(try MoleRelease(tag_name: "v1.10.0").newerVersion(than: "1.9.0") == "1.10.0")
        for invalid in ["", "1..2", "1.2.3-beta", "bad"] {
            #expect(throws: (any Error).self) {
                try MoleRelease(tag_name: invalid).newerVersion(than: "1.0.0")
            }
        }
    }
}
