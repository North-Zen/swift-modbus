import Foundation
import Modbus

// Usage: modbus-demo <host> [port] [address] [count]   — reads holding registers.
let a = CommandLine.arguments.dropFirst()
guard let host = a.first else { print("usage: modbus-demo <host> [port=502] [address=0] [count=10]"); exit(2) }
let port = a.dropFirst().first.flatMap(Int.init) ?? 502
let address = a.dropFirst(2).first.flatMap(Int.init) ?? 0
let count = a.dropFirst(3).first.flatMap(Int.init) ?? 10
do {
    let client = try Client(host: host, port: port)
    try client.setResponseTimeout(2)
    try client.connect()
    print("holding[\(address)..<\(address + count)] =", try client.readHoldingRegisters(at: address, count: count))
} catch {
    print("Error:", error); exit(1)
}
