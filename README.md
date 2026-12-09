<p align="center"><img src="docs/swift.png" width="280" alt="Swift"></p>

<h1 align="center">-ོ Swift Modbus</h1>

<p align="center"><b>Wrapped</b> · C library: <a href="https://libmodbus.org/">libmodbus</a> (via Conan)</p>

<p align="center"><sub>Not affiliated with Apple. Swift and the Swift logo are trademarks of Apple Inc.</sub></p>

A small Swift wrapper around [libmodbus](https://libmodbus.org/) (Modbus TCP and RTU), with the C
library supplied by [Conan Center](https://conan.io/center/recipes/libmodbus) instead of vendored sources.
Sister project of [swift-opcua](https://github.com/North-Zen/swift-opcua).

> Status: early. Master (client) over TCP/RTU, and a simple TCP slave (server) for simulators/tests.
> Behavior is defined in [SPEC.md](SPEC.md) (EARS + RFC 2119); every requirement ID appears in a test name, checked by `scripts/check-spec.sh`.

## How it fits together

```
conanfile.txt ──conan install──▶ libmodbus (static) + .conan/libmodbus.pc
                                        │  pkg-config
Package.swift: CLibmodbus (systemLibrary) ◀┘
               Modbus (Swift API: Client, Server, ModbusError)
```

## Build

Requires Swift 6, [Conan 2](https://conan.io), CMake and pkg-config (`brew install conan cmake pkgconf`).

```sh
./scripts/bootstrap.sh        # conan install
source scripts/env.sh         # points PKG_CONFIG_PATH at .conan/
swift build
swift test
```

## Use

```swift
import Modbus

// Master
let client = try Client(host: "192.168.1.10", port: 502)
try client.setUnit(1)
try client.setResponseTimeout(2)
try client.connect()
let regs = try client.readHoldingRegisters(at: 0, count: 10)   // [UInt16]
try client.writeRegister(1234, at: 5)
try client.writeCoil(true, at: 0)

// Serial RTU
let rtu = try Client(serialDevice: "/dev/tty.usbserial-0001", baud: 19200, parity: .even)

// Simulated slave
let server = try Server(port: 1502, holdingRegisters: 100)
try server.setHoldingRegister(42, at: 0)   // throws ModbusError for an index outside the map
Thread.detachNewThread { try? server.run() }
```

Addresses are 0-based protocol addresses (not the 4xxxx/3xxxx "register numbers" some PLC docs use).
Modbus exceptions surface as `ModbusError`, e.g. `error.isIllegalDataAddress`.

## Notes

- Tested on macOS (arm64), TCP only. **RTU is untested** (no serial hardware). Linux is untested.
- `Server` serves one connection at a time; not meant for production slaves.
- Not covered yet: read/write-multiple (FC23), mask write, device-id, ASCII, async API.
- VS Code: `.vscode/settings.json` sets `PKG_CONFIG_PATH` and the Testing flags needed on Command Line Tools.
  Run `./scripts/bootstrap.sh` once first.

## License

MIT for this wrapper. libmodbus is LGPL-2.1+ and is linked statically here; if you redistribute binaries,
check that its terms work for you.
