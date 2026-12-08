# 寻照 XunZhao

用一句话找到相册里的那张照片。**完全离线**。

寻照把 MobileCLIP 模型整个装进 App：相册照片在本机编码成向量，搜索时把你的文字描述也编码成向量，两者算余弦相似度，最接近的排在最前面。照片和搜索文字都不会离开这台设备，飞行模式下同样可用。

## 功能

- **语义搜图**：用「窗边打盹的橘猫」「雨天的车窗」这样的整句话搜索，不是标签匹配。
- **以图搜图**：在看图页向上滑，用这张照片找出相册里与它相似的。
- **批量索引**：一次建索引，之后搜索是毫秒级（MPSGraph 矩阵乘，Float16）。
- **结果数量可调**：10–1000 张，默认 120。
- **离线优先**：不申请网络权限；iCloud 照片需手动授权下载。

## 技术要点

| 部分 | 实现 |
| --- | --- |
| 图像编码 | MobileCLIP S2 Image Encoder（CoreML，256×256） |
| 文本编码 | MobileCLIP S2 Text Encoder（CoreML，77 token） |
| 分词 | 字节级 BPE，vocab/merges 来自 CLIP ViT-B/32 |
| 相似度 | MPSGraph Float16 matmul，CPU 逐条余弦回退 |
| 索引存储 | 自定义二进制格式 + journal + tombstone 压缩 |
| 内存保护 | 输出脱离 IOSurface；像素缓冲池复用；每 500 张让 ANE 回收 |

模型输入/输出名在运行时从 `MLModelDescription` 读取，因此兼容不同来源的 MobileCLIP 导出。

## 构建

模型体积约 211 MB，不进仓库，构建时从 HuggingFace 拉取：

```bash
brew install xcodegen
./scripts/fetch_models.sh CoreMLModels
xcodegen generate
open XunZhao.xcodeproj
```

CI（`.github/workflows/build-ipa.yml`）在 `macos-26` 上产出免签名 IPA：下载模型 → 生成工程 → `xcodebuild` → 打包 `Payload`。

## 要求

- iOS 18.0+
- arm64（A13 及以后芯片的 ANE 调度更稳；更早机型文本编码自动退回 CPU）

## 来源与许可

本项目是 [Queryable](https://github.com/mazzzystar/Queryable)（作者 Ke Fang，MIT License）的移植与中文化版本，界面结构、交互与索引算法沿用原作。

- 原项目：Copyright (c) 2023 Ke Fang，MIT License，见 [LICENSE](LICENSE)
- MobileCLIP 模型：[apple/coreml-mobileclip](https://huggingface.co/apple/coreml-mobileclip)，Apple Sample Code License
- 分词资源：[openai/clip-vit-base-patch32](https://huggingface.co/openai/clip-vit-base-patch32)
