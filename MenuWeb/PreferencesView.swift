//
//  PreferencesView.swift
//  MenuWeb
//
//  Created by Aditya Mangalampalli on 9/26/25.
//

import SwiftUI

struct PreferencesView: View {
    @State private var urlText = UserDefaults.standard.string(forKey: "targetURL") ?? "https://example.com"
    @State private var width: Double = max(UserDefaults.standard.double(forKey: "popover_w"), 300)
    @State private var height: Double = max(UserDefaults.standard.double(forKey: "popover_h"), 400)

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Target Website")
                    .font(.headline)
                TextField("https://…", text: $urlText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(saveAndReload)
                Button("Save & Reload", action: saveAndReload)
                    .buttonStyle(.borderedProminent)
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                Text("Popover Size")
                    .font(.headline)
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Width") {
                        Slider(value: $width, in: 300...700, step: 10)
                    }
                    Text("\(Int(width)) pt")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Height") {
                        Slider(value: $height, in: 300...900, step: 10)
                    }
                    Text("\(Int(height)) pt")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Utilities")
                    .font(.headline)
                Button("Clear Saved Scroll/Route") {
                    ["scrollX","scrollY","lastHref"].forEach { UserDefaults.standard.removeObject(forKey: $0) }
                }
            }
        }
        .padding(24)
        .frame(width: 420)
        .onAppear(perform: persistSize)
        .onChange(of: width) { _, _ in persistSize() }
        .onChange(of: height) { _, _ in persistSize() }
    }

    private func saveAndReload() {
        UserDefaults.standard.set(urlText, forKey: "targetURL")
        NotificationCenter.default.post(name: Notification.Name("MenuWebForceReload"), object: nil)
    }

    private func persistSize() {
        UserDefaults.standard.set(width, forKey: "popover_w")
        UserDefaults.standard.set(height, forKey: "popover_h")
        NotificationCenter.default.post(name: .popoverSizeChanged, object: nil, userInfo: ["width": width, "height": height])
    }
}
