//
//  VideoFrameExtractor.swift
//  ObjectCaptureApp
//
//  動画から N フレームごとに画像を切り出して 1 つのディレクトリに保存する。
//

import Foundation
import AVFoundation
import ImageIO
internal import UniformTypeIdentifiers

nonisolated enum VideoFrameExtractor {

    enum ExtractError: LocalizedError {
        case noVideoTrack
        case readerFailed(Error?)
        case writeFailed(URL)

        var errorDescription: String? {
            switch self {
            case .noVideoTrack:
                return "動画トラックが見つかりません。"
            case .readerFailed(let error):
                return "動画の読み込みに失敗しました: \(error?.localizedDescription ?? "不明なエラー")"
            case .writeFailed(let url):
                return "画像の書き出しに失敗しました: \(url.lastPathComponent)"
            }
        }
    }

    /// 動画から `frameInterval` フレームごとに JPEG を切り出して `outputDirectory` に保存する。
    ///
    /// - Parameters:
    ///   - videoURL: 入力動画
    ///   - outputDirectory: 画像の保存先（無ければ作成）
    ///   - frameInterval: 何フレームごとに切り出すか（1 なら全フレーム）
    ///   - jpegQuality: JPEG 品質 (0.0〜1.0)
    ///   - progress: 進捗 (0.0〜1.0)
    /// - Returns: 保存した画像の枚数
    @discardableResult
    static func extract(
        videoURL: URL,
        outputDirectory: URL,
        frameInterval: Int = 5,
        jpegQuality: Double = 0.95,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> Int {
        let interval = max(1, frameInterval)
        let asset = AVURLAsset(url: videoURL)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw ExtractError.noVideoTrack
        }

        // 1. 全フレームのタイムスタンプを取得（デコードしないので高速）
        //    フレームレートが可変でも「N フレームごと」を正確に扱うため、時間ではなくフレーム番号で選ぶ。
        let frameTimes = try readFrameTimes(asset: asset, track: track)
        let selected: [(index: Int, time: CMTime)] = frameTimes.enumerated()
            .filter { $0.offset % interval == 0 }
            .map { ($0.offset, $0.element) }
        guard !selected.isEmpty else { return 0 }

        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        // 2. 選んだ時刻の画像を生成
        //    appliesPreferredTrackTransform で縦撮りの向きを補正し、HDR 動画は SDR に変換される。
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let indexByTime = Dictionary(
            selected.map { ($0.time, $0.index) },
            uniquingKeysWith: { first, _ in first }
        )
        let digits = max(6, String(frameTimes.count).count)
        var saved = 0

        for await result in generator.images(for: selected.map(\.time)) {
            try Task.checkCancellation()
            let image = try result.image
            let index = indexByTime[result.requestedTime] ?? saved * interval
            let name = "frame_" + String(format: "%0\(digits)d", index) + ".jpg"
            let url = outputDirectory.appendingPathComponent(name)
            try writeJPEG(image, to: url, quality: jpegQuality)
            saved += 1
            progress(Double(saved) / Double(selected.count))
        }
        return saved
    }

    private static func readFrameTimes(asset: AVAsset, track: AVAssetTrack) throws -> [CMTime] {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw ExtractError.readerFailed(reader.error) }

        var times: [CMTime] = []
        while let sample = output.copyNextSampleBuffer() {
            // データを持たないサンプル（マーカー等）は除外
            if CMSampleBufferGetNumSamples(sample) > 0 {
                times.append(CMSampleBufferGetPresentationTimeStamp(sample))
            }
        }
        if reader.status == .failed { throw ExtractError.readerFailed(reader.error) }
        // デコード順で返るので表示順に並べ替える
        return times.sorted()
    }

    private static func writeJPEG(_ image: CGImage, to url: URL, quality: Double) throws {
        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.jpeg.identifier as CFString, 1, nil
        ) else { throw ExtractError.writeFailed(url) }
        let options = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        CGImageDestinationAddImage(dest, image, options)
        guard CGImageDestinationFinalize(dest) else { throw ExtractError.writeFailed(url) }
    }
}
