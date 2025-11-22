//
//  DFUFileManager.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import Foundation

/// File management utilities for DFU firmware handling
class DFUFileManager {
    
    /// Validate firmware file format and structure
    func validateFirmware(_ data: Data) -> Bool {
        print("Validating firmware file...")
        // Check if it's a valid ZIP file
        guard isValidZipFile(data) else {
            return false
        }
        print("Firmware file is a valid ZIP.")
        // Create temporary file for validation
        let tempURL = createTemporaryFile(with: data)
        defer { try? FileManager.default.removeItem(at: tempURL) }
        print("Temporary file created at: \(tempURL.path)")
        // Check ZIP contents for required DFU files
        return validateZipContents(at: tempURL)
    }
    
    /// Save firmware file to local storage
    func saveFirmware(_ data: Data, withName name: String) throws -> URL {
        let fileURL = DFUConfiguration.firmwareDirectory.appendingPathComponent(name)
        try data.write(to: fileURL)
        return fileURL
    }
    
    /// Load firmware file from local storage
    func loadFirmware(from url: URL) throws -> Data {
        return try Data(contentsOf: url)
    }
    
    /// Clean up old firmware files
    func cleanupOldFirmware(keepRecent: Int = 5) {
        do {
            let files = try FileManager.default.contentsOfDirectory(at: DFUConfiguration.firmwareDirectory, includingPropertiesForKeys: [.creationDateKey])
            
            // Sort by creation date, newest first
            let sortedFiles = files.compactMap { url -> (URL, Date)? in
                guard let creationDate = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate else { return nil }
                return (url, creationDate)
            }.sorted { $0.1 > $1.1 }
            
            // Remove files beyond the keep limit
            for (url, _) in sortedFiles.dropFirst(keepRecent) {
                try? FileManager.default.removeItem(at: url)
            }
        } catch {
            print("Error cleaning up firmware files: \(error)")
        }
    }
    
    /// Get list of cached firmware files
    func getCachedFirmwareFiles() -> [URL] {
        do {
            return try FileManager.default.contentsOfDirectory(at: DFUConfiguration.firmwareDirectory, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension.lowercased() == DFUConfiguration.fileExtensionZip }
        } catch {
            return []
        }
    }
    
    // MARK: - Private Methods
    
    private func isValidZipFile(_ data: Data) -> Bool {
        // Check ZIP file signature
        guard data.count >= 4 else { return false }
        let signature = data.prefix(4)
        let zipSignatures: [Data] = [
            Data([0x50, 0x4B, 0x03, 0x04]), // Local file header
            Data([0x50, 0x4B, 0x05, 0x06]), // End of central directory
            Data([0x50, 0x4B, 0x07, 0x08])  // Archive extra data record
        ]
        
        return zipSignatures.contains { signature.starts(with: $0) }
    }
    
    private func createTemporaryFile(with data: Data) -> URL {
        let tempDirectory = FileManager.default.temporaryDirectory
        let tempFile = tempDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("zip")
        try? data.write(to: tempFile)
        return tempFile
    }
    
    private func validateZipContents(at url: URL) -> Bool {
        // For now, we'll do a basic validation since we're using the Nordic DFU library
        // which handles the detailed firmware validation internally
        return FileManager.default.fileExists(atPath: url.path)
    }
}
