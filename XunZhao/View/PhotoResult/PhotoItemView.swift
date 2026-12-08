//
//  PhotoItemView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//

import SwiftUI
import Photos

struct PhotoItemView: View {
    var asset: PhotoAsset
    var cache: CachedImageManager?
    var imageSize: CGSize

    @State private var image: Image?
    @State private var loadedID: String?
    @State private var imageRequestID: PHImageRequestID?

    /// 只显示与当前 asset 匹配的图，避免复用时闪一下上一张
    private var displayImage: Image? {
        loadedID == asset.id ? image : nil
    }

    var body: some View {
        Group {
            if let displayImage {
                displayImage
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fill)
                    .transition(.opacity)
            } else {
                Rectangle()
                    .fill(Color(uiColor: .secondarySystemFill))
                    .aspectRatio(1, contentMode: .fill)
                    .overlay {
                        ProgressView().scaleEffect(0.5)
                    }
            }
        }
        .task {
            guard loadedID != asset.id, let cache else { return }
            imageRequestID = await cache.requestImage(for: asset, targetSize: imageSize) { result in
                Task { @MainActor in
                    if let result, let ui = result.image {
                        self.image = Image(uiImage: ui)
                        self.loadedID = asset.id
                    }
                }
            }
        }
    }
}
