import CLibmodbus
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// A libmodbus failure. `errno` is captured immediately after the failing call.
public struct ModbusError: Error, CustomStringConvertible, Equatable, Sendable {
    public let errnoValue: Int32
    public let message: String
    public var description: String { "Modbus error (\(errnoValue)): \(message)" }

    /// Modbus exception codes are reported by libmodbus as `EMBXILFUN + n` (e.g. illegal data address).
    // (EMBX* are composite C macros, which Swift cannot import, so rebuild them.)
    public var isIllegalFunction: Bool { errnoValue == Self.exception(Int32(MODBUS_EXCEPTION_ILLEGAL_FUNCTION)) }
    public var isIllegalDataAddress: Bool { errnoValue == Self.exception(Int32(MODBUS_EXCEPTION_ILLEGAL_DATA_ADDRESS)) }
    private static func exception(_ code: Int32) -> Int32 { Int32(MODBUS_ENOBASE) + code }

    init(errno e: Int32 = errno) {
        errnoValue = e
        message = String(cString: modbus_strerror(e))
    }
    init(message: String) { errnoValue = EINVAL; self.message = message }

    /// libmodbus returns -1 on failure and the item count (>= 0) otherwise.
    @discardableResult
    static func check(_ rc: Int32) throws -> Int32 {
        if rc < 0 { throw ModbusError() }
        return rc
    }
}
