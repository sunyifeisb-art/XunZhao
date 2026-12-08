//
//  ModelLocator.swift
//  寻照 XunZhao
//
//  在 App Bundle 中定位 CoreML 模型，并在运行时读取真实的输入/输出名与形状。
//  这样做是为了兼容不同来源的 MobileCLIP 导出（Apple 官方导出与社区导出
//  的 feature name 并不一致），避免把名字写死。
//

import Foundation
import CoreML

struct LocatedModel {
    let url: URL
    let inputName: String
    let outputName: String
    /// 图像模型的输入边长；文本模型为 token 长度
    let inputShape: [Int]
    let inputIsImage: Bool
    let inputIsInt32: Bool
}

enum ModelLocatorError: LocalizedError {
    case notFound(String)
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .notFound(let name):
            return "找不到模型 \(name)"
        case .unreadable(let name):
            return "无法读取模型 \(name) 的描述信息"
        }
    }
}

enum ModelLocator {

    /// Bundle 内所有 .mlmodelc 的候选路径（含子目录）
    private static var compiledModelURLs: [URL] {
        let root = Bundle.main.bundleURL
        var result: [URL] = []
        if let en = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let url as URL in en where url.pathExtension == "mlmodelc" {
                result.append(url)
            }
        }
        return result
    }

    /// 按名字（不含扩展名）定位编译后的模型目录
    static func locate(compiledName: String) throws -> LocatedModel {
        let candidates = compiledModelURLs.filter {
            $0.deletingPathExtension().lastPathComponent == compiledName
        }
        guard let url = candidates.first else {
            throw ModelLocatorError.notFound(compiledName)
        }

        let config = MLModelConfiguration()
        config.computeUnits = .all
        let model: MLModel
        do {
            model = try MLModel(contentsOf: url, configuration: config)
        } catch {
            throw ModelLocatorError.unreadable(compiledName)
        }

        let desc = model.modelDescription
        guard let input = desc.inputDescriptionsByName.first else {
            throw ModelLocatorError.unreadable(compiledName)
        }
        guard let output = desc.outputDescriptionsByName.first else {
            throw ModelLocatorError.unreadable(compiledName)
        }

        var shape: [Int] = []
        var isImage = false
        var isInt32 = false

        if let constraint = input.1.multiArrayConstraint {
            shape = constraint.shape.map { $0.intValue }
            isInt32 = (constraint.dataType == .int32)
        } else if let imageConstraint = input.1.imageConstraint {
            isImage = true
            shape = [imageConstraint.pixelsHigh, imageConstraint.pixelsWide]
        }

        return LocatedModel(
            url: url,
            inputName: input.0,
            outputName: output.0,
            inputShape: shape,
            inputIsImage: isImage,
            inputIsInt32: isInt32
        )
    }
}
