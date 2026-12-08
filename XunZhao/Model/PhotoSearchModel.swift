//
//  PhotoSearchModel.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//  只保留文本编码与相似度计算，模型加载改为运行时定位、失败可恢复。
//

import UIKit
import CoreML
import Foundation
import Accelerate

struct PhotoSearcherModel {
    private var texEncoder: TextEncoder?

    var isReady: Bool { texEncoder != nil }

    mutating func load_text_encoder() {
        do {
            texEncoder = try TextEncoder()
        } catch {
            print("寻照：文本编码器加载失败 \(error)")
            texEncoder = nil
        }
    }

    func text_embedding(prompt: String) -> MLShapedArray<Float32>? {
        guard let encoder = texEncoder else { return nil }
        return try? encoder.computeTextEmbedding(prompt: prompt)
    }

    func cosine_similarity(A: MLShapedArray<Float32>, B: MLShapedArray<Float32>) async -> Float {
        let magnitude = vDSP.sumOfSquares(A.scalars).squareRoot() * vDSP.sumOfSquares(B.scalars).squareRoot()
        guard magnitude > 0 else { return 0 }
        let dotarray = vDSP.dot(A.scalars, B.scalars)
        return dotarray / magnitude
    }

    func spherical_dist_loss(A: MLShapedArray<Float32>, B: MLShapedArray<Float32>) async -> Float {
        let a = vDSP.divide(A.scalars, sqrt(vDSP.sumOfSquares(A.scalars)))
        let b = vDSP.divide(B.scalars, sqrt(vDSP.sumOfSquares(B.scalars)))

        let magnitude = sqrt(vDSP.sumOfSquares(vDSP.subtract(a, b)))
        return pow(asin(magnitude / 2.0), 2) * 2.0
    }
}
