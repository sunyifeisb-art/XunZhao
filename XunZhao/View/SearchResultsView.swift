//
//  SearchResultsView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//  布局与交互保持原样：第一张通栏大图 + 下方三列网格。
//

import SwiftUI
import Photos
import UIKit

extension Color {
    static let weakgreen = Color("weakgreen")
    static let MIDORI = Color("MIDORI")
}

struct SearchResultsView: View {
    @Binding var goToIndexView: Bool
    @ObservedObject var photoSearcher: PhotoSearcher

    var body: some View {
        switch photoSearcher.searchResultCode {
        case .DEFAULT:
            ProgressView {
                Text("正在加载模型…")
            }
            .padding(.top, -UIScreen.main.bounds.height * 0.65)
            .onAppear {
                Task {
                    await photoSearcher.prepareModelForSearch()

                    let hasAccessToPhotos = UserDefaults.standard.bool(forKey: photoSearcher.KEY_HAS_ACCESS_TO_PHOTOS)
                    if hasAccessToPhotos {
                        await photoSearcher.fetchPhotos()
                    }
                }
            }

        case .MODEL_PREPARED:
            Text("")

        case .IS_SEARCHING:
            ProgressView {
                Text("正在搜索…")
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityValue(Text("正在搜索"))
            }
            .padding(.top, -UIScreen.main.bounds.height * 0.65)

        case .NEVER_INDEXED:
            FirstTimeSearchView(photoSearcher: photoSearcher)

        case .NO_RESULT:
            VStack {
                Text("没有找到符合描述的照片。")
                    .foregroundStyle(.gray)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                UpdateIndexView(goToIndexView: $goToIndexView, photoSearcher: photoSearcher)
                Spacer()
            }
            .padding(.top, -UIScreen.main.bounds.height * 0.3)

        case .HAS_RESULT:
            VStack(spacing: 0) {
                if photoSearcher.totalUnIndexedPhotosNum > 0 {
                    UpdateIndexView(goToIndexView: $goToIndexView, photoSearcher: photoSearcher)
                }

                if let translated = photoSearcher.translatedQuery {
                    Text("已按英文关键词「\(translated)」理解你的描述")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }

                ScrollView {
                    if let first = photoSearcher.searchResultPhotoAssets.first {
                        NavigationLink {
                            PhotoView(
                                asset: first,
                                cache: photoSearcher.photoCollection.cache,
                                photoSearcher: photoSearcher
                            )
                        } label: {
                            Top1PhotoView(asset: first, cache: photoSearcher.photoCollection.cache)
                        }
                        .buttonStyle(.plain)

                        PhotoCollectionView(photoSearcher: photoSearcher)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, -UIScreen.main.bounds.height * 0.32)
        }
    }
}

struct FirstTimeSearchView: View {
    @ObservedObject var photoSearcher: PhotoSearcher

    var body: some View {
        VStack {
            TipsView(photoSearcher: photoSearcher)
            Spacer(minLength: 100)
        }
        .padding(.top, -UIScreen.main.bounds.height * 0.32)
    }
}

struct Top1PhotoView: View {
    let defaults = UserDefaults.standard
    var asset: PhotoAsset
    var cache: CachedImageManager?
    @State private var image: Image?
    @State private var imageRequestID: PHImageRequestID?
    private let imageSize = CGSize(width: 1024, height: 1024)

    var body: some View {
        Group {
            if let image {
                VStack(spacing: 6) {
                    image
                        .resizable()
                        .scaledToFill()
                        .accessibilityLabel(asset.accessibilityLabel)

                    Text("向下滚动查看更多结果")
                        .font(.system(size: 16, weight: .light, design: .rounded))
                        .foregroundStyle(.gray)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .padding(.bottom, 6)
                }
            } else {
                ProgressView()
                    .frame(height: 360)
            }
        }
        .frame(maxWidth: UIScreen.main.bounds.width, maxHeight: .infinity)
        .ignoresSafeArea()
        .task {
            guard image == nil, let cache else { return }
            if defaults.bool(forKey: "HAS_NETWORK_PERMISSION") {
                await cache.requestOptions.isNetworkAccessAllowed = true
            }

            imageRequestID = await cache.requestImage(for: asset, targetSize: imageSize) { result in
                Task {
                    if let result, let ui = result.image {
                        self.image = Image(uiImage: ui)
                    }
                }
            }
        }
    }
}

struct TipsView: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var photoSearcher: PhotoSearcher

    var body: some View {
        VStack(alignment: .leading) {
            Label("先给照片建个索引", systemImage: "atom")
                .font(.title)
                .fontWeight(.semibold)

            Text("只有建过索引的照片才能被搜到。")

            Spacer()

            Group {
                HStack(alignment: .top) {
                    Label("寻照完全离线运行，没有网络也照常工作。", systemImage: "wifi.slash")
                }
                Spacer()
                HStack(alignment: .top) {
                    Label("索引只需要做一次。照片多的话可能要几分钟。", systemImage: "timer")
                }
                Spacer()
                HStack(alignment: .top) {
                    Label("相册里新增了照片，需要手动更新一次索引。", systemImage: "arrow.clockwise")
                }
                Spacer()
            }

        }
        .padding()
        .background(Color.MIDORI)
        .foregroundStyle(.black)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding()

        VStack {
            Color.clear.frame(height: 0)

            NavigationLink {
                BuildIndexView(photoSearcher: photoSearcher)
                    .onAppear {
                        Task {
                            photoSearcher.buildIndexCode = .PHOTOS_LOADED
                            await photoSearcher.fetchPhotos()
                            photoSearcher.buildIndexCode = .PHOTOS_LOADED
                        }
                    }
                    .onDisappear {
                        photoSearcher.buildIndexCode = .DEFAULT
                    }
            } label: {
                Text("开始建索引")
                    .font(.title)
                    .padding()
                    .frame(minWidth: 200)
                    .foregroundStyle(colorScheme == .dark ? .black : .white)
                    .background(colorScheme == .dark ? Color.white : Color.black)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

struct UpdateIndexView: View {
    @Binding var goToIndexView: Bool
    @ObservedObject var photoSearcher: PhotoSearcher

    var body: some View {
        Text("为新照片更新索引")
            .accessibilityAddTraits(.isLink)
            .accessibilityHint(Text("点一下为新照片建立索引，之后它们就能被搜到"))
            .foregroundStyle(Color.weakgreen)
            .onTapGesture {
                goToIndexView = true
            }
    }
}

#Preview {
    SearchResultsView(goToIndexView: .constant(false), photoSearcher: PhotoSearcher())
}

public extension UIDevice {
    /// A13 及以后的芯片对 CoreML 的调度更稳定；更早的机型退回 CPU
    static func chipIsA13OrLater() -> Bool {
        // 用 NSRegularExpression 而不是 Swift Regex：后者由字符串构造时类型被擦除，
        // 无法用 match.1 取捕获组，且依赖 bare-slash 编译选项。
        guard let devicePattern = try? NSRegularExpression(
            pattern: "(AppleTV|iPad|iPhone|Watch|iPod)([0-9]+),([0-9]+)"
        ) else {
            return false
        }

        let model = current.model
        let range = NSRange(model.startIndex..<model.endIndex, in: model)
        guard let match = devicePattern.firstMatch(in: model, range: range),
              match.numberOfRanges >= 3,
              let deviceRange = Range(match.range(at: 1), in: model),
              let revisionRange = Range(match.range(at: 2), in: model) else {
            return false
        }

        let deviceModel = String(model[deviceRange])
        guard let majorRevision = Int(model[revisionRange]) else { return false }
        return (deviceModel == "iPhone" || deviceModel == "iPad") && majorRevision >= 12
    }

    static let modelIsValid: Bool = {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machineMirror = Mirror(reflecting: systemInfo.machine)
        let identifier = machineMirror.children.reduce("") { identifier, element in
            guard let value = element.value as? Int8, value != 0 else { return identifier }
            return identifier + String(UnicodeScalar(UInt8(value)))
        }

        func isDeviceValid(identifier: String) -> Bool {
            #if os(tvOS)
            switch identifier {
            case "AppleTV5,3": return false
            case "AppleTV6,2": return false
            case "i386", "x86_64": return false
            default: return false
            }
            #elseif os(iOS)
            return true
            #endif
        }

        return isDeviceValid(identifier: identifier)
    }()
}
