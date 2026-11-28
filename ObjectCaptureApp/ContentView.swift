//
//  ContentView.swift
//  ObjectCaptureApp
//
//  Created by k23060kk on 2026/01/02.
//

import SwiftUI
import RealityKit
internal import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var model = ObjectCaptureModel()
    
    var body: some View {
        Form {
            Section("動画から画像を切り出し") {
                HStack {
                    Text(model.videoURL?.path ?? "動画を選択してください")
                        .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("動画を選択") {
                        selectVideo()
                    }
                }

                HStack {
                    Text(model.framesOutputFolder?.path ?? "画像の保存先フォルダを選択してください")
                        .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("保存先フォルダを選択") {
                        selectFramesOutputFolder()
                    }
                }

                Stepper("\(model.frameInterval) フレームごとに切り出す",
                        value: $model.frameInterval, in: 1...120)

                if model.isExtracting {
                    ProgressView(value: model.extractProgress)
                    Button("キャンセル", role: .destructive) {
                        model.cancelExtraction()
                    }
                } else {
                    Button("切り出し開始") {
                        model.extractFrames()
                    }
                    .disabled(model.videoURL == nil || model.framesOutputFolder == nil || model.isProcessing)
                }

                if !model.extractStatus.isEmpty {
                    Text(model.extractStatus)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section("入出力設定") {
                HStack {
                    Text(model.inputFolder?.path ?? "フォルダを選択してください")
                        .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("入力フォルダを選択") {
                        selectInputFolder()
                    }
                }
                
                HStack {
                    Text(model.outputURL?.path ?? "保存先を指定してください")
                        .lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("保存先を指定") {
                        selectOutputFile()
                    }
                }
            }
            
            Section("詳細設定") {
                Picker("クオリティ (Detail)", selection: $model.detail) {
                    Text("Preview").tag(PhotogrammetrySession.Request.Detail.preview)
                    Text("Reduced").tag(PhotogrammetrySession.Request.Detail.reduced)
                    Text("Medium").tag(PhotogrammetrySession.Request.Detail.medium)
                    Text("Full").tag(PhotogrammetrySession.Request.Detail.full)
                    Text("Raw").tag(PhotogrammetrySession.Request.Detail.raw)
                }
                
                Picker("撮影順序", selection: $model.sampleOrdering) {
                    Text("順不同 (Unordered)").tag(PhotogrammetrySession.Configuration.SampleOrdering.unordered)
                    Text("連続 (Sequential)").tag(PhotogrammetrySession.Configuration.SampleOrdering.sequential)
                }
                
                Picker("特徴感度", selection: $model.featureSensitivity) {
                    Text("通常 (Normal)").tag(PhotogrammetrySession.Configuration.FeatureSensitivity.normal)
                    Text("高感度 (High)").tag(PhotogrammetrySession.Configuration.FeatureSensitivity.high)
                }
            }
            
            Section("実行") {
                VStack(alignment: .leading, spacing: 10) {
                    if model.isProcessing {
                        ProgressView(value: model.progress)
                        Text(model.status)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Button("キャンセル", role: .destructive) {
                            model.cancel()
                        }
                    } else {
                        Button("3Dモデル作成開始") {
                            model.startProcessing()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.inputFolder == nil || model.outputURL == nil)
                        
                        Text(model.status)
                            .font(.caption)
                    }
                }
                .padding(.vertical, 5)
            }
        }
        .frame(minWidth: 500, minHeight: 400)
        .padding()
    }
    
    // フォルダ選択ダイアログ
    private func selectInputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK {
            model.inputFolder = panel.url
        }
    }
    
    // 動画選択ダイアログ
    private func selectVideo() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.movie]
        if panel.runModal() == .OK {
            model.videoURL = panel.url
        }
    }

    // 切り出し画像の保存先フォルダ選択ダイアログ
    private func selectFramesOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "選択"
        if panel.runModal() == .OK {
            model.framesOutputFolder = panel.url
        }
    }

    // 保存先選択ダイアログ
    private func selectOutputFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.init(filenameExtension: "usdz")!]
        panel.nameFieldStringValue = "model.usdz"
        if panel.runModal() == .OK {
            model.outputURL = panel.url
        }
    }
}
