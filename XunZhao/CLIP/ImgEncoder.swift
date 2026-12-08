//
//  ImgEncoder.swift
//  寻照 XunZhao
//
//  图像编码器：把 UIImage 变成 512 维 CLIP 向量。
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)，
//  并改为运行时读取模型真实的输入/输出名与输入边长。
//

import Foundation
import CoreML
import CoreImage
import UIKit

public struct ImgEncoder {
    var model: MLModel
    let inputName: String
    let outputName: String
    let side: Int

    /// 共享 CIContext，走 GPU
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// 像素缓冲池：复用 IOSurface，避免批量索引时撞上每进程 16384 个 IOSurface 的上限
    private static var bufferPool: CVPixelBufferPool?
    private static var bufferPoolSide: Int = 0

    private static func pool(forSide side: Int) -> CVPixelBufferPool? {
        if let pool = bufferPool, bufferPoolSide == side { return pool }
        let poolAttrs: [String: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey as String: 4
        ]
        let bufferAttrs: [String: Any] = [
            kCVPixelBufferWidthKey as String: side,
            kCVPixelBufferHeightKey as String: side,
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        var pool: CVPixelBufferPool?
        CVPixelBufferPoolCreate(kCFAllocatorDefault, poolAttrs as CFDictionary, bufferAttrs as CFDictionary, &pool)
        bufferPool = pool
        bufferPoolSide = side
        return pool
    }

    /// 把池里空闲的缓冲还给系统
    static func flushBufferPool() {
        if let pool = bufferPool {
            CVPixelBufferPoolFlush(pool, CVPixelBufferPoolFlushFlags(rawValue: 0))
        }
    }

    /// 把 CoreML 输出（可能挂在 IOSurface 上）深拷贝到堆内存。
    /// 直接持有 IOSurface 支撑的数组，一万多条就会耗尽进程的 IOSurface 配额。
    static func detachFromIOSurface(_ shapedArray: MLShapedArray<Float32>) -> MLMultiArray {
        let count = shapedArray.scalarCount
        let heapArray = try! MLMultiArray(shape: [1, NSNumber(value: count)], dataType: .float32)
        let dst = heapArray.dataPointer.assumingMemoryBound(to: Float32.self)
        shapedArray.withUnsafeShapedBufferPointer { ptr, _, _ in
            if let base = ptr.baseAddress {
                dst.update(from: base, count: count)
            }
        }
        return heapArray
    }

    init(configuration config: MLModelConfiguration = .init()) throws {
        let located = try ModelLocator.locate(compiledName: "mobileclip_s2_image")
        self.inputName = located.inputName
        self.outputName = located.outputName
        self.side = located.inputShape.first ?? 256
        self.model = try MLModel(contentsOf: located.url, configuration: config)
    }

    public func computeImgEmbedding(img: UIImage) async throws -> MLShapedArray<Float32> {
        try await self.encode(image: img)
    }

    let queue = DispatchQueue(label: "imgencoder.predict")

    public func encode(image: UIImage) async throws -> MLShapedArray<Float32> {
        guard let buffer = Self.resizeAndConvertToBuffer(image: image, side: side) else {
            throw ImageEncodingError.bufferConversionError
        }
        guard let inputFeatures = try? MLDictionaryFeatureProvider(dictionary: [inputName: buffer]) else {
            throw ImageEncodingError.featureProviderError
        }
        let result = try queue.sync { try model.prediction(from: inputFeatures) }
        guard let feature = result.featureValue(for: outputName),
              let multiArray = feature.multiArrayValue else {
            throw ImageEncodingError.predictionError
        }
        return MLShapedArray<Float32>(converting: multiArray)
    }

    /// 批量预测：一次 CoreML 调用处理多张，让 ANE 流水线跑满。
    public func encodeBatch(images: [UIImage]) throws -> [MLShapedArray<Float32>] {
        var embeddings = [MLShapedArray<Float32>]()
        embeddings.reserveCapacity(images.count)

        try autoreleasepool {
            var featureProviders = [MLFeatureProvider]()
            featureProviders.reserveCapacity(images.count)

            for image in images {
                guard let buffer = Self.resizeAndConvertToBuffer(image: image, side: side) else {
                    throw ImageEncodingError.bufferConversionError
                }
                let features = try MLDictionaryFeatureProvider(dictionary: [inputName: buffer])
                featureProviders.append(features)
            }

            let batchProvider = MLArrayBatchProvider(array: featureProviders)
            let batchResults = try queue.sync { try model.predictions(fromBatch: batchProvider) }

            for i in 0..<batchResults.count {
                let result = batchResults.features(at: i)
                guard let feature = result.featureValue(for: outputName),
                      let multiArray = feature.multiArrayValue else {
                    throw ImageEncodingError.predictionError
                }
                embeddings.append(MLShapedArray<Float32>(converting: multiArray))
            }
        }

        return embeddings
    }

    /// 用 CILanczosScaleTransform 缩放后直接渲染进池化缓冲。
    private static func resizeAndConvertToBuffer(image: UIImage, side: Int) -> CVPixelBuffer? {
        guard let cgImage = image.cgImage else { return nil }

        let ciImage = CIImage(cgImage: cgImage)
        let target = CGFloat(side)
        let scaleX = target / ciImage.extent.width
        let scaleY = target / ciImage.extent.height

        guard let filter = CIFilter(name: "CILanczosScaleTransform") else { return nil }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(scaleY, forKey: kCIInputScaleKey)
        filter.setValue(scaleX / scaleY, forKey: kCIInputAspectRatioKey)

        guard let outputImage = filter.outputImage else { return nil }

        var pixelBuffer: CVPixelBuffer?
        if let pool = pool(forSide: side) {
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }
            ciContext.render(outputImage, to: buffer)
            return buffer
        }

        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            side, side,
            kCVPixelFormatType_32ARGB,
            attrs as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }
        ciContext.render(outputImage, to: buffer)
        return buffer
    }
}

enum ImageEncodingError: Error {
    case resizeError
    case bufferConversionError
    case featureProviderError
    case predictionError
}
