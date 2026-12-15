import Foundation

/// Loads PIA's root CA, which signs the certificates of the WireGuard key-exchange endpoints.
enum AnchorCertificateProvider {
    static func getAnchorCertificate() -> SecCertificate? {

        guard let certURL = Bundle.module.url(forResource: "PIA", withExtension: "der"),
            let certificateData = try? Data(contentsOf: certURL) as CFData
        else {
            NSLog("AccountAnchorCertificateProvider: could no find or encode contents of anchor cert")
            return nil
        }

        let caRef = SecCertificateCreateWithData(nil, certificateData)

        if caRef == nil {
            NSLog("AccountAnchorCertificateProvider: anchorCert, could not generate SecCertificate")
        }

        return caRef
    }
}
