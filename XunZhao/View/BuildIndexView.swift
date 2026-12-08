//
//  BuildIndexView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//

import SwiftUI

struct BuildIndexView: View {
    @ObservedObject var photoSearcher: PhotoSearcher

    var body: some View {
        switch photoSearcher.buildIndexCode {
        case .DEFAULT:
            Text("")

        case .LOADING_PHOTOS:
            ProgressView {
                Text("正在读取相册…")
            }

        case .PHOTOS_LOADED:
            StartBuildView(photoSearcher: photoSearcher)

        case .LOADING_MODEL:
            ProgressView {
                Text("正在加载模型…")
            }
            .onAppear {
                Task {
                    await photoSearcher.loadImageIncoder()
                }
            }

        case .IS_BUILDING_INDEX:
            BuildingIndexView(photoSearcher: photoSearcher)
                .onAppear {
                    Task {
                        UIApplication.shared.isIdleTimerDisabled = true
                        await photoSearcher.buildIndex()
                        UIApplication.shared.isIdleTimerDisabled = false
                    }
                }

        case .BUILD_FINISHED:
            BuildFinishView(photoSearcher: photoSearcher)

        default:
            Text("")
        }
    }
}

struct StartBuildView: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var photoSearcher: PhotoSearcher

    private var isDarkMode: Bool { colorScheme == .dark }

    var body: some View {
        VStack(spacing: 16) {
            Text("共 \(photoSearcher.totalUnIndexedPhotosNum) 张照片需要建立索引。")
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            // 低电量模式下 ANE 会被限频，容易在批量推理时被杀，先提示用户
            if ProcessInfo.processInfo.isLowPowerModeEnabled && photoSearcher.totalUnIndexedPhotosNum > 300 {
                Text("* 建索引期间请关闭低电量模式。")
                    .foregroundStyle(.red)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }

            Button {
                if photoSearcher.totalUnIndexedPhotosNum > 0 {
                    photoSearcher.changeState(from: .PHOTOS_LOADED, to: .LOADING_MODEL)
                } else {
                    photoSearcher.changeState(from: .PHOTOS_LOADED, to: .BUILD_FINISHED)
                }
            } label: {
                Text("开始索引")
                    .font(.title)
                    .padding()
                    .frame(minWidth: 200)
                    .foregroundStyle(isDarkMode ? .black : .white)
                    .background(isDarkMode ? Color.white : Color.black)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint("为所有未索引的照片建立索引，可能需要几分钟，取决于待索引照片的数量")
        }
    }
}

struct BuildingIndexView: View {
    @ObservedObject var photoSearcher: PhotoSearcher

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                Image(uiImage: photoSearcher.curShowingPhoto)
                    .resizable()
                    .scaledToFit()
                    .frame(height: geometry.size.height * 0.8)

                VStack(spacing: 6) {
                    Text("\(photoSearcher.curIndexingNums + 1)/\(photoSearcher.totalUnIndexedPhotosNum) 张已完成索引")
                        .monospacedDigit()

                    Text("全部在本机完成。索引结束前请勿退出或锁屏。")
                        .padding(.horizontal)
                        .foregroundStyle(.gray)
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(height: geometry.size.height * 0.2)
            }
        }
    }
}

struct BuildFinishView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var photoSearcher: PhotoSearcher

    private var isDarkMode: Bool { colorScheme == .dark }

    var body: some View {
        VStack(spacing: 16) {
            Text("索引完成")
                .font(.title2)
                .accessibilityHint(Text("所有照片都已建立索引"))

            Button {
                dismiss()
                photoSearcher.searchResultCode = .MODEL_PREPARED
                if !photoSearcher.searchString.isEmpty {
                    Task {
                        photoSearcher.searchResultCode = .IS_SEARCHING
                        await photoSearcher.search(with: photoSearcher.searchString)
                    }
                }
            } label: {
                Text("开始搜索")
                    .font(.title)
                    .padding()
                    .frame(minWidth: 200)
                    .foregroundStyle(isDarkMode ? .black : .white)
                    .background(isDarkMode ? Color.white : Color.black)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("照片已全部索引完成，点此回到搜索"))
        }
    }
}

#Preview {
    BuildIndexView(photoSearcher: PhotoSearcher())
}
