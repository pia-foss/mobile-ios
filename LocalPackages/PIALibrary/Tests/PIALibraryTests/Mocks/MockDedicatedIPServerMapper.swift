import Foundation

@testable import PIALibrary

final class MockDedicatedIPServerMapper: DedicatedIPServerMapperType, @unchecked Sendable {
    var result: Result<[Server], ClientError> = .success([])

    private(set) var mappedDedicatedIPs: [DedicatedIPInformation] = []

    func map(dedicatedIps: [DedicatedIPInformation]) -> Result<[Server], ClientError> {
        mappedDedicatedIPs = dedicatedIps
        return result
    }
}
