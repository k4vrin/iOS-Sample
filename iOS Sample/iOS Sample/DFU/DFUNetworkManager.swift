//
//  DFUNetworkManager.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import Foundation
import Combine

/// Network manager for firmware API integration and downloads
class DFUNetworkManager: ObservableObject {
    private let session = URLSession.shared
    private var downloadTask: URLSessionDownloadTask?
    
    @Published var downloadProgress: Double = 0.0
    @Published var isDownloading = false
    
    /// Fetch latest firmware information from API
    func fetchFirmwareInfo(for hardwareVersion: Int) async throws -> FirmwareInfo {
        // This would be your actual API endpoint
        let urlString = "https://api.example.com/firmware/latest?hw=\(hardwareVersion)"
        guard let url = URL(string: urlString) else {
            throw NetworkError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 30.0
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw NetworkError.invalidResponse
        }
        
        do {
            let firmwareInfo = try JSONDecoder().decode(FirmwareInfo.self, from: data)
            return firmwareInfo
        } catch {
            throw NetworkError.decodingError(error)
        }
    }
    
    /// Fetch firmware metadata from a custom URL
    func fetchFirmwareInfo(from url: URL) async throws -> FirmwareInfo {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = DFUConfiguration.downloadTimeout

        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw NetworkError.invalidResponse
        }

        do {
            let firmwareInfo = try JSONDecoder().decode(FirmwareInfo.self, from: data)
            return firmwareInfo
        } catch {
            throw NetworkError.decodingError(error)
        }
    }
    
    /// Download firmware file from URL with progress tracking
    func downloadFirmware(from url: URL) async throws -> Data {
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.main.async {
                self.isDownloading = true
                self.downloadProgress = 0.0
            }
            print("Starting download from: \(url)")
            downloadTask = session.downloadTask(with: url) { [weak self] localURL, response, error in
                DispatchQueue.main.async {
                    self?.isDownloading = false
                    self?.downloadProgress = 0.0
                }
                
                if let error = error {
                    continuation.resume(throwing: NetworkError.downloadFailed(error))
                    return
                }
                
                guard let httpResponse = response as? HTTPURLResponse,
                      httpResponse.statusCode == 200 else {
                    continuation.resume(throwing: NetworkError.invalidResponse)
                    return
                }
                
                guard let localURL = localURL else {
                    continuation.resume(throwing: NetworkError.noData)
                    return
                }
                
                do {
                    let data = try Data(contentsOf: localURL)
                    continuation.resume(returning: data)
                } catch {
                    continuation.resume(throwing: NetworkError.fileReadError(error))
                }
            }
            
            downloadTask?.resume()
        }
    }
    
    /// Download firmware with progress observation
    func downloadFirmwareWithProgress(from url: URL, progressHandler: @escaping (Double) -> Void) async throws -> Data {
        let delegate = DownloadDelegate { progress in
            DispatchQueue.main.async {
                self.downloadProgress = progress
                progressHandler(progress)
            }
        }
        
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.main.async {
                self.isDownloading = true
            }
            
            let task = session.downloadTask(with: url) { localURL, response, error in
                DispatchQueue.main.async {
                    self.isDownloading = false
                    self.downloadProgress = 0.0
                }
                
                if let error = error {
                    continuation.resume(throwing: NetworkError.downloadFailed(error))
                    return
                }
                
                guard let localURL = localURL else {
                    continuation.resume(throwing: NetworkError.noData)
                    return
                }
                
                do {
                    let data = try Data(contentsOf: localURL)
                    continuation.resume(returning: data)
                } catch {
                    continuation.resume(throwing: NetworkError.fileReadError(error))
                }
            }
            
            task.resume()
        }
    }
    
    /// Cancel ongoing download
    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        isDownloading = false
        downloadProgress = 0.0
    }
}

// MARK: - Download Delegate

private class DownloadDelegate: NSObject, URLSessionDownloadDelegate {
    private let progressHandler: (Double) -> Void
    
    init(progressHandler: @escaping (Double) -> Void) {
        self.progressHandler = progressHandler
    }
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        progressHandler(progress)
    }
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        progressHandler(1.0)
    }
}

// MARK: - Network Errors

enum NetworkError: LocalizedError {
    case invalidURL
    case invalidResponse
    case noData
    case downloadFailed(Error)
    case decodingError(Error)
    case fileReadError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid server response"
        case .noData:
            return "No data received"
        case .downloadFailed(let error):
            return "Download failed: \(error.localizedDescription)"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .fileReadError(let error):
            return "Failed to read file: \(error.localizedDescription)"
        }
    }
}
