//
//  SimilarPhotoCollectionView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//  以图搜图的三列网格，从看图页上滑展开。
//

import SwiftUI
import os.log

struct SimilarPhotoCollectionView: View {
    @ObservedObject var photoSearcher: PhotoSearcher

    @Environment(\.displayScale) private var displayScale

    private static let itemSpacing = 2.0
    private static let itemCornerRadius = 4.0
    private static let itemSize = CGSize(width: 108, height: 108)

    private var imageSize: CGSize {
        CGSize(
            width: Self.itemSize.width * min(displayScale, 3),
            height: Self.itemSize.height * min(displayScale, 3)
        )
    }

    private let threeColumnGrid = [
        GridItem(.flexible(minimum: 40), spacing: itemSpacing),
        GridItem(.flexible(minimum: 40), spacing: itemSpacing),
        GridItem(.flexible(minimum: 40), spacing: itemSpacing),
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: threeColumnGrid, alignment: .center, spacing: Self.itemSpacing) {
                ForEach(photoSearcher.similarPhotoAssets) { asset in
                    GeometryReader { gr in
                        NavigationLink {
                            PhotoView(
                                asset: asset,
                                cache: photoSearcher.photoCollection.cache,
                                photoSearcher: photoSearcher
                            )
                        } label: {
                            photoItemView(asset: asset)
                                .scaledToFill()
                                .frame(width: gr.size.width, height: gr.size.height)
                                .clipped()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(asset.accessibilityLabel)
                    }
                    .clipped()
                    .aspectRatio(1, contentMode: .fill)
                    .clipShape(RoundedRectangle(cornerRadius: Self.itemCornerRadius, style: .continuous))
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func photoItemView(asset: PhotoAsset) -> some View {
        PhotoItemView(asset: asset, cache: photoSearcher.photoCollection.cache, imageSize: imageSize)
            .overlay(alignment: .bottomLeading) {
                if asset.isFavorite {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.3), radius: 5, x: 0, y: 1)
                        .font(.callout)
                        .offset(x: 4, y: -4)
                        .accessibilityHidden(true)
                }
            }
            .onAppear {
                Task {
                    await photoSearcher.photoCollection.cache.startCaching(for: [asset], targetSize: imageSize)
                }
            }
            .onDisappear {
                Task {
                    await photoSearcher.photoCollection.cache.stopCaching(for: [asset], targetSize: imageSize)
                }
            }
    }
}
