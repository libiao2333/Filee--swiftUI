<p align="center">
  <b>Filee · SwiftUI</b><br>
  拖一拖，放一放，转换完成。<br>
  用 SwiftUI 重写的 Filee 文件格式转换器，原生支持 macOS 与 iOS。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-3C3489" alt="macOS 14+">
  <img src="https://img.shields.io/badge/iOS-17%2B-534AB7" alt="iOS 17+">
  <img src="https://img.shields.io/badge/SwiftUI-native-7F77DD" alt="SwiftUI">
  <img src="https://img.shields.io/badge/Liquid%20Glass-macOS%2026%2B%20%7C%20iOS%2026%2B-6A62C9" alt="Liquid Glass">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-1D9E75" alt="MIT license"></a>
</p>

> - **`main` 分支**：SwiftUI 重写版主程序（macOS + iOS）
> - **`installer` 分支**：主程序 + **SwiftUI 创作的 DMG 安装器**源码（`swift/Scripts/DMGBackground.swift`、`swift/Scripts/build-dmg.sh`）
>
> 原 C# / Avalonia 实现（`src/`、`tests/`、`installer/` 等）保留作参考；新版本全部位于 [`swift/`](swift)。

## 特性

- **拖拽即转换**：macOS 上按住 <kbd>⌥</kbd> 拖动文件，光标处弹出环形格式菜单，悬停目标格式松开即转换；支持 <kbd>Tab</kbd> / 滚轮翻面、中心进度环、完成提示
- **原生双端界面**：macOS 主窗口（首页、常规、环形工具栏、预设、主题、关于）+ iOS（首页、转换流程、历史、设置）
- **自适应材质**：macOS 26 / iOS 26 及以上自动使用 Liquid Glass 玻璃效果，macOS 14 / iOS 17 自动回退为经典材质；品牌紫 `#7F77DD`
- **本地转换**：全部转换在本机完成，不联网、不上传文件
- **可定制**：预设（新建 / 编辑 / 环形工具栏配置）、输出命名模板 `{name}`、重名策略（重命名 / 覆盖 / 跳过，绝不覆盖源文件）、历史记录
- **中英文本地化**：跟随系统语言（`en` / `zh-Hans`）

## 支持的格式

| 类别 | 支持 |
| --- | --- |
| 图片 | PNG、JPG、HEIC、AVIF、TIFF、BMP、GIF、ICO（WebP 仅读取） |
| PDF | 图片 → PDF、PDF → 图片 / 文本、PDF 合并 |
| 音频 | M4A（AAC / ALAC）、WAV、AIFF（MP3 / FLAC / AAC 仅读取） |
| 视频 | MP4、MOV、M4V、GIF、提取音频、压缩视频 |
| 文本 | TXT、Markdown、HTML、RTF、PDF |

全部转换基于 Apple 原生框架（ImageIO / CoreImage / PDFKit / CoreText / AVFoundation），无第三方依赖。

## 目录结构

```text
swift/
├── project.yml                  # XcodeGen 工程定义（Filee / FileeKit / FileeKitTests）
├── Filee/                       # App 目标（macOS + iOS）
│   ├── App/                     # 入口、AppModel、iOS 根视图
│   ├── Design/                  # 主题、AppBackdrop 极光背景、玻璃兼容层、通用组件
│   ├── Features/
│   │   ├── Home/                # macOS / iOS 首页
│   │   ├── Donut/               # 环形菜单视图、几何、光标面板与全局手势
│   │   ├── Convert/             # 格式选择、任务进度、结果页、导入
│   │   ├── History/             # 历史记录
│   │   ├── Presets/             # 预设管理（macOS）
│   │   ├── Settings/            # 常规 / 主题 / 关于 / iOS 设置
│   │   └── Toolbar/             # 环形工具栏布局配置（macOS）
│   └── Resources/               # 本地化字符串、Assets（图标构建时生成）
├── FileeKit/                    # 核心框架
│   ├── Models/                  # 格式注册表、预设、环形配置、设置
│   ├── Conversion/              # 图像 / PDF / 音频 / 视频 / 文本转换引擎、任务队列、路径解析
│   ├── Store/                   # 历史存储、目录路径
│   └── Utilities/               # 缩略图、格式化、平台类型
├── FileeKitTests/               # 单元测试（10 项）
└── Scripts/
    ├── GenerateAssets.swift     # CoreGraphics 生成 App 图标与 FileeIcon.icns
    ├── DMGBackground.swift      # （installer 分支）SwiftUI 渲染 DMG 拖拽引导背景
    └── build-dmg.sh             # （installer 分支）一键构建并打包 DMG 安装器
```

仓库根目录其余内容（`src/`、`tests/`、`installer/`、`docs/` 等）为上游原始 C# 实现，保留作参考。

## 构建与运行

环境：macOS 14+、Xcode（含 macOS / iOS SDK）、[XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```bash
cd swift
xcodegen generate
open Filee.xcodeproj
```

- **macOS**：选择 `Filee` scheme → My Mac 运行。首次使用光标拖拽手势需在「系统设置 → 隐私与安全性 → 辅助功能」授权；不授权也可把文件拖到主窗口拖放区转换。
- **iOS**：选择 iPhone 模拟器或真机运行（真机需在 Xcode 配置自己的开发团队签名）。

App 图标资源会在构建前由 `Scripts/GenerateAssets.swift` 自动生成（也可手动执行 `swift Scripts/GenerateAssets.swift`）。

## 构建 DMG 安装器（`installer` 分支）

安装器源码位于 `installer` 分支，切换到该分支后执行：

```bash
git checkout installer
cd swift
bash Scripts/build-dmg.sh
```

脚本会构建 Release 版 `Filee.app`、用 SwiftUI 渲染 660×420 的拖拽引导背景（玻璃槽位 + 箭头 + 提示胶囊），通过 Finder 写入窗口布局，最终输出 `swift/dist/Filee-Installer.dmg`。打开后把 `Filee.app` 拖到 `Applications` 即可安装。

## 已知限制

- 原生编码器不支持 MP3 编码；WebP 仅支持读取
- iPhone 端预设为只读，预设编辑在 Mac 端进行
- iOS 转换结果固定保存到「文件」App 的 `Filee/Converted`
- 本地打包的 DMG 为 ad-hoc 签名、未公证；分发给其他 Mac 首次打开需右键「打开」

## 致谢与许可

基于 [KnifeLemon/Filee](https://github.com/KnifeLemon/Filee) 的 SwiftUI 重写，原项目及本仓库遵循 [MIT License](LICENSE)。
