//
//  DeviceScannerView.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import SwiftUI

struct DeviceScannerView: View {
    @ObservedObject var dfuManager: DFUManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                if dfuManager.isScanning {
                    scanningView
                } else if dfuManager.discoveredDevices.isEmpty {
                    emptyStateView
                } else {
                    deviceListView
                }
            }
            .navigationTitle("Select Device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dfuManager.stopScanning()
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(dfuManager.isScanning ? "Stop" : "Scan") {
                        if dfuManager.isScanning {
                            dfuManager.stopScanning()
                        } else {
                            dfuManager.startScanning()
                        }
                    }
                }
            }
            .onAppear {
                dfuManager.startScanning()
            }
        }
    }
    
    private var scanningView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
            
            Text("Scanning for DFU devices...")
                .font(.headline)
            
            Text("Make sure your device is in DFU mode")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 50))
                .foregroundColor(.gray)
            
            Text("No devices found")
                .font(.headline)
            
            VStack(spacing: 8) {
                Text("Make sure your device is:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("• Powered on and nearby")
                    Text("• In DFU/bootloader mode")
                    Text("• Not connected to other apps")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            
            Button("Scan Again") {
                dfuManager.startScanning()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
    
    private var deviceListView: some View {
        List(dfuManager.discoveredDevices) { device in
            DeviceRowView(device: device) {
                dfuManager.selectedDevice = device
                dismiss()
            }
        }
    }
}

struct DeviceRowView: View {
    let device: DiscoveredDevice
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(device.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("ID: \(device.identifier.prefix(8))...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("Discovered: \(timeAgo(from: device.discoveredAt))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    signalStrengthView(rssi: device.rssi)
                    
                    Text("\(device.rssi) dBm")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func signalStrengthView(rssi: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<4) { index in
                Rectangle()
                    .fill(barColor(for: index, rssi: rssi))
                    .frame(width: 3, height: CGFloat(6 + index * 3))
            }
        }
    }
    
    private func barColor(for index: Int, rssi: Int) -> Color {
        let strength = signalStrength(rssi: rssi)
        return index < strength ? signalColor(rssi: rssi) : Color.gray.opacity(0.3)
    }
    
    private func signalStrength(rssi: Int) -> Int {
        switch rssi {
        case -50...0: return 4
        case -60..<(-50): return 3
        case -70..<(-60): return 2
        case -80..<(-70): return 1
        default: return 0
        }
    }
    
    private func signalColor(rssi: Int) -> Color {
        switch rssi {
        case -50...0: return .green
        case -70..<(-50): return .orange
        default: return .red
        }
    }
    
    private func timeAgo(from date: Date) -> String {
        let seconds = Date().timeIntervalSince(date)
        if seconds < 60 {
            return "\(Int(seconds))s ago"
        } else {
            return "\(Int(seconds / 60))m ago"
        }
    }
}

struct FirmwareInfoView: View {
    let firmwareInfo: FirmwareInfo?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                if let firmware = firmwareInfo {
                    firmwareDetailsView(firmware)
                } else {
                    Text("No firmware information available")
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Firmware Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func firmwareDetailsView(_ firmware: FirmwareInfo) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Version Information")
                    .font(.headline)
                
                InfoRow(title: "Version", value: firmware.firmwareVersionName)
                InfoRow(title: "Build Number", value: "\(firmware.firmwareVersionNumber)")
                InfoRow(title: "Hardware Version", value: "\(firmware.hardwareVersion)")
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Release Notes")
                    .font(.headline)
                
                Text(firmware.releaseNote)
                    .font(.body)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Download Information")
                    .font(.headline)
                
                InfoRow(title: "File URL", value: firmware.path)
                InfoRow(title: "Message", value: firmware.message)
            }
        }
    }
}

struct InfoRow: View {
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
    }
}
