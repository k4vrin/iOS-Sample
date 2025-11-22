# iOS Sample App

A comprehensive iOS Device Firmware Update (DFU) solution leveraging the Nordic Semiconductor DFU Library, implemented in Swift with SwiftUI and Combine. The bundle identifier is now `dev.kavrin.iosSample` so it can be published under your account.

## Architecture

### Component Diagram
```mermaid
graph TD
    UI[SwiftUI Views] -->|User actions| Manager[DFUManager]
    Manager --> State[DFUState]
    Manager --> File[DFUFileManager]
    Manager --> Network[DFUNetworkManager]
    Manager --> Lib[NordicDFU Library]
    Lib --> BLE[BLE Peripheral]
    State --> UI
    File --> Manager
    Network --> Manager
```

### Sequence Diagram
```mermaid
sequenceDiagram
    participant U as User
    participant V as DFUView
    participant M as DFUManager
    participant N as NordicDFU
    participant P as Peripheral

    U->>V: Tap "Scan"
    V->>M: startScanning()
    M->>CBC: scanForPeripherals
    CBC-->>M: didDiscover(peripheral)
    M->>V: updateState(.deviceConnecting)
    U->>V: Select device & firmware
    V->>M: startDFU(device, firmware)
    M->>Network: downloadFirmware()
    Network-->>M: firmwareData
    M->>Lib: initiate DFU
    Lib-->>M: dfuProgressDidChange()
    M->>V: updateState(.progressChanged)
    Lib-->>M: dfuStateDidChange(.completed)
    M->>V: updateState(.dfuCompleted)
```

## Core Modules

- **DFUManager** (`DFU/DFUManager.swift`): Orchestrates scanning, connection, DFU lifecycle, background tasks, retry logic, and integrates NordicDFU delegates.
- **DFUState** (`DFU/DFUState.swift`): Enumerates all DFU states and equatable comparisons for UI updates.
- **DFUFileManager** (`DFU/DFUFileManager.swift`): Validates and manages firmware files locally.
- **DFUNetworkManager** (`DFU/DFUNetworkManager.swift`): Downloads firmware packages with progress and error handling.
- **DFUConfiguration** (`DFU/DFUConfiguration.swift`): Centralizes constants like timeouts, retry limits, and background settings.
- **Views** (`Views/*.swift`): SwiftUI interfaces for device scanning, DFU progress, and status display.

## Features

- Real-time progress with speed and ETA
- Background updates via `bluetooth-central` mode
- Robust error handling with retry
- Multi-part firmware support
- SwiftUI + Combine reactive UI
- File integrity checks and network download

## Getting Started

### Prerequisites

- Xcode 13.0+ with Swift 5.5+
- iOS 12.0+
- CocoaPods installed

### Installation

```bash
cd "iOS Sample"
pod install
open "iOS Sample.xcworkspace"
```

### Permissions

Ensure `Info.plist` includes:
- `NSBluetoothAlwaysUsageDescription`
- `NSBluetoothPeripheralUsageDescription`
- `UIBackgroundModes`: `bluetooth-central`

### Running the App

1. Select a physical iOS device
2. Build and Run the `iOS Sample` scheme
3. Tap **Scan** to discover DFU-capable peripherals
4. Pick a device and firmware to start the update

### Running Tests

```bash
xcodebuild test -workspace "iOS Sample.xcworkspace" -scheme "iOS Sample" -destination 'platform=iOS Simulator,name=iPhone 12'
```

## Contribution

Pull requests are welcome. For major changes, open an issue first to discuss patches.

---
*Generated on July 21, 2025*
