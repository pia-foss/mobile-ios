import Foundation
import PIAAccount

extension DedicatedIPInformation {
    init(_ information: PIAAccount.DedicatedIPInformation) {
        self.init(
            id: information.id,
            ip: information.ip,
            cn: information.cn,
            groups: information.groups,
            dipExpire: information.dipExpire.map(Double.init),
            dipToken: information.dipToken,
            status: Status(information.status)
        )
    }
}

extension DedicatedIPInformation.Status {
    init(_ status: PIAAccount.DedicatedIPInformation.Status) {
        switch status {
        case .active: self = .active
        case .expired: self = .expired
        case .invalid: self = .invalid
        case .error: self = .error
        }
    }
}
