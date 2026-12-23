import Foundation

public struct AudioDeviceInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let deviceID: UInt32
    public let isInput: Bool
    public let isOutput: Bool

    public init(id: String, name: String, deviceID: UInt32, isInput: Bool, isOutput: Bool) {
        self.id = id
        self.name = name
        self.deviceID = deviceID
        self.isInput = isInput
        self.isOutput = isOutput
    }
}
