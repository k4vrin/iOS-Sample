//
//  DFUManagerTests.swift
//  iOS Sample Tests
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import XCTest
import CoreBluetooth
import Combine
@testable import iOS_Sample

class DFUManagerTests: XCTestCase {
    var dfuManager: DFUManager!
    var cancellables: Set<AnyCancellable>!
    
    override func setUpWithError() throws {
        dfuManager = DFUManager()
        cancellables = Set<AnyCancellable>()
    }
    
    override func tearDownWithError() throws {
        dfuManager = nil
        cancellables = nil
    }
    
    func testInitialState() {
        XCTAssertEqual(dfuManager.currentState, .idle)
        XCTAssertFalse(dfuManager.isScanning)
        XCTAssertTrue(dfuManager.discoveredDevices.isEmpty)
        XCTAssertNil(dfuManager.selectedDevice)
    }
    
    func testStateTransitions() {
        let expectation = XCTestExpectation(description: "State change")
        
        dfuManager.$currentState
            .dropFirst()
            .sink { state in
                if case .dfuFailed = state {
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)
        
        // This should fail due to Bluetooth not being available in tests
        dfuManager.startScanning()
        
        wait(for: [expectation], timeout: 2.0)
    }
    
    func testProgressCalculation() {
        let progress = DFUProgress(
            percent: 50,
            speed: 1024.0,
            avgSpeed: 512.0,
            currentPart: 1,
            totalParts: 2,
            bytesTransferred: 5120,
            totalBytes: 10240
        )
        
        XCTAssertEqual(progress.percent, 50)
        XCTAssertEqual(progress.speed, 1024.0)
        XCTAssertEqual(progress.formattedSpeed, "1 KB/s")
        XCTAssertEqual(progress.estimatedTimeRemaining, 10.0, accuracy: 0.1)
    }
}

class DFUFileManagerTests: XCTestCase {
    var fileManager: DFUFileManager!
    
    override func setUpWithError() throws {
        fileManager = DFUFileManager()
    }
    
    override func tearDownWithError() throws {
        fileManager = nil
    }
    
    func testValidZipFileDetection() {
        // Valid ZIP file signature
        let validZipData = Data([0x50, 0x4B, 0x03, 0x04, 0x00, 0x00])
        XCTAssertTrue(fileManager.validateFirmware(validZipData))
        
        // Invalid data
        let invalidData = Data([0x00, 0x01, 0x02, 0x03])
        XCTAssertFalse(fileManager.validateFirmware(invalidData))
    }
    
    func testSaveAndLoadFirmware() throws {
        let testData = Data("Test firmware data".utf8)
        let fileName = "test_firmware.zip"
        
        let savedURL = try fileManager.saveFirmware(testData, withName: fileName)
        XCTAssertTrue(FileManager.default.fileExists(atPath: savedURL.path))
        
        let loadedData = try fileManager.loadFirmware(from: savedURL)
        XCTAssertEqual(testData, loadedData)
        
        // Cleanup
        try? FileManager.default.removeItem(at: savedURL)
    }
}

class DFUNetworkManagerTests: XCTestCase {
    var networkManager: DFUNetworkManager!
    
    override func setUpWithError() throws {
        networkManager = DFUNetworkManager()
    }
    
    override func tearDownWithError() throws {
        networkManager = nil
    }
    
    func testFirmwareInfoDecoding() throws {
        let jsonData = """
        {
            "firmwareVersionNumber": 123,
            "firmwareVersionName": "1.2.3",
            "hardwareVersion": 1,
            "releaseNote": "Bug fixes and improvements",
            "path": "https://api.example.com/firmware/file.zip",
            "message": "Update available"
        }
        """.data(using: .utf8)!
        
        let firmwareInfo = try JSONDecoder().decode(FirmwareInfo.self, from: jsonData)
        
        XCTAssertEqual(firmwareInfo.firmwareVersionNumber, 123)
        XCTAssertEqual(firmwareInfo.firmwareVersionName, "1.2.3")
        XCTAssertEqual(firmwareInfo.hardwareVersion, 1)
        XCTAssertEqual(firmwareInfo.releaseNote, "Bug fixes and improvements")
        XCTAssertEqual(firmwareInfo.path, "https://api.example.com/firmware/file.zip")
        XCTAssertEqual(firmwareInfo.message, "Update available")
        XCTAssertEqual(firmwareInfo.localFileName, "firmware_v1.2.3_hw1.zip")
    }
}

class DFUStateTests: XCTestCase {
    func testStateEquality() {
        XCTAssertEqual(DFUState.idle, DFUState.idle)
        XCTAssertEqual(DFUState.dfuCompleted, DFUState.dfuCompleted)
        
        let progress1 = DFUState.progressChanged(percent: 50, speed: 100.0, avgSpeed: 80.0, currentPart: 1, totalParts: 2)
        let progress2 = DFUState.progressChanged(percent: 50, speed: 100.0, avgSpeed: 80.0, currentPart: 1, totalParts: 2)
        XCTAssertEqual(progress1, progress2)
        
        let error1 = DFUState.dfuFailed(error: "Test error", errorType: .connectionFailed)
        let error2 = DFUState.dfuFailed(error: "Test error", errorType: .connectionFailed)
        XCTAssertEqual(error1, error2)
        
        XCTAssertNotEqual(DFUState.idle, DFUState.dfuCompleted)
    }
}
