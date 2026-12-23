import Foundation
import Security
import Testing

@testable import PIAVPN

@Suite("PIA anchor certificate")
struct AnchorCertificateProviderTests {
    @Test("the bundled PIA root CA loads from the PIAVPN resources")
    func loadsTheBundledRootCA() throws {
        let certificate = try #require(AnchorCertificateProvider.getAnchorCertificate())

        #expect(SecCertificateCopySubjectSummary(certificate) as String? == "Private Internet Access")
    }
}
