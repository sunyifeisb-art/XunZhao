//
//  TextEncoder.swift
//  寻照 XunZhao
//
//  文本编码器：把一句话变成 512 维 CLIP 向量。
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang) 与
//  Apple MobileCLIP 参考实现（Apple Sample Code License）。
//  改为运行时读取输入/输出名，并按模型声明的数据类型构造输入（本模型为 INT32）。
//

import Foundation
import CoreML

#if os(iOS)
import UIKit
#endif

public struct TextEncoder {

    var tokenizer: BPETokenizer
    var model: MLModel

    let inputName: String
    let outputName: String
    let inputShape: [Int]
    let inputIsInt32: Bool

    init(configuration config: MLModelConfiguration = .init()) throws {
        let located = try ModelLocator.locate(compiledName: "mobileclip_s2_text")

#if os(iOS)
        // iPhone 11 / iPad 9 代以前对 NN 的调度有已知问题，退回 CPU
        if !UIDevice.chipIsA13OrLater() {
            config.computeUnits = .cpuOnly
        }
#endif

        guard let vocabURL = Bundle.main.url(forResource: "vocab", withExtension: "json"),
              let mergesURL = Bundle.main.url(forResource: "merges", withExtension: "txt") else {
            throw TextEncoderError.missingTokenizerResources
        }

        self.tokenizer = try BPETokenizer(mergesAt: mergesURL, vocabularyAt: vocabURL)
        self.model = try MLModel(contentsOf: located.url, configuration: config)
        self.inputName = located.inputName
        self.outputName = located.outputName
        self.inputShape = located.inputShape.isEmpty ? [1, 77] : located.inputShape
        self.inputIsInt32 = located.inputIsInt32
    }

    public func computeTextEmbedding(prompt: String) throws -> MLShapedArray<Float32> {
        try self.encode(prompt)
    }

    private func encode(_ text: String) throws -> MLShapedArray<Float32> {
        let inputLength = inputShape.last ?? 77

        let (_, ids) = tokenizer.tokenize(input: text, minCount: inputLength)

        // tokenize 已按 minCount 补足到 inputLength；这里只做超长截断。
        let finalIDs: [Int] = ids.count > inputLength
            ? Array(ids.prefix(inputLength))
            : ids

        return try encode(ids: finalIDs)
    }

    let queue = DispatchQueue(label: "textencoder.predict")

    func encode(ids: [Int]) throws -> MLShapedArray<Float32> {
        let shape = inputShape.map { NSNumber(value: $0) }

        let inputArray: MLMultiArray
        if inputIsInt32 {
            inputArray = try MLMultiArray(shape: shape, dataType: .int32)
            let dst = inputArray.dataPointer.assumingMemoryBound(to: Int32.self)
            for i in 0..<inputArray.count {
                dst[i] = i < ids.count ? Int32(ids[i]) : 0
            }
        } else {
            inputArray = try MLMultiArray(shape: shape, dataType: .float32)
            let dst = inputArray.dataPointer.assumingMemoryBound(to: Float32.self)
            for i in 0..<inputArray.count {
                dst[i] = i < ids.count ? Float32(ids[i]) : 0
            }
        }

        let inputFeatures = try MLDictionaryFeatureProvider(dictionary: [inputName: inputArray])
        let result = try queue.sync { try model.prediction(from: inputFeatures) }
        guard let feature = result.featureValue(for: outputName),
              let multiArray = feature.multiArrayValue else {
            throw TextEncoderError.predictionFailed
        }
        return MLShapedArray<Float32>(converting: multiArray)
    }
}

enum TextEncoderError: Error {
    case missingTokenizerResources
    case predictionFailed
}
