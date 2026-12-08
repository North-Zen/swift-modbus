# swift-modbus: Behavior Specification

Follows `IF1010` (Informatics Standard): ISO/IEC/IEEE 29148 (unique ID, one behavior per rule, verifiable),
EARS sentence patterns, RFC 2119 / RFC 8174 keywords, and Gherkin scenarios.
Only the capitalized words MUST, MUST NOT, and MAY carry normative meaning (RFC 8174). `SHOULD` is not used.

Scope: `Modbus.Client` (master) and `Modbus.Server` (TCP slave with an in-memory map), on libmodbus 3.1.x.
Addresses are 0-based protocol addresses. Test coverage is **Modbus/TCP only**.

## Requirements

| ID | EARS rule | Verified by test |
| :-- | :-- | :-- |
| REQ-MODBUS-001 | WHEN a Server listens on the host and port, the Client MUST complete `connect`. | `REQ-MODBUS-001` |
| REQ-MODBUS-002 | IF no Server listens on the host and port, THEN the Client MUST throw `ModbusError` from `connect`. | `REQ-MODBUS-002` |
| REQ-MODBUS-003 | WHEN the Client reads holding registers, the Client MUST return the Server values in address order. | `REQ-MODBUS-003` |
| REQ-MODBUS-004 | WHEN a register write completes, the Server MUST hold the written 16-bit values at the written addresses. | `REQ-MODBUS-004` |
| REQ-MODBUS-005 | WHEN the Client reads input registers, the Client MUST return the Server input register values. | `REQ-MODBUS-005` |
| REQ-MODBUS-006 | WHEN a coil write completes, the Server MUST hold the written coil states, and `readCoils` MUST return them. | `REQ-MODBUS-006` |
| REQ-MODBUS-007 | WHEN the Client reads discrete inputs, the Client MUST return the Server discrete input states. | `REQ-MODBUS-007` |
| REQ-MODBUS-008 | IF a request exceeds the Server map, THEN the Client MUST throw `ModbusError` with `isIllegalDataAddress` true. | `REQ-MODBUS-008` |
| REQ-MODBUS-009 | IF the read count is outside the protocol limit, THEN the Client MUST throw `ModbusError` before any network I/O. | `REQ-MODBUS-009` |
| REQ-MODBUS-010 | IF a Server register or coil accessor receives an index outside the map, THEN it MUST throw `ModbusError` and MUST NOT read or write memory. | `REQ-MODBUS-010` |

Protocol limits for REQ-MODBUS-009: 1 to 125 registers, 1 to 2000 bits per read.

## Scenarios (Gherkin)

```gherkin
Scenario: REQ-MODBUS-003 Read holding registers in order
  Given a Server whose holding registers 10, 11, and 12 hold 1, 2, and 3
  When the Client reads 3 holding registers at address 10
  Then the Client gets [1, 2, 3]

Scenario: REQ-MODBUS-004 Write reaches the Server
  Given a connected Client
  When the Client writes 0xBEEF to register 0 and [1, 2, 3] to registers 10 to 12
  Then the Server holds 0xBEEF at register 0 and 1, 2, 3 at registers 10 to 12

Scenario: REQ-MODBUS-006 Coils round trip
  Given a connected Client
  When the Client writes coil 5 true and coils 8 to 10 as [true, false, true]
  Then the Server holds those states and `readCoils` at 8 for 3 returns [true, false, true]

Scenario: REQ-MODBUS-008 Illegal data address
  Given a Server with 32 holding registers
  When the Client reads 10 registers at address 30
  Then the Client throws `ModbusError` with `isIllegalDataAddress` true

Scenario: REQ-MODBUS-009 Invalid count is rejected locally
  Given a Client that never connected
  When the Client reads holding registers with count 0 or 126, or coils with count 0 or 2001
  Then the Client throws `ModbusError` whose message says "count must be"

Scenario: REQ-MODBUS-002 No slave
  Given no Server listens on port 41598
  When the Client calls `connect`
  Then the Client throws `ModbusError`
```

The remaining rules (001, 005, 007) follow the same Given/When/Then shape; see the test named after each ID.

## Known gaps (not requirements)

These behaviors are **not specified and not tested**: RTU (serial) transport, unit/slave id (`setUnit`),
`setResponseTimeout`, more than one connection to the Server, mask-write, read/write-multiple (FC23), device identification, response timeouts under a slow slave, concurrent use of
one Client from several threads, and Linux.

## Out of scope for this layer

`IF1010` Layer 4 (JSON Schema + AsyncAPI) describes fixed topics and payloads. Modbus has no topic or payload
schema of its own, because register maps are device-specific. Apply Layer 4 in the application that interprets the registers.
