//
//  DFUState.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import Foundation

/// Comprehensive DFU state management mirroring Android implementation
enum DFUState: Equatable {
    case idle
    case updateServiceStarted
    case deviceConnecting
    case deviceConnected
    case dfuProcessStarting
    case dfuProcessStarted
    case enablingDfuMode
    case progressChanged(percent: Int, speed: Double, avgSpeed: Double, currentPart: Int, totalParts: Int)
    case firmwareValidating
    case deviceDisconnecting
    case deviceDisconnected
    case dfuCompleted
    case dfuAborted
    case dfuFailed(error: String, errorType: DFUErrorType)
    
    static func == (lhs: DFUState, rhs: DFUState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle),
             (.updateServiceStarted, .updateServiceStarted),
             (.deviceConnecting, .deviceConnecting),
             (.deviceConnected, .deviceConnected),
             (.dfuProcessStarting, .dfuProcessStarting),
             (.dfuProcessStarted, .dfuProcessStarted),
             (.enablingDfuMode, .enablingDfuMode),
             (.firmwareValidating, .firmwareValidating),
             (.deviceDisconnecting, .deviceDisconnecting),
             (.deviceDisconnected, .deviceDisconnected),
             (.dfuCompleted, .dfuCompleted),
             (.dfuAborted, .dfuAborted):
            return true
        case let (.progressChanged(p1, s1, a1, c1, t1), .progressChanged(p2, s2, a2, c2, t2)):
            return p1 == p2 && s1 == s2 && a1 == a2 && c1 == c2 && t1 == t2
        case let (.dfuFailed(e1, t1), .dfuFailed(e2, t2)):
            return e1 == e2 && t1 == t2
        default:
            return false
        }
    }
}

/// DFU error types for comprehensive error handling
enum DFUErrorType: String, CaseIterable {
    case bluetoothDisabled = "BLUETOOTH_DISABLED"
    case missingPermissions = "MISSING_PERMISSIONS"
    case deviceNotFound = "DEVICE_NOT_FOUND"
    case connectionFailed = "CONNECTION_FAILED"
    case invalidFirmware = "INVALID_FIRMWARE"
    case transferFailed = "TRANSFER_FAILED"
    case validationFailed = "VALIDATION_FAILED"
    case userCancelled = "USER_CANCELLED"
    case unknown = "UNKNOWN"
}

/// Progress information for real-time updates
struct DFUProgress {
    let percent: Int
    let speed: Double // bytes per second
    let avgSpeed: Double // average bytes per second
    let currentPart: Int
    let totalParts: Int
    let bytesTransferred: Int
    let totalBytes: Int
    
    var formattedSpeed: String {
        return ByteCountFormatter.string(fromByteCount: Int64(speed), countStyle: .binary) + "/s"
    }
    
    var formattedAvgSpeed: String {
        return ByteCountFormatter.string(fromByteCount: Int64(avgSpeed), countStyle: .binary) + "/s"
    }
    
    var estimatedTimeRemaining: TimeInterval {
        guard avgSpeed > 0 else { return 0 }
        let remainingBytes = totalBytes - bytesTransferred
        return Double(remainingBytes) / avgSpeed
    }
}