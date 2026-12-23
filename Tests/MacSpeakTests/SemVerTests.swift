import MacSpeakCore
import Testing

@Suite("SemVer Tests")
struct SemVerTests {
    @Test("Parses v-prefixed and plain semantic versions")
    func parsesVersions() {
        #expect(SemVer(string: "v1.2.3") == SemVer(major: 1, minor: 2, patch: 3))
        #expect(SemVer(string: "2.0.1-beta.1") == SemVer(major: 2, minor: 0, patch: 1))
        #expect(SemVer(string: "invalid") == nil)
    }

    @Test("Compares semantic versions accurately")
    func comparesVersions() {
        #expect(SemVer(major: 1, minor: 0, patch: 0) < SemVer(major: 1, minor: 0, patch: 1))
        #expect(SemVer(major: 1, minor: 9, patch: 9) < SemVer(major: 2, minor: 0, patch: 0))
    }
}
