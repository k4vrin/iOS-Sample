//
//  DFUManager.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import Foundation
import CoreBluetooth
import Combine
import NordicDFU
import UIKit

/// Main DFU orchestrator class handling the complete DFU workflow
@MainActor
class DFUManager: NSObject, ObservableObject {
    @Published var currentState: DFUState = .idle
    @Published var isScanning = false
    @Published var discoveredDevices: [DiscoveredDevice] = []
    @Published var selectedDevice: DiscoveredDevice?
    @Published var currentProgress: DFUProgress?
    
    // Core Bluetooth
    private var centralManager: CBCentralManager!
    private var scanTimer: Timer?
    
    // DFU Service
    private var dfuServiceController: DFUServiceController?
    private var dfuInitiator: DFUServiceInitiator?
    
    // Progress Tracking
    private var progressTimer: Timer?
    private var transferStartTime: Date?
    private var lastProgressUpdate: Date?
    private var speedSamples: [(Date, Int)] = []
    
    // Background Task
    private var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid
    
    // File Management
    private let fileManager = DFUFileManager()
    private let networkManager = DFUNetworkManager()
    
    // Retry Logic
    private var retryCount = 0
    private var maxRetries = DFUConfiguration.maxRetryAttempts
    
    override init() {
        super.init()
        setupCentralManager()
        createFirmwareDirectory()
    }
    
    deinit {
        let stop = stopScanning
        let end = endBackgroundTask
        Task { @MainActor in
            stop()
            end()
        }
    }
    
    // MARK: - Setup
    
    private func setupCentralManager() {
        centralManager = CBCentralManager(delegate: self, queue: nil, options: [
            CBCentralManagerOptionRestoreIdentifierKey: "DFUCentralManager"
        ])
    }
    
    private func createFirmwareDirectory() {
        try? FileManager.default.createDirectory(
            at: DFUConfiguration.firmwareDirectory,
            withIntermediateDirectories: true
        )
    }
    
    // MARK: - Public API
    
    /// Start scanning for DFU devices
    func startScanning() {
        guard centralManager.state == .poweredOn else {
            updateState(.dfuFailed(error: "Bluetooth is not powered on", errorType: .bluetoothDisabled))
            return
        }
        
        isScanning = true
        discoveredDevices.removeAll()
        
        let services = [DFUConfiguration.dfuServiceUUID, DFUConfiguration.legacyDfuServiceUUID]
        centralManager.scanForPeripherals(withServices: services, options: [
            CBCentralManagerScanOptionAllowDuplicatesKey: false
        ])
        
        // Stop scanning after timeout
        scanTimer = Timer.scheduledTimer(withTimeInterval: DFUConfiguration.scanDuration, repeats: false) { _ in
            self.stopScanning()
        }
    }
    
    /// Stop device scanning
    func stopScanning() {
        isScanning = false
        centralManager.stopScan()
        scanTimer?.invalidate()
        scanTimer = nil
    }
    
    /// Start DFU process with firmware file
    func startDFU(device: DiscoveredDevice, firmwareData: Data) async {
        selectedDevice = device
        retryCount = 0
        
        await performDFU(device: device, firmwareData: firmwareData)
    }
    
    /// Start DFU process with firmware URL
    func startDFU(device: DiscoveredDevice, firmwareURL: URL) async {
        selectedDevice = device
        retryCount = 0
        
        do {
            updateState(.updateServiceStarted)
            var firmwareData: Data
            
            if firmwareURL.isFileURL {
                // Try security-scoped access if needed
                let didStart = firmwareURL.startAccessingSecurityScopedResource()
                if didStart { defer { firmwareURL.stopAccessingSecurityScopedResource() } }
                firmwareData = try Data(contentsOf: firmwareURL)
            } else {
                firmwareData = try await networkManager.downloadFirmware(from: firmwareURL)
            }
            print("Firmware data size: \(firmwareData.count) bytes")
            await performDFU(device: device, firmwareData: firmwareData)
        } catch {
            updateState(.dfuFailed(error: error.localizedDescription, errorType: .invalidFirmware))
        }
    }
    
    /// Pause DFU process
    func pauseDFU() {
        dfuServiceController?.pause()
    }
    
    /// Resume DFU process
    func resumeDFU() {
        dfuServiceController?.resume()
    }
    
    /// Abort DFU process
    func abortDFU() {
        dfuServiceController?.abort()
        updateState(.dfuAborted)
        cleanup()
    }

    /// Reset all runtime state to initial launch conditions
    func resetState() {
        stopScanning()
        dfuServiceController?.abort()
        cleanup()
        selectedDevice = nil
        discoveredDevices.removeAll()
        currentProgress = nil
        retryCount = 0
        updateState(.idle)
    }
    
    // MARK: - Private Methods
    
    private func performDFU(device: DiscoveredDevice, firmwareData: Data) async {
        startBackgroundTask()
        
        do {
            // Validate firmware
            guard fileManager.validateFirmware(firmwareData) else {
                throw DFUError.invalidFirmware("Invalid firmware file format")
            }
            print("Firmware file is valid.")
            // Create firmware object - use zipFile parameter instead of data
            let firmware = try DFUFirmware(zipFile: firmwareData)
            print("Firmware object created successfully.")
            // Setup DFU initiator - use the newer API with a dispatch queue
            let queue = DispatchQueue(label: "com.dfusample.dfu", qos: .userInitiated)
            let dfuInitiator = DFUServiceInitiator(queue: queue)
            dfuInitiator.delegate = self
            dfuInitiator.progressDelegate = self
            dfuInitiator.logger = self
            print("DFU initiator configured.")
            // Configure DFU settings
            dfuInitiator.packetReceiptNotificationParameter = UInt16(DFUConfiguration.packetsReceiptNotificationsValue)
            dfuInitiator.enableUnsafeExperimentalButtonlessServiceInSecureDfu = true
            
            self.dfuInitiator = dfuInitiator
            
            updateState(.deviceConnecting)
            
            // Start DFU
            dfuServiceController = dfuInitiator.with(firmware: firmware).start(target: device.peripheral)
            
        } catch {
            updateState(.dfuFailed(error: error.localizedDescription, errorType: .invalidFirmware))
            cleanup()
        }
    }
    
    private func retryDFU() {
        guard retryCount < maxRetries, let device = selectedDevice else {
            updateState(.dfuFailed(error: "Max retry attempts reached", errorType: .transferFailed))
            cleanup()
            return
        }
        
        retryCount += 1
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            // Retry logic here - would need firmware data to be stored
            print("Retrying DFU attempt \(self.retryCount)/\(self.maxRetries)")
        }
    }
    
    private func updateState(_ newState: DFUState) {
        DispatchQueue.main.async {
            self.currentState = newState
        }
    }
    
    private func cleanup() {
        dfuServiceController = nil
        dfuInitiator = nil
        progressTimer?.invalidate()
        progressTimer = nil
        transferStartTime = nil
        speedSamples.removeAll()
        endBackgroundTask()
    }
    
    // MARK: - Background Task Management
    
    private func startBackgroundTask() {
        endBackgroundTask()
        
        backgroundTaskId = UIApplication.shared.beginBackgroundTask(withName: DFUConfiguration.backgroundTaskName) {
            self.endBackgroundTask()
        }
    }
    
    private func endBackgroundTask() {
        if backgroundTaskId != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTaskId)
            backgroundTaskId = .invalid
        }
    }
    
    // MARK: - Progress Tracking
    
    private func startProgressTracking() {
        transferStartTime = Date()
        lastProgressUpdate = Date()
        speedSamples.removeAll()
        
        progressTimer = Timer.scheduledTimer(withTimeInterval: DFUConfiguration.progressUpdateInterval, repeats: true) { _ in
            // Progress tracking will be handled by delegate methods
        }
    }
    
    private func calculateSpeed(bytesTransferred: Int) -> (current: Double, average: Double) {
        let now = Date()
        speedSamples.append((now, bytesTransferred))
        
        // Remove old samples (older than calculation window)
        let cutoffTime = now.timeIntervalSince1970 - DFUConfiguration.speedCalculationWindow
        speedSamples.removeAll { $0.0.timeIntervalSince1970 < cutoffTime }
        
        // Calculate current speed
        var currentSpeed: Double = 0
        if let lastUpdate = lastProgressUpdate,
           let lastSample = speedSamples.dropLast().last {
            let timeDiff = now.timeIntervalSince(lastUpdate)
            let bytesDiff = bytesTransferred - lastSample.1
            currentSpeed = timeDiff > 0 ? Double(bytesDiff) / timeDiff : 0
        }
        
        // Calculate average speed
        var averageSpeed: Double = 0
        if let startTime = transferStartTime {
            let totalTime = now.timeIntervalSince(startTime)
            averageSpeed = totalTime > 0 ? Double(bytesTransferred) / totalTime : 0
        }
        
        lastProgressUpdate = now
        return (currentSpeed, averageSpeed)
    }
}

// MARK: - CBCentralManagerDelegate

extension DFUManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            break // Ready to scan
        case .poweredOff:
            updateState(.dfuFailed(error: "Bluetooth is powered off", errorType: .bluetoothDisabled))
        case .unauthorized:
            updateState(.dfuFailed(error: "Bluetooth permission denied", errorType: .missingPermissions))
        case .unsupported:
            updateState(.dfuFailed(error: "Bluetooth not supported", errorType: .bluetoothDisabled))
        default:
            break
        }
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        let device = DiscoveredDevice(
            peripheral: peripheral,
            advertisementData: advertisementData,
            rssi: RSSI.intValue
        )
        
        // Avoid duplicates
        if !discoveredDevices.contains(where: { $0.peripheral.identifier == peripheral.identifier }) {
            discoveredDevices.append(device)
        }
    }
    
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String : Any]) {
        // Handle state restoration for background operations
        if let peripherals = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] {
            // Restore any ongoing connections
        }
    }
}

// MARK: - Supporting Types

struct DiscoveredDevice: Identifiable, Equatable {
    let id = UUID()
    let peripheral: CBPeripheral
    let advertisementData: [String: Any]
    let rssi: Int
    let discoveredAt = Date()
    
    var name: String {
        return peripheral.name ?? "Unknown Device"
    }
    
    var identifier: String {
        return peripheral.identifier.uuidString
    }
    
    static func == (lhs: DiscoveredDevice, rhs: DiscoveredDevice) -> Bool {
        return lhs.peripheral.identifier == rhs.peripheral.identifier
    }
}

enum DFUError: LocalizedError {
    case invalidFirmware(String)
    case connectionFailed(String)
    case transferFailed(String)
    case validationFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidFirmware(let message):
            return "Invalid firmware: \(message)"
        case .connectionFailed(let message):
            return "Connection failed: \(message)"
        case .transferFailed(let message):
            return "Transfer failed: \(message)"
        case .validationFailed(let message):
            return "Validation failed: \(message)"
        }
    }
}

// MARK: - DFUServiceDelegate

extension DFUManager: DFUServiceDelegate {
    func dfuStateDidChange(to state: NordicDFU.DFUState) {
        switch state {
        case .connecting:
            updateState(.deviceConnecting)
        case .starting:
            updateState(.dfuProcessStarting)
            startProgressTracking()
        case .enablingDfuMode:
            updateState(.enablingDfuMode)
        case .uploading:
            updateState(.dfuProcessStarted)
        case .validating:
            updateState(.firmwareValidating)
        case .disconnecting:
            updateState(.deviceDisconnecting)
        case .completed:
            updateState(.dfuCompleted)
            cleanup()
        case .aborted:
            updateState(.dfuAborted)
            cleanup()
        }
    }
    
    func dfuError(_ error: NordicDFU.DFUError, didOccurWithMessage message: String) {
        let errorType: DFUErrorType
        switch error {
        case .bluetoothDisabled:
            errorType = .bluetoothDisabled
        case .failedToConnect:
            errorType = .connectionFailed
        case .deviceDisconnected:
            errorType = .deviceNotFound
        case .fileNotSpecified, .fileInvalid, .extendedInitPacketRequired, .initPacketRequired:
            errorType = .invalidFirmware
        case .remoteLegacyDFUNotSupported, .remoteLegacyDFUOperationFailed,
             .remoteSecureDFUOpCodeNotSupported, .remoteSecureDFUOperationFailed,
             .remoteExperimentalButtonlessDFUOperationFailed, .remoteButtonlessDFUOperationFailed:
            errorType = .transferFailed
        default:
            errorType = .unknown
        }
         
         updateState(.dfuFailed(error: message, errorType: errorType))
         
         // Attempt retry for recoverable errors
         if errorType == .connectionFailed || errorType == .transferFailed {
             retryDFU()
         } else {
             cleanup()
         }
     }
}

// MARK: - DFUProgressDelegate

extension DFUManager: DFUProgressDelegate {
    func dfuProgressDidChange(for part: Int, outOf totalParts: Int, to progress: Int, currentSpeedBytesPerSecond: Double, avgSpeedBytesPerSecond: Double) {
        let speeds = calculateSpeed(bytesTransferred: Int(progress * totalParts / 100))
        
        let progressInfo = DFUProgress(
            percent: progress,
            speed: currentSpeedBytesPerSecond,
            avgSpeed: avgSpeedBytesPerSecond,
            currentPart: part,
            totalParts: totalParts,
            bytesTransferred: Int(progress * totalParts / 100),
            totalBytes: totalParts * 100 // Simplified calculation
        )
        
        currentProgress = progressInfo
        updateState(.progressChanged(
            percent: progress,
            speed: currentSpeedBytesPerSecond,
            avgSpeed: avgSpeedBytesPerSecond,
            currentPart: part,
            totalParts: totalParts
        ))
    }
}

// MARK: - LoggerDelegate

extension DFUManager: LoggerDelegate {
    func logWith(_ level: LogLevel, message: String) {
        let prefix: String
        switch level {
        case .debug:
            prefix = "[DEBUG]"
        case .verbose:
            prefix = "[VERBOSE]"
        case .info:
            prefix = "[INFO]"
        case .application:
            prefix = "[APP]"
        case .warning:
            prefix = "[WARNING]"
        case .error:
            prefix = "[ERROR]"
        }
        
        print("\(prefix) DFU: \(message)")
    }
}
