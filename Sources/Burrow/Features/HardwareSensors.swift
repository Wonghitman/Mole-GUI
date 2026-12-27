import Foundation
import IOKit

struct SensorValues: Equatable, Sendable {
    var temperature: Int?
    var rpm: Int?

    var degrees: String { temperature.map { "\($0)°C" } ?? "–" }
    var speed: String { rpm.map { "\($0) RPM" } ?? "–" }

    init(temperatures: [Float] = [], speeds: [Float] = []) {
        let valid = temperatures.filter { $0.isFinite && (1...125).contains($0) }
        if !valid.isEmpty { temperature = Int((valid.reduce(0, +) / Float(valid.count)).rounded()) }
        rpm = speeds.filter { $0.isFinite && (0...20000).contains($0) }.max().map { Int($0.rounded()) }
    }
}

/// Apple silicon SMC telemetry. Only reads key metadata and values. Missing keys are normal.
enum HardwareSensors {
    static func sample(cpu: Bool, fan: Bool) async -> SensorValues {
        guard cpu || fan else { return SensorValues() }
        return await Task.detached(priority: .utility) {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
            guard service != 0 else { return SensorValues() }
            defer { IOObjectRelease(service) }
            var port: io_connect_t = 0
            guard IOServiceOpen(service, mach_task_self_, 0, &port) == KERN_SUCCESS else { return SensorValues() }
            defer { IOServiceClose(port) }

            // Tp and Te sensors cover performance and efficiency clusters. Report their mean.
            let keys = ["Tp0j","Tp0g","Tp09","Tp07","Tp0m","Tp0L","Tp0I","Tp0d","Tp0E","Tp0G",
                        "Tp0b","Tp05","Te07","Te08","Te09","Te0c","Te0h","Te0i"]
            let temperatures = cpu ? keys.compactMap { read($0, port) } : []
            var speeds = [Float]()
            if fan {
                let count = read("FNum", port) ?? 1
                if (1...8).contains(count) {
                    speeds = (0..<Int(count)).compactMap { read("F\($0)Ac", port) }
                }
            }
            return SensorValues(temperatures: temperatures, speeds: speeds)
        }.value
    }

    private static func read(_ key: String, _ port: io_connect_t) -> Float? {
        // Layout of the 80-byte AppleSMC user-client message, selector 2.
        let keySize = 28, type = 32, result = 40, command = 42, payload = 48
        guard key.utf8.count == 4 else { return nil }
        var request = [UInt8](repeating: 0, count: 80)
        request.replaceSubrange(0..<4, with: key.utf8.reversed())
        var reply = [UInt8](repeating: 0, count: 80)
        func send(_ operation: UInt8) -> Bool {
            request[command] = operation
            var size = 80
            return IOConnectCallStructMethod(port, 2, &request, 80, &reply, &size) == KERN_SUCCESS
                && size == 80 && reply[result] == 0
        }
        guard send(9) else { return nil } // read key info
        let format = String(decoding: reply[type..<(type + 4)].reversed(), as: UTF8.self)
        let length = reply.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: keySize, as: UInt32.self) }
        guard length <= 4 else { return nil }
        request[keySize] = UInt8(length)
        guard send(5) else { return nil } // read bytes
        switch (format, length) {
        case ("flt ", 4): return reply.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: payload, as: Float.self) }
        case ("ui8 ", 1): return Float(reply[payload])
        default: return nil
        }
    }
}
