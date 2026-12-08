import Dispatch
import Testing
@testable import Modbus

@Suite(.serialized) struct RoundTripTests {
    /// Starts a server on a background queue and returns once its socket is listening.
    func startServer(port: Int) throws -> Server {
        let server = try Server(port: port, coils: 16, discreteInputs: 16, holdingRegisters: 32, inputRegisters: 32)
        let ready = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { try? server.run { ready.signal() } }
        #expect(ready.wait(timeout: .now() + 5) == .success)
        return server
    }
    func connect(_ port: Int) throws -> Client {
        let c = try Client(host: "127.0.0.1", port: port)
        try c.connect()
        return c
    }

    @Test("REQ-MODBUS-001, REQ-MODBUS-003")
    func readHoldingRegistersInAddressOrder() throws {
        let server = try startServer(port: 41502); defer { server.stop() }
        let client = try connect(41502)
        try server.setHoldingRegister(1234, at: 3)
        try server.setHoldingRegister(1, at: 10); try server.setHoldingRegister(2, at: 11); try server.setHoldingRegister(3, at: 12)
        #expect(try client.readHoldingRegisters(at: 3, count: 1) == [1234])
        #expect(try client.readHoldingRegisters(at: 10, count: 3) == [1, 2, 3])
    }

    @Test("REQ-MODBUS-004")
    func writtenRegistersReachServer() throws {
        let server = try startServer(port: 41503); defer { server.stop() }
        let client = try connect(41503)
        try client.writeRegister(0xBEEF, at: 0)
        try client.writeRegisters([1, 2, 3], at: 10)
        let beef = try server.holdingRegister(at: 0)
        #expect(beef == 0xBEEF)          // full 16-bit range survives
        let triple = try (10...12).map { try server.holdingRegister(at: $0) }
        #expect(triple == [1, 2, 3])
        #expect(try client.readHoldingRegisters(at: 10, count: 3) == [1, 2, 3])
    }

    @Test("REQ-MODBUS-005")
    func readInputRegisters() throws {
        let server = try startServer(port: 41504); defer { server.stop() }
        let client = try connect(41504)
        try server.setInputRegister(777, at: 4)
        #expect(try client.readInputRegisters(at: 4, count: 1) == [777])
    }

    @Test("REQ-MODBUS-006")
    func writtenCoilsReachServer() throws {
        let server = try startServer(port: 41505); defer { server.stop() }
        let client = try connect(41505)
        try client.writeCoil(true, at: 5)
        try client.writeCoils([true, false, true], at: 8)
        let coil5 = try server.coil(at: 5)
        #expect(coil5)
        let coils = try (8...10).map { try server.coil(at: $0) }
        #expect(coils == [true, false, true])
        #expect(try client.readCoils(at: 8, count: 3) == [true, false, true])
    }

    @Test("REQ-MODBUS-007")
    func readDiscreteInputs() throws {
        let server = try startServer(port: 41506); defer { server.stop() }
        let client = try connect(41506)
        try server.setDiscreteInput(true, at: 2)
        #expect(try client.readDiscreteInputs(at: 1, count: 3) == [false, true, false])
    }

    @Test("REQ-MODBUS-008")
    func outOfRangeAddressIsIllegalDataAddress() throws {
        let server = try startServer(port: 41507); defer { server.stop() }
        let client = try connect(41507)
        do { _ = try client.readHoldingRegisters(at: 30, count: 10); Issue.record("expected throw") }
        catch let e as ModbusError { #expect(e.isIllegalDataAddress, "got \(e)") }
    }

    @Test("REQ-MODBUS-009")
    func invalidCountRejectedBeforeAnyNetworkIO() throws {
        // Never connected: a request that reached libmodbus would fail with a connection error instead,
        // so the "count must be" message proves the Client rejected it locally.
        let client = try Client(host: "127.0.0.1", port: 41599)
        for (count, call) in [(0, "regs"), (126, "regs"), (0, "bits"), (2001, "bits")] {
            do {
                if call == "regs" { _ = try client.readHoldingRegisters(at: 0, count: count) }
                else { _ = try client.readCoils(at: 0, count: count) }
                Issue.record("expected throw for \(call) count \(count)")
            } catch let e as ModbusError { #expect(e.message.contains("count must be"), "got \(e)") }
        }
    }

    @Test("REQ-MODBUS-002")
    func connectFailureThrows() throws {
        let client = try Client(host: "127.0.0.1", port: 41598)
        #expect(throws: ModbusError.self) { try client.connect() }
    }

    @Test("REQ-MODBUS-010")
    func serverAccessorsRejectIndexesOutsideTheMap() throws {
        let server = try Server(port: 41508, coils: 4, discreteInputs: 4, holdingRegisters: 4, inputRegisters: 4)
        for bad in [-1, 4, 1_000_000] {
            #expect(throws: ModbusError.self) { try server.setHoldingRegister(1, at: bad) }
            #expect(throws: ModbusError.self) { _ = try server.holdingRegister(at: bad) }
            #expect(throws: ModbusError.self) { try server.setInputRegister(1, at: bad) }
            #expect(throws: ModbusError.self) { try server.setCoil(true, at: bad) }
            #expect(throws: ModbusError.self) { _ = try server.coil(at: bad) }
            #expect(throws: ModbusError.self) { try server.setDiscreteInput(true, at: bad) }
        }
        try server.setHoldingRegister(9, at: 3)                       // the last valid index still works
        let last = try server.holdingRegister(at: 3)
        #expect(last == 9)
    }
}
