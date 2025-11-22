//
//  StatusCardView.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import SwiftUI

struct StatusCardView: View {
    let state: DFUState
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                statusIcon
                VStack(alignment: .leading, spacing: 4) {
                    Text(statusTitle)
                        .font(.headline)
                        .foregroundColor(statusColor)
                    
                    Text(statusDescription)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private var statusIcon: some View {
        Group {
            switch state {
            case .idle:
                Image(systemName: "power.circle")
                    .foregroundColor(.gray)
            case .updateServiceStarted, .deviceConnecting:
                Image(systemName: "wifi.circle")
                    .foregroundColor(.orange)
            case .deviceConnected, .dfuProcessStarting:
                Image(systemName: "checkmark.circle")
                    .foregroundColor(.green)
            case .dfuProcessStarted, .enablingDfuMode:
                Image(systemName: "arrow.clockwise.circle")
                    .foregroundColor(.blue)
            case .progressChanged:
                Image(systemName: "arrow.up.circle")
                    .foregroundColor(.blue)
            case .firmwareValidating:
                Image(systemName: "checkmark.shield")
                    .foregroundColor(.purple)
            case .deviceDisconnecting, .deviceDisconnected:
                Image(systemName: "wifi.slash")
                    .foregroundColor(.orange)
            case .dfuCompleted:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            case .dfuAborted:
                Image(systemName: "xmark.circle")
                    .foregroundColor(.orange)
            case .dfuFailed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)
            }
        }
        .font(.title2)
    }
    
    private var statusTitle: String {
        switch state {
        case .idle:
            return "Ready"
        case .updateServiceStarted:
            return "Service Started"
        case .deviceConnecting:
            return "Connecting"
        case .deviceConnected:
            return "Connected"
        case .dfuProcessStarting:
            return "Preparing Update"
        case .dfuProcessStarted:
            return "Update Started"
        case .enablingDfuMode:
            return "Enabling DFU Mode"
        case .progressChanged:
            return "Updating Firmware"
        case .firmwareValidating:
            return "Validating Firmware"
        case .deviceDisconnecting:
            return "Disconnecting"
        case .deviceDisconnected:
            return "Disconnected"
        case .dfuCompleted:
            return "Update Complete"
        case .dfuAborted:
            return "Update Cancelled"
        case .dfuFailed:
            return "Update Failed"
        }
    }
    
    private var statusDescription: String {
        switch state {
        case .idle:
            return "Select a device to begin firmware update"
        case .updateServiceStarted:
            return "DFU service has been initialized"
        case .deviceConnecting:
            return "Establishing connection to device"
        case .deviceConnected:
            return "Successfully connected to device"
        case .dfuProcessStarting:
            return "Initializing firmware update process"
        case .dfuProcessStarted:
            return "Firmware transfer has begun"
        case .enablingDfuMode:
            return "Switching device to DFU mode"
        case .progressChanged(let percent, _, _, let currentPart, let totalParts):
            return "Part \(currentPart)/\(totalParts) - \(percent)% complete"
        case .firmwareValidating:
            return "Verifying firmware integrity"
        case .deviceDisconnecting:
            return "Safely disconnecting from device"
        case .deviceDisconnected:
            return "Device has been disconnected"
        case .dfuCompleted:
            return "Firmware update completed successfully"
        case .dfuAborted:
            return "Update was cancelled by user"
        case .dfuFailed(let error, _):
            return error
        }
    }
    
    private var statusColor: Color {
        switch state {
        case .idle:
            return .primary
        case .updateServiceStarted, .deviceConnecting, .deviceDisconnecting, .deviceDisconnected:
            return .orange
        case .deviceConnected, .dfuCompleted:
            return .green
        case .dfuProcessStarting, .dfuProcessStarted, .enablingDfuMode, .progressChanged, .firmwareValidating:
            return .blue
        case .dfuAborted:
            return .orange
        case .dfuFailed:
            return .red
        }
    }
}

struct ProgressCardView: View {
    let progress: DFUProgress
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Progress Header
            HStack {
                Text("Transfer Progress")
                    .font(.headline)
                Spacer()
                Text("Part \(progress.currentPart) of \(progress.totalParts)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            // Progress Bar
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    AnimatedNumberText(
                        value: Double(progress.percent),
                        formatter: { "\((Int($0)))%" }
                    )
                    .font(.title2)
                    .fontWeight(.semibold)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress.percent)
                    Spacer()
//                    Text(formatTimeRemaining(progress.estimatedTimeRemaining))
//                        .font(.subheadline)
//                        .foregroundColor(.secondary)
                }
                
                ProgressView(value: Double(progress.percent), total: 100.0)
                    .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                    .scaleEffect(x: 1, y: 2, anchor: .center)
                    .animation(.easeInOut(duration: 0.35), value: progress.percent)
            }
            
            // Speed Information
            HStack {
                VStack(alignment: .leading) {
                    Text("Current Speed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    AnimatedNumberText(
                        value: progress.speed,
                        formatter: { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .binary) + "/s" }
                    )
                    .font(.subheadline)
                    .fontWeight(.medium)
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("Average Speed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    AnimatedNumberText(
                        value: progress.avgSpeed,
                        formatter: { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .binary) + "/s" }
                    )
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .animation(.easeOut(duration: 0.25), value: progress.avgSpeed)
                }
            }
            
            // Data Transfer Info
//            HStack {
//                Text("Transferred: \(formatBytes(progress.bytesTransferred)) of \(formatBytes(progress.totalBytes))")
//                    .font(.caption)
//                    .foregroundColor(.secondary)
//                Spacer()
//            }
        }
        .padding()
        .background(Color(.systemBlue).opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemBlue), lineWidth: 1)
        )
    }
    
    private func formatTimeRemaining(_ time: TimeInterval) -> String {
        guard time > 0 && time.isFinite else { return "Calculating..." }
        
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        
        if minutes > 0 {
            return "\(minutes)m \(seconds)s remaining"
        } else {
            return "\(seconds)s remaining"
        }
    }
    
    private func formatBytes(_ bytes: Int) -> String {
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .binary)
    }
}

/// Animates numeric text changes smoothly for progress and speed readouts.
private struct AnimatedNumberText: View, Animatable {
    var value: Double
    var formatter: (Double) -> String
    
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }
    
    var body: some View {
        Text(formatter(value))
            .contentTransition(.numericText())
            .animation(.easeInOut(duration: 0.35), value: value)
            .transition(.opacity.combined(with: .scale))
    }
}

struct DeviceInfoView: View {
    let device: DiscoveredDevice
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .foregroundColor(.blue)
                VStack(alignment: .leading, spacing: 4) {
                    Text(device.name)
                        .font(.headline)
                    Text("ID: \(device.identifier.prefix(8))...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("RSSI")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(device.rssi) dBm")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(rssiColor(device.rssi))
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private func rssiColor(_ rssi: Int) -> Color {
        switch rssi {
        case -50...0:
            return .green
        case -70..<(-50):
            return .orange
        default:
            return .red
        }
    }
}
