//
//  SearchBarView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//

import SwiftUI

struct SearchBarView: View {
    @FocusState private var inputFocused: Bool
    @ObservedObject var photoSearcher: PhotoSearcher
    @State var searchText: String = ""

    /// 每次进入界面随机换一句示例，让用户一眼看懂「这里能写一整句话」
    private let showString: LocalizedStringKey = [
        "我家的猫趴在窗台上",
        "夜里开着一盏台灯的屋子",
        "窗外在下雪",
        "深蓝色的海",
        "聚会时的合影",
        "海边，浪，夕阳",
        "车窗外的高速公路",
        "对镜自拍",
        "一起举杯",
        "桌上的一杯咖啡",
        "穿红裙子的女孩"
    ].randomElement()!

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField(showString, text: $searchText)
                .multilineTextAlignment(.leading)
                .focused($inputFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(false)
                .accessibilityAddTraits(.isSearchField)
                .accessibilityHint(Text("在这里写一句话，然后回车搜索"))
                .onSubmit {
                    Task {
                        await photoSearcher.search(with: searchText)
                    }
                }
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    self.clearSearch()
                } label: {
                    Image(systemName: "delete.left")
                        .foregroundStyle(Color(UIColor.opaqueSeparator))
                        .accessibilityLabel("清空")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func clearSearch() {
        self.searchText = ""
        inputFocused = true
        photoSearcher.searchString = ""
        photoSearcher.translatedQuery = nil
        photoSearcher.searchResultPhotoAssets = []
        photoSearcher.searchResultCode = .MODEL_PREPARED
    }
}

#Preview {
    SearchBarView(photoSearcher: PhotoSearcher())
}
