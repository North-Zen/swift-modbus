import CLibmodbus
import Foundation

public enum Parity: UInt8, Sendable { case none = 78, even = 69, odd = 79 }   // 'N' 'E' 'O'

/// A blocking Modbus master over TCP or RTU (serial). Calls are serialised with a lock.
public final class Client: @unchecked Sendable {
    private var ctx: OpaquePointer?
    private let lock = NSLock()

    /// Modbus/TCP.
    public init(host: String, port: Int = 502) throws {
        guard let c = modbus_new_tcp(host, Int32(port)) else { throw ModbusError() }
        ctx = c
    }

    /// Modbus RTU over a serial device such as `/dev/tty.usbserial-0001`.
    public init(serialDevice: String, baud: Int = 9600, parity: Parity = .none,
                dataBits: Int = 8, stopBits: Int = 1) throws {
        guard let c = modbus_new_rtu(serialDevice, Int32(baud), CChar(parity.rawValue),
                                     Int32(dataBits), Int32(stopBits)) else { throw ModbusError() }
        ctx = c
    }

    deinit { if let ctx { modbus_close(ctx); modbus_free(ctx) } }

    public func connect() throws { try locked { _ = try ModbusError.check(modbus_connect($0)) } }
    public func close() { lock.lock(); if let ctx { modbus_close(ctx) }; lock.unlock() }

    /// Unit/slave id (1...247 for RTU; TCP usually ignores it or uses 0xFF).
    public func setUnit(_ id: Int) throws { try locked { _ = try ModbusError.check(modbus_set_slave($0, Int32(id))) } }

    public func setResponseTimeout(_ seconds: TimeInterval) throws {
        let s = UInt32(seconds.rounded(.down))
        let us = UInt32(((seconds - Double(s)) * 1_000_000).rounded())
        try locked { _ = try ModbusError.check(modbus_set_response_timeout($0, s, us)) }
    }

    // MARK: Reads (addresses are 0-based protocol addresses)

    public func readCoils(at address: Int, count: Int) throws -> [Bool] {
        try readBits(address, count, modbus_read_bits)
    }
    public func readDiscreteInputs(at address: Int, count: Int) throws -> [Bool] {
        try readBits(address, count, modbus_read_input_bits)
    }
    public func readHoldingRegisters(at address: Int, count: Int) throws -> [UInt16] {
        try readRegs(address, count, modbus_read_registers)
    }
    public func readInputRegisters(at address: Int, count: Int) throws -> [UInt16] {
        try readRegs(address, count, modbus_read_input_registers)
    }

    // MARK: Writes

    public func writeCoil(_ value: Bool, at address: Int) throws {
        try locked { _ = try ModbusError.check(modbus_write_bit($0, Int32(address), value ? 1 : 0)) }
    }
    public func writeRegister(_ value: UInt16, at address: Int) throws {
        try locked { _ = try ModbusError.check(modbus_write_register($0, Int32(address), value)) }
    }
    public func writeCoils(_ values: [Bool], at address: Int) throws {
        let bytes = values.map { UInt8($0 ? 1 : 0) }
        try locked { c in
            _ = try ModbusError.check(modbus_write_bits(c, Int32(address), Int32(bytes.count), bytes))
        }
    }
    public func writeRegisters(_ values: [UInt16], at address: Int) throws {
        try locked { c in
            _ = try ModbusError.check(modbus_write_registers(c, Int32(address), Int32(values.count), values))
        }
    }

    // MARK: Internals

    private typealias BitReader = (OpaquePointer?, Int32, Int32, UnsafeMutablePointer<UInt8>?) -> Int32
    private typealias RegReader = (OpaquePointer?, Int32, Int32, UnsafeMutablePointer<UInt16>?) -> Int32

    private func readBits(_ addr: Int, _ n: Int, _ fn: BitReader) throws -> [Bool] {
        try checkCount(n, max: Int(MODBUS_MAX_READ_BITS))
        var buf = [UInt8](repeating: 0, count: n)
        try locked { _ = try ModbusError.check(fn($0, Int32(addr), Int32(n), &buf)) }
        return buf.map { $0 != 0 }
    }
    private func readRegs(_ addr: Int, _ n: Int, _ fn: RegReader) throws -> [UInt16] {
        try checkCount(n, max: Int(MODBUS_MAX_READ_REGISTERS))
        var buf = [UInt16](repeating: 0, count: n)
        try locked { _ = try ModbusError.check(fn($0, Int32(addr), Int32(n), &buf)) }
        return buf
    }
    private func checkCount(_ n: Int, max: Int) throws {
        guard (1...max).contains(n) else { throw ModbusError(message: "count must be 1...\(max)") }
    }
    private func locked<R>(_ body: (OpaquePointer) throws -> R) throws -> R {
        lock.lock(); defer { lock.unlock() }
        guard let ctx else { throw ModbusError(message: "client closed") }
        return try body(ctx)
    }
}
