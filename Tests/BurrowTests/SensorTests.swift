import Testing
@testable import Burrow

struct SensorTests {
    @Test func averagesCPUAndChoosesFastestFan() {
        let values = SensorValues(temperatures: [48, 52, .nan, 200, 0], speeds: [800, 1020, -1, .infinity])
        #expect(values.degrees == "50°C")
        #expect(values.speed == "1020 RPM")
        #expect(SensorValues(speeds: [0]).speed == "0 RPM")
        #expect(SensorValues().speed == "–")
        #expect(SensorValues().degrees == "–")
    }

    @MainActor @Test func independentReadouts() {
        let data = SensorValues(temperatures: [43], speeds: [1200])
        let metrics = TrayMetrics()
        let base = metrics.image(options: TrayOptions(), sensors: data)
        #expect(base.size.width == 124)
        let temperature = metrics.image(options: .init(cpu: false, memory: false, network: false, temperature: true), sensors: data)
        #expect(temperature.size.width == 64)
        #expect(temperature.accessibilityDescription?.contains("43°C") == true)
        #expect(temperature.accessibilityDescription?.contains("RPM") == false)
        let fan = metrics.image(options: .init(fan: true), sensors: data)
        #expect(fan.size.width == 188)
        #expect(fan.accessibilityDescription?.contains("1200 RPM") == true)
        #expect(fan.accessibilityDescription?.contains("43°C") == false)
    }
}
