//
//  ObjectCaptureModel.swift
//  ObjectCaptureApp
//
//  Created by k23060kk on 2026/01/02.
//

import Foundation
import RealityKit
import Combine
import OSLog

@MainActor
class ObjectCaptureModel: ObservableObject {
    // UI表示用
    @Published var inputFolder: URL?
    @Published var outputURL: URL?
    @Published var progress: Double = 0
    @Published var status: String = "準備完了"
    @Published var isProcessing: Bool = false
    
    // 設定項目
    @Published var detail: PhotogrammetrySession.Request.Detail = .medium
    @Published var sampleOrdering: PhotogrammetrySession.Configuration.SampleOrdering = .unordered
    @Published var featureSensitivity: PhotogrammetrySession.Configuration.FeatureSensitivity = .normal
    
    private var session: PhotogrammetrySession?
    private var task: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.example.ObjectCapture", category: "ViewModel")

    func startProcessing() {
        guard let input = inputFolder, let output = outputURL else {
            status = "入力フォルダと出力先を指定してください。"
            return
        }

        isProcessing = true
        progress = 0
        status = "セッションを初期化中..."

        var config = PhotogrammetrySession.Configuration()
        config.sampleOrdering = sampleOrdering
        config.featureSensitivity = featureSensitivity

        do {
            session = try PhotogrammetrySession(input: input, configuration: config)
            
            task = Task {
                do {
                    let request = PhotogrammetrySession.Request.modelFile(url: output, detail: detail)
                    try session?.process(requests: [request])
                    
                    for try await output in session!.outputs {
                        handleSessionOutput(output)
                    }
                } catch {
                    status = "エラー: \(error.localizedDescription)"
                    isProcessing = false
                }
            }
        } catch {
            status = "セッション作成失敗: \(error.localizedDescription)"
            isProcessing = false
        }
    }

    private func handleSessionOutput(_ output: PhotogrammetrySession.Output) {
        switch output {
        case .requestProgress(_, let fraction):
            progress = fraction
            status = "収集中... \(Int(fraction * 100))%"
        case .requestProgressInfo(_, let info):
            if let timeLeft = info.estimatedRemainingTime {
                status = "残り時間: 約\(Int(timeLeft / 60))分"
            }
        case .inputComplete:
            status = "データ取り込み完了。処理を開始します..."
        case .requestComplete(_, _):
            status = "リクエスト完了"
        case .processingComplete:
            status = "完了しました！"
            isProcessing = false
            progress = 1.0
        case .requestError(_, let error):
            status = "エラー: \(error.localizedDescription)"
            isProcessing = false
        default:
            break
        }
    }
    
    func cancel() {
        task?.cancel()
        isProcessing = false
        status = "キャンセルされました"
    }
}
