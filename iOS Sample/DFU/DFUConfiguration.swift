//
//  DFUConfiguration.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import Foundation
import CoreBluetooth

/// DFU configuration constants and settings
struct DFUConfiguration {
    // DFU Library Settings
    static let keepBond = false
    static let forceDfu = false
    static let prepareDataObjectDelay: TimeInterval = 0.4
    static let enablePacketsReceiptNotifications = true // for iOS < 13
    static let packetsReceiptNotificationsValue = 12
    
    // File Management
    static let fileExtensionZip = "zip"
    static let maxRetryAttempts = 3
    static let connectionTimeout: TimeInterval = 30.0
    static let downloadTimeout: TimeInterval = 120.0
    
    // Scanning
    static let scanDuration: TimeInterval = 10.0
    static let dfuServiceUUID = CBUUID(string: "FE59") // Nordic DFU Service
    static let legacyDfuServiceUUID = CBUUID(string: "00001530-1212-EFDE-1523-785FEABCD123")
    
    // Progress Tracking
    static let progressUpdateInterval: TimeInterval = 0.1
    static let speedCalculationWindow: TimeInterval = 5.0
    
    // File Storage
    static var documentsDirectory: URL {
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }
    
    static var firmwareDirectory: URL {
        return documentsDirectory.appendingPathComponent("Firmware", isDirectory: true)
    }
    
    // Background Task
    static let backgroundTaskName = "DFUBackgroundTask"
    static let backgroundTaskTimeout: TimeInterval = 180.0 // 3 minutes
}

/// Firmware metadata from API response
struct FirmwareInfo: Codable {
    let firmwareVersionNumber: Int
    let firmwareVersionName: String
    let hardwareVersion: Int
    let releaseNote: String
    let path: String
    let message: String
    
    var downloadURL: URL? {
        return URL(string: path)
    }
    
    var localFileName: String {
        return "firmware_v\(firmwareVersionName)_hw\(hardwareVersion).zip"
    }
}