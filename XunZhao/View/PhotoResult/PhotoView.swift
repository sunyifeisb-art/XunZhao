//
//  PhotoView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//  交互保持原样：上滑找相似、下滑关闭/收回、双击缩放由 ZoomableScrollView 提供。
//

import SwiftUI
import Photos

struct PhotoView: View {
    @AppStorage("HAS_NETWORK_PERMISSION") var HAS_NETWORK_PERMISSION: Bool = false

    var asset: PhotoAsset
    var cache: CachedImageManager?
    @State private var image: Image?
    @State private var isFavorite = false
    @State private var isLowerQuality = false
    @State private var showInfo = false
    @State private var showiCloud = false
    @State private var showSimilarImage = false
    @State private var infoIcon = "info.circle"
    @State private var imageRequestID: PHImageRequestID?
    @ObservedObject var photoSearcher: PhotoSearcher
    @Environment(\.dismiss) var dismiss

    private var dateText: String {
        asset.phAsset?.creationDate?.formatted(
            .dateTime.weekday(.wide).day().month().year().hour().minute()
        ) ?? Date().formatted(.dateTime.day().month().year())
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let image {
                    ZStack {
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)

                            ZoomableScrollView {
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .accessibilityLabel(asset.accessibilityLabel)
                            }

                            Text(dateText)
                                .font(.system(size: 16, weight: .light, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 6)

                            Spacer(minLength: 0)

                            if showSimilarImage {
                                Label("向下滑收起下方的相似照片", systemImage: "arrow.down")
                                    .font(.system(size: 16, weight: .light, design: .rounded))
                                    .foregroundStyle(.gray)
                                    .minimumScaleFactor(0.5)
                                    .lineLimit(1)
                            } else {
                                Label("向上滑，用这张照片找相似的", systemImage: "arrow.up")
                                    .font(.system(size: 16, weight: .light, design: .rounded))
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityHint(Text("用这张照片作为查询，找出相册里与它相似的照片"))
                                    .foregroundStyle(.gray)
                                    .minimumScaleFactor(0.5)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 0)
                        }
                        .gesture(
                            DragGesture(minimumDistance: 3.0, coordinateSpace: .local)
                                .onEnded { value in
                                    switch (value.translation.width, value.translation.height) {
                                    case (-100...100, ...0):
                                        // 上滑：以图搜图
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                        showSimilarImage = true
                                        Task {
                                            await photoSearcher.similarPhoto(with: asset)
                                        }
                                    case (-100...100, 0...):
                                        // 下滑：先收相似结果，再退出
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                        if showSimilarImage {
                                            showSimilarImage = false
                                        } else {
                                            dismiss()
                                        }
                                    default:
                                        break
                                    }
                                }
                        )

                        if HAS_NETWORK_PERMISSION && isLowerQuality {
                            VStack {
                                Spacer()
                                HStack {
                                    Spacer()
                                    ProgressView()
                                    Spacer()
                                }
                            }
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                guard image == nil, let cache else { return }
                if HAS_NETWORK_PERMISSION {
                    await cache.requestOptions.isNetworkAccessAllowed = true
                }
                imageRequestID = await cache.requestImage(for: asset, targetSize: PHImageManagerMaximumSize) { result in
                    Task {
                        if let result, let ui = result.image {
                            self.image = Image(uiImage: ui)
                            self.isLowerQuality = result.isLowerQuality
                            self.isFavorite = asset.isFavorite
                        }
                    }
                }
            }

            if showSimilarImage {
                VStack {
                    if photoSearcher.isFindingSimilarPhotos {
                        ProgressView {
                            Text("正在查找相似照片…")
                                .font(.system(size: 16, weight: .light, design: .rounded))
                        }
                        .padding()
                    } else {
                        SimilarPhotoCollectionView(photoSearcher: photoSearcher)
                    }
                }
            }

            if let image {
                HStack {
                    ShareLink(item: image, preview: SharePreview(photoSearcher.searchString, image: image))
                        .font(.system(size: 23))
                        .labelStyle(.iconOnly)
                        .accessibilityLabel("分享")
                    Spacer()

                    if !HAS_NETWORK_PERMISSION && isLowerQuality {
                        Button {
                            showInfo = false
                            infoIcon = "info.circle"
                            showiCloud = !showiCloud
                            Task {
                                guard let cache, isLowerQuality else { return }
                                await cache.requestOptions.isNetworkAccessAllowed = true
                                let allowed = await cache.requestOptions.isNetworkAccessAllowed
                                if allowed {
                                    HAS_NETWORK_PERMISSION = true
                                }
                                imageRequestID = await cache.requestImage(
                                    for: asset,
                                    targetSize: PHImageManagerMaximumSize
                                ) { result in
                                    Task {
                                        if let result, let ui = result.image {
                                            self.image = Image(uiImage: ui)
                                            self.isLowerQuality = result.isLowerQuality
                                        }
                                    }
                                }
                            }
                        } label: {
                            Label("iCloud", systemImage: "icloud.and.arrow.down")
                                .font(.system(size: 23))
                                .labelStyle(.iconOnly)
                                .accessibilityLabel("从 iCloud 下载原图")
                        }
                        Spacer()
                    }

                    if HAS_NETWORK_PERMISSION {
                        Button {
                            showInfo = false
                            infoIcon = "info.circle"
                            isFavorite.toggle()
                            Task {
                                await asset.setIsFavorite(!asset.isFavorite)
                            }
                        } label: {
                            Label("收藏", systemImage: isFavorite ? "heart.fill" : "heart")
                                .font(.system(size: 23))
                                .labelStyle(.iconOnly)
                                .accessibilityLabel(isFavorite ? "取消收藏" : "收藏")
                        }
                        Spacer()
                    }

                    Button {
                        showiCloud = false
                        showInfo.toggle()
                        infoIcon = (infoIcon == "info.circle") ? "info.circle.fill" : "info.circle"
                    } label: {
                        Label("信息", systemImage: infoIcon)
                            .font(.system(size: 23))
                            .labelStyle(.iconOnly)
                            .accessibilityLabel("照片信息")
                    }
                    Spacer()

                    Button {
                        Task {
                            await asset.delete()
                            await MainActor.run { dismiss() }
                            await photoSearcher.deleteEmbeddingByAsset(asset: asset)
                        }
                    } label: {
                        Label("删除", systemImage: "trash")
                            .font(.system(size: 23))
                            .labelStyle(.iconOnly)
                            .accessibilityLabel("删除这张照片")
                    }
                }
                .padding()
                .overlay(alignment: .center) {
                    if showInfo {
                        if isLowerQuality {
                            VStack(alignment: .leading) {
                                Label(
                                    "这张照片还在 iCloud 里。\n为了隐私，寻照按离线设计：如果你不想给它联网权限，可以按拍摄日期在相册里自己找到它。",
                                    systemImage: "exclamationmark.icloud.fill"
                                )
                                .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(10)
                            .background(Color.yellow)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(10)
                            .offset(x: 0, y: -120)
                        } else {
                            VStack(alignment: .leading) {
                                Label("这张照片在本机。", systemImage: "checkmark.circle.fill")
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(10)
                            .background(Color.weakgreen)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(10)
                            .offset(x: 0, y: -90)
                        }
                    }

                    if showiCloud {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(
                                "允许使用无线网络，从 iCloud 下载这张照片。如果你在意隐私，仍然可以完全离线地使用寻照。",
                                systemImage: "wifi"
                            )
                            .fixedSize(horizontal: false, vertical: true)
                            Label("授权完成后，请退出 App 再重新打开一次。", systemImage: "arrow.clockwise")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(10)
                        .background(Color.yellow)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .padding(10)
                        .offset(x: 0, y: -110)
                    }
                }
            }
        }
        .navigationBarTitle("", displayMode: .inline)
    }
}

/// 可缩放的照片容器：UIScrollView 负责双指缩放与回弹，SwiftUI 内容挂在 UIHostingController 上。
struct ZoomableScrollView<Content: View>: UIViewRepresentable {
    private var content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.delegate = context.coordinator
        scrollView.maximumZoomScale = 20
        scrollView.minimumZoomScale = 1
        scrollView.bouncesZoom = true

        let hostedView = context.coordinator.hostingController.view!
        hostedView.translatesAutoresizingMaskIntoConstraints = true
        hostedView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hostedView.frame = scrollView.bounds
        scrollView.addSubview(hostedView)

        return scrollView
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(hostingController: UIHostingController(rootView: content))
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {
        context.coordinator.hostingController.rootView = content
        assert(context.coordinator.hostingController.view.superview == uiView)
    }

    class Coordinator: NSObject, UIScrollViewDelegate {
        var hostingController: UIHostingController<Content>

        init(hostingController: UIHostingController<Content>) {
            self.hostingController = hostingController
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            hostingController.view
        }
    }
}
