//
//  ConfigView.swift
//  寻照 XunZhao
//
//  移植自 Queryable (MIT License, Copyright (c) 2023 Ke Fang)
//

import SwiftUI
import UniformTypeIdentifiers

struct ConfigView: View {
    @State private var showAboutText = false
    @State private var showAlbumPrivacyText = false
    @State private var showCrashReportText = false
    @State private var showTOPK_SIMSlider = false
    @EnvironmentObject var photoSearcher: PhotoSearcher
    @State private var sliderValue: Double = 120

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        Form {
            Section {
                Label("关于寻照", systemImage: "book")
                    .accessibilityAddTraits(.isButton)
                    .onTapGesture {
                        withAnimation { showAboutText.toggle() }
                    }

                if showAboutText {
                    Text("寻照把多模态模型（**CLIP**）整个装进了 App，全部计算都在你的手机上进行。你可以用一句任意的话去描述照片内容——「窗边打盹的橘猫」「雨天的车窗」「朋友举杯的那张」——它会把最接近的照片排在最前面，像在草垛里找一根针。\n\n与常见的以图搜图不同，寻照吃的是**长描述**：说得越具体，结果越准。\n\n模型对英文最敏感，中文描述也能用，但建议同时试一两个英文关键词。")
                        .foregroundStyle(.gray)
                }

                Label("相册隐私", systemImage: "photo")
                    .accessibilityAddTraits(.isButton)
                    .onTapGesture {
                        withAnimation { showAlbumPrivacyText.toggle() }
                    }

                if showAlbumPrivacyText {
                    Text("寻照把相册隐私当作底线。\n\n这不是一句承诺：寻照刻意避开了所有需要联网的环节，**飞行模式下也能完整跑通**。\n\n你会发现它**不申请网络权限**，因此照片数据在物理上没有离开这台设备的通道。\n\n由于完全离线，做了这些取舍：\n- 模型内置在 App 里，而不是首次启动时下载。\n- 一次买断，不做免费下载加内购（内购需要联网）。\n- 照片不显示拍摄地点（逆地理编码需要联网）。\n- 索引需要你手动触发，不会在后台偷偷跑。\n\n你的照片只属于你。")
                        .foregroundStyle(.gray)
                }

                Label("结果数量", systemImage: "circle.grid.2x1.right.filled")
                    .accessibilityAddTraits(.isButton)
                    .onTapGesture {
                        withAnimation { showTOPK_SIMSlider.toggle() }
                    }

                if showTOPK_SIMSlider {
                    Slider(value: $sliderValue, in: 10...1000, step: 10)
                        .padding(.horizontal)
                        .tint(.primary)
                        .labelsHidden()
                        .onChange(of: sliderValue) { _, newValue in
                            photoSearcher.TOPK_SIM = Int(newValue)
                        }
                    Text("最多显示 \(photoSearcher.TOPK_SIM) 张结果")
                        .foregroundStyle(.gray)
                }

                Label("崩溃与反馈", systemImage: "ant")
                    .accessibilityAddTraits(.isButton)
                    .onTapGesture {
                        withAnimation { showCrashReportText.toggle() }
                    }

                if showCrashReportText {
                    Text("寻照跑在最新的 Core ML 框架上，个别机型可能出现闪退或结果异常。\n\n如果符合系统要求仍然闪退，可以先试：\n- 关掉其他吃内存的 App。\n- 关闭低电量模式后重试。\n- 相册特别大时，分几次建索引。")
                        .foregroundStyle(.gray)
                }
            } header: {
                Text("使用指南")
            }

            Section {
                Label("识别引擎", systemImage: "cpu")
                    .badge(Text("MobileCLIP S2"))
                Label("运行方式", systemImage: "wifi.slash")
                    .badge(Text("完全离线"))
                Label("索引状态", systemImage: "internaldrive")
                    .badge(Text(photoSearcher.totalUnIndexedPhotosNum > 0 ? "待更新 \(photoSearcher.totalUnIndexedPhotosNum) 张" : "已是最新"))
                Label("版本", systemImage: "number")
                    .badge(Text(appVersion))
            } header: {
                Text("运行信息")
            }

            Section {
                Label("索引文件只存在本机的 Application Support 目录，卸载 App 即一并移除。", systemImage: "lock.shield")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            sliderValue = Double(photoSearcher.TOPK_SIM)
        }
        .navigationBarTitle("", displayMode: .inline)
    }
}

#Preview {
    NavigationStack {
        ConfigView().environmentObject(PhotoSearcher())
    }
}
