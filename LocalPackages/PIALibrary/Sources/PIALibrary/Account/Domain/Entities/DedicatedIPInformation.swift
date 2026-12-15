import Foundation

public struct DedicatedIPInformation: Sendable {
    enum Status: Sendable {
        case active, expired, invalid, error
    }

    let id: String?
    let ip: String?
    let cn: String?
    let groups: [String]?
    let dipExpire: Double?
    let dipToken: String
    let status: DedicatedIPInformation.Status

    //Expiring in 5 days or less
    var isAboutToExpire: Bool {
        guard let dipExpire, let nextDays = Calendar.current.date(byAdding: .day, value: 5, to: Date())
        else {
            return true
        }

        let expiringDate = Date(timeIntervalSince1970: TimeInterval(dipExpire))
        return nextDays >= expiringDate
    }
}
