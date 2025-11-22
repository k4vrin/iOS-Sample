//
//  DFUView.swift
//  iOS Sample
//
//  Created by Mostafa Hosseini on 6/28/25.
//

import SwiftUI
import UniformTypeIdentifiers

struct DFUView: View {
    @StateObject private var dfuManager = DFUManager()
    @StateObject private var networkManager = DFUNetworkManager()
    @State private var showingURLEntry = false
    @State private var urlString = ""
    @State private var showingLocalFilePicker = false
    @State private var showingDeviceScanner = false
    @State private var selectedFirmwareURL: URL?

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                headerSection

                statusSection

                if case .progressChanged = dfuManager.currentState {
                    progressSection
                }

                actionSection

                Spacer()
            }
            .padding()
            .navigationTitle("Device Firmware Update")
            .navigationBarTitleDisplayMode(.automatic)
            .sheet(isPresented: $showingDeviceScanner) {
                DeviceScannerView(dfuManager: dfuManager)
            }
            .sheet(isPresented: $showingURLEntry) {
                URLInputView(urlString: $urlString) {
                    guard let device = dfuManager.selectedDevice,
                          let url = URL(string: urlString) else { return }
                    selectedFirmwareURL = url
                    showingURLEntry = false
//                    Task {  }
                    Task {
                        let firmwareInfo = try await networkManager.fetchFirmwareInfo(from: url)
                        print("Firmware Info: \(firmwareInfo)")
                        guard let downloadURL = firmwareInfo.downloadURL else {
                            print("Invalid firmware URL")
                            return
                        }
                        await dfuManager.startDFU(device: device, firmwareURL: downloadURL)
                    }
                }
            }
            .sheet(isPresented: $showingLocalFilePicker) {
                DocumentPicker(documentTypes: [.zip]) { url in
                    guard let device = dfuManager.selectedDevice else { return }
                    selectedFirmwareURL = url
                    showingLocalFilePicker = false
                    Task { await dfuManager.startDFU(device: device, firmwareURL: url) }
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 60))
                .foregroundColor(.blue)

            Text("Nordic DFU")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Update your Nordic device firmware")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var statusSection: some View {
        VStack(spacing: 16) {
            StatusCardView(state: dfuManager.currentState)

            if let device = dfuManager.selectedDevice {
                DeviceInfoView(device: device)
            }
        }
    }

    @ViewBuilder
    private var progressSection: some View {
        if let progress = dfuManager.currentProgress {
            ProgressCardView(progress: progress)
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            switch dfuManager.currentState {
            case .idle:
                idleActions
            case .deviceConnecting, .dfuProcessStarting, .dfuProcessStarted, .enablingDfuMode, .firmwareValidating:
                activeActions
            case .progressChanged:
                progressActions
            case .dfuCompleted:
                completedActions
            case .dfuFailed, .dfuAborted:
                failedActions
            default:
                EmptyView()
            }
        }
    }

    private var idleActions: some View {
        VStack(spacing: 12) {
            if dfuManager.selectedDevice == nil {
                Button("Scan for Devices") {
                    showingDeviceScanner = true
                }
                .buttonStyle(.borderedProminent)
                .disabled(dfuManager.isScanning)
            } else {
                Button("Download from URL") {
                    showingURLEntry = true
                }
                .buttonStyle(.bordered)

                Button("Select Local File") {
                    showingLocalFilePicker = true
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var activeActions: some View {
        VStack(spacing: 12) {
            Button("Abort Update") {
                dfuManager.abortDFU()
            }
            .buttonStyle(.bordered)
            .foregroundColor(.red)
        }
    }

    private var progressActions: some View {
        HStack(spacing: 16) {
            Button("Pause") {
                dfuManager.pauseDFU()
            }
            .buttonStyle(.bordered)

            Button("Resume") {
                dfuManager.resumeDFU()
            }
            .buttonStyle(.bordered)

            Button("Abort") {
                dfuManager.abortDFU()
            }
            .buttonStyle(.bordered)
            .foregroundColor(.red)
        }
    }

    private var completedActions: some View {
        VStack(spacing: 12) {
            Button("Done") {
                resetAppSession()
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var failedActions: some View {
        VStack(spacing: 12) {
            Button("Try Again") {
                retryUpdate()
            }
            .buttonStyle(.borderedProminent)

            Button("Select Different Device") {
                showingDeviceScanner = true
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Actions

    private func retryUpdate() {
        guard let device = dfuManager.selectedDevice,
              let firmwareURL = selectedFirmwareURL else { return }

        Task {
            await dfuManager.startDFU(device: device, firmwareURL: firmwareURL)
        }
    }

    private func resetAppSession() {
        dfuManager.resetState()
        selectedFirmwareURL = nil
        urlString = ""
        showingDeviceScanner = false
        showingLocalFilePicker = false
        showingURLEntry = false
    }
}

struct DFUView_Previews: PreviewProvider {
    static var previews: some View {
        DFUView()
    }
}
