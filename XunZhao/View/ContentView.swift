//
//  ContentView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//  界面结构与交互保持不变，仅改为中文产品形态。
//

import SwiftUI

struct ContentView: View {
    @State private var goToIndexView = false
    @ObservedObject var photoSearcher = PhotoSearcher()

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 0) {
                    Form {
                        SearchBarView(photoSearcher: photoSearcher)
                    }
                    SearchResultsView(goToIndexView: $goToIndexView, photoSearcher: photoSearcher)
                    Spacer(minLength: 0)
                }
            }
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink {
                        ConfigView().environmentObject(photoSearcher)
                    } label: {
                        Label("设置", systemImage: "gearshape")
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .accessibilityLabel(Text("设置"))
                            .accessibilityHint(Text("关于寻照、隐私说明与反馈方式"))
                    }
                }
            }
            .navigationTitle("寻照")
            .accessibilityAddTraits(.isHeader)
            .navigationDestination(isPresented: $goToIndexView) {
                BuildIndexView(photoSearcher: photoSearcher)
            }
            .ignoresSafeArea(.keyboard)
            .alert(
                "出了点问题",
                isPresented: Binding(
                    get: { photoSearcher.modelErrorMessage != nil },
                    set: { if !$0 { photoSearcher.modelErrorMessage = nil } }
                ),
                actions: {
                    Button("知道了", role: .cancel) { photoSearcher.modelErrorMessage = nil }
                },
                message: {
                    Text(photoSearcher.modelErrorMessage ?? "")
                }
            )
        }
        .accentColor(.weakgreen)
        .tint(.weakgreen)
    }
}

#Preview {
    ContentView(photoSearcher: PhotoSearcher())
}
