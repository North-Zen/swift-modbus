import CLibmodbus
import Foundation

/// A Modbus/TCP slave backed by an in-memory register map. Useful for simulators and tests.
/// Serves one connection at a time.
public final class Server: @unchecked Sendable {
    private var ctx: OpaquePointer?
    private var map: UnsafeMutablePointer<modbus_mapping_t>?
    private let lock = NSLock()
    private let stopFlag = Flag()
    private let host: String, port: Int

    public init(host: String = "127.0.0.1", port: Int = 1502,
                coils: Int = 100, discreteInputs: Int = 100,
                holdingRegisters: Int = 100, inputRegisters: Int = 100) throws {
        self.host = host; self.port = port
        guard let c = modbus_new_tcp(host, Int32(port)) else { throw ModbusError() }
        ctx = c
        guard let m = modbus_mapping_new(Int32(coils), Int32(discreteInputs),
                                         Int32(holdingRegisters), Int32(inputRegisters)) else {
            let e = ModbusError(); modbus_free(c); ctx = nil; throw e
        }
        map = m
    }

    deinit {
        if let map { modbus_mapping_free(map) }
        if let ctx { modbus_free(ctx) }
    }

    // MARK: Register map access (thread-safe; indexes are 0-based)

    public func setHoldingRegister(_ value: UInt16, at i: Int) { lock.lock(); map!.pointee.tab_registers[i] = value; lock.unlock() }
    public func holdingRegister(at i: Int) -> UInt16 { lock.lock(); defer { lock.unlock() }; return map!.pointee.tab_registers[i] }
    public func setInputRegister(_ value: UInt16, at i: Int) { lock.lock(); map!.pointee.tab_input_registers[i] = value; lock.unlock() }
    public func setCoil(_ value: Bool, at i: Int) { lock.lock(); map!.pointee.tab_bits[i] = value ? 1 : 0; lock.unlock() }
    public func coil(at i: Int) -> Bool { lock.lock(); defer { lock.unlock() }; return map!.pointee.tab_bits[i] != 0 }
    public func setDiscreteInput(_ value: Bool, at i: Int) { lock.lock(); map!.pointee.tab_input_bits[i] = value ? 1 : 0; lock.unlock() }

    // MARK: Serving

    /// Listens and serves until `stop()`. `onListening` fires once the socket is bound,
    /// so callers can avoid sleeping before connecting.
    public func run(onListening: (@Sendable () -> Void)? = nil) throws {
        let listenFD = modbus_tcp_listen(ctx, 1)
        guard listenFD >= 0 else { throw ModbusError() }
        defer { close(listenFD) }
        onListening?()

        while !stopFlag.get() {
            guard waitReadable(listenFD) else { continue }
            var fd = listenFD
            let clientFD = modbus_tcp_accept(ctx, &fd)
            guard clientFD >= 0 else { continue }
            serve(clientFD: clientFD)
        }
    }

    public func stop() { stopFlag.set(true) }

    private func serve(clientFD: Int32) {
        defer { close(clientFD) }
        var query = [UInt8](repeating: 0, count: Int(MODBUS_TCP_MAX_ADU_LENGTH))
        while !stopFlag.get() {
            // Poll *outside* the lock, so register accessors from other threads are never starved.
            guard waitReadable(clientFD) else { continue }
            lock.lock()
            let n = modbus_receive(ctx, &query)
            if n > 0 { _ = modbus_reply(ctx, query, n, map) }
            lock.unlock()
            if n < 0 { return }          // peer closed or protocol error
        }
    }

    /// Waits up to 50 ms for `fd` to become readable.
    private func waitReadable(_ fd: Int32) -> Bool {
        var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        return poll(&p, 1, 50) > 0
    }
}

private final class Flag: @unchecked Sendable {
    private let l = NSLock(); private var v = false
    func set(_ x: Bool) { l.lock(); v = x; l.unlock() }
    func get() -> Bool { l.lock(); defer { l.unlock() }; return v }
}
