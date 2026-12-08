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

    @Test func holdingRegistersRoundTrip() throws {
        let server = try startServer(port: 41502); defer { server.stop() }
        let client = try connect(41502)

        server.setHoldingRegister(1234, at: 3)
        #expect(try client.readHoldingRegisters(at: 3, count: 1) == [1234])

        try client.writeRegister(0xBEEF, at: 0)
        try client.writeRegisters([1, 2, 3], at: 10)
        #expect(try client.readHoldingRegisters(at: 0, count: 1) == [0xBEEF])
        #expect(try client.readHoldingRegisters(at: 10, count: 3) == [1, 2, 3])
        #expect(server.holdingRegister(at: 11) == 2)          // server sees the master's write
    }

    @Test func coilsAndDiscreteInputs() throws {
        let server = try startServer(port: 41503); defer { server.stop() }
        let client = try connect(41503)

        try client.writeCoil(true, at: 5)
        try client.writeCoils([true, false, true], at: 8)
        #expect(server.coil(at: 5))
        #expect(try client.readCoils(at: 8, count: 3) == [true, false, true])

        server.setDiscreteInput(true, at: 2)
        #expect(try client.readDiscreteInputs(at: 1, count: 3) == [false, true, false])

        server.setInputRegister(777, at: 4)
        #expect(try client.readInputRegisters(at: 4, count: 1) == [777])
    }

    @Test func outOfRangeAddressIsIllegalDataAddress() throws {
        let server = try startServer(port: 41504); defer { server.stop() }
        let client = try connect(41504)
        do { _ = try client.readHoldingRegisters(at: 30, count: 10); Issue.record("expected throw") }
        catch let e as ModbusError { #expect(e.isIllegalDataAddress, "got \(e)") }
    }

    @Test func invalidCountRejectedLocally() throws {
        let client = try Client(host: "127.0.0.1", port: 41599)   // never connected: must fail before I/O
        #expect(throws: ModbusError.self) { try client.readHoldingRegisters(at: 0, count: 0) }
        #expect(throws: ModbusError.self) { try client.readHoldingRegisters(at: 0, count: 126) }
    }

    @Test func connectFailureThrows() throws {
        let client = try Client(host: "127.0.0.1", port: 41598)
        #expect(throws: ModbusError.self) { try client.connect() }
    }
}
