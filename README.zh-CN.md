# 声键 Vibe Key Mobile

[English](README.md) · **简体中文** · [官网](https://vibe-key-mobile.vercel.app/?lang=zh) · [使用教程](https://vibe-key-mobile.vercel.app/guide/?lang=zh) · [快速上手](#快速上手) · [构建与测试](#构建与测试)

把 Android 手机或 iPhone 变成 Windows 或 Mac 的语音键盘。在 Cursor、Claude Code 或 Codex CLI 里点一下输入框，按住手机语音键说出需求。松开后，检查电脑上填入的文字，再点「发送」。

你可以把常用提示词存成[自定义按键](#快捷键与发送方式)，也可以用自己的词库进行[离线转写](#离线转写)。手机和电脑通过局域网直连，无需注册或填写 API Key。

## Android 应用截图

| 听写与检查草稿 | 编辑快捷键 | 设置离线 Whisper |
| :---: | :---: | :---: |
| [<img src="web/public/android/zh-1.png" width="250" alt="带有提示词草稿、按住说话和发送按钮的语音键盘">](web/public/android/zh-1.png) | [<img src="web/public/android/zh-2.png" width="250" alt="快捷键编辑界面中的自定义测试按键和添加快捷键按钮">](web/public/android/zh-2.png) | [<img src="web/public/android/zh-3.png" width="250" alt="Windows Whisper 离线听写设置，自定义词库包含 Nuxt、TypeScript 和 Vercel">](web/public/android/zh-3.png) |

*截图来自 Android 测试环境，展示模拟的 Windows 连接和示例草稿。点击图片可查看大图。*

## 快速上手

从下面各选一个手机端和电脑端。表中的 `dist/` 是本地构建产物目录，构建方法见文末。

| 平台 | 安装与首次授权 |
| --- | --- |
| Android 9+ | 安装[官网正式签名的 APK](https://vibe-key-mobile.vercel.app/downloads/VibeKeyMobile.apk)。扫码时允许使用相机，首次录音时允许使用麦克风。 |
| iOS 17+ | 在 Xcode 打开 `ios/VibeKeyMobile.xcodeproj`，选择开发团队和真机，签名运行。允许本地网络、相机和麦克风。Apple 听写还需语音识别权限。 |
| Windows | 运行 `dist/VibeKeyMobile.exe`，无需安装。防火墙只允许专用网络。32 位构建面向 Windows 7 及以上，Win7 真机尚待验证。 |
| Apple Silicon Mac，macOS 15+ | 解压 `dist/VibeKeyMobile-Mac.zip`，把应用拖到「应用程序」。应用经本机临时签名，未经 Apple 公证。点菜单栏声波图标 →「授权辅助功能」，在「隐私与安全性 → 辅助功能」开启声键，允许本地网络和传入连接。 |

1. **配对。** 手机和电脑连接同一可信 Wi-Fi。Windows 点「显示配对码」，Mac 点菜单栏「Wi-Fi 双栈配对」。手机打开「配对电脑 → 扫码配对」。也可以通过可信渠道传递 Mac 的完整配对串，在手机上手动粘贴。
2. **试一句。** 关掉配对界面，先在记事本或备忘录点一下。按住手机语音键，等显示正在听再说「给搜索框加上三百毫秒防抖」。首次授权后需要再按住一次。松开，核对文字。默认只填入，点「发送」才按 Enter。
3. **开始编程。** 把光标移到 AI 工具的输入框，再说出需求。手机保留最近一份草稿。修改草稿后，在电脑上选中要替换的文字，再点「填入光标」。点「发送」只按回车，不会重新填入草稿。新一次听写会覆盖草稿。

**语言。** 网站和各端界面支持中文、英语、日语、韩语、西班牙语、葡萄牙语、法语、德语和俄语。Android 可在设置中选择「界面语言」。应用默认跟随系统界面语言，支持单独设置应用语言的系统也可分别选择。手机听写语言可独立选择中文或英文。Android 的 Vosk 只识别中文。用户编辑的常用语和键名保留原文。

### 关闭、暂停与更新

- Windows 关闭或最小化会隐藏二维码，接收端继续在当前用户的系统托盘运行。单击图标或再次打开程序即可恢复。右键图标可暂停、恢复、撤销所有配对或退出。找不到图标时检查任务栏隐藏区域。Windows 配对码会在 60 秒后隐藏。
- Mac 在菜单栏运行，不显示 Dock 图标。通过菜单暂停或退出。更新前先退出旧版再替换程序，保留已有配对。若辅助功能失效，重新添加应用并重启。Mac 复制的配对串在剪贴板内容未变时会于 60 秒后清除。

## 快捷键与发送方式

默认首行是撤销、换行、粘贴。「更多」展开其他键。「编辑」可修改、新增或隐藏按键，长按也可编辑。开启「按电脑应用切换键盘」后，手机按前台应用名称加载布局。切换应用后等手机显示目标名称再操作，通常需几秒。

| 动作字段 | 用途 |
| --- | --- |
| `text:运行测试，修复失败用例并总结原因。` | 一键填入一段常用提示词。 |
| `Cmd+Shift+P` | 打开支持该组合键的编辑器命令面板。Windows 将 Cmd 映射为 Ctrl，Cmd+Tab 映射为 Alt+Tab。 |
| `Shift+Enter` | 在支持该组合键的输入框中换行。 |
| `F7` | 在支持的 Codex CLI 输入框撤销未提交的编辑，普通撤销仍用 Cmd+Z。 |
| `Ctrl+C` | 确认目标后发送一次中断键。在有文字且等待输入的 Codex CLI 可用于清空草稿。空输入或任务运行中可能退出或中断任务。 |

可组合 Cmd、Ctrl、Alt 或 Option、Shift 和字母、数字、`-`、`=`、Enter、Tab、Space、Esc、Delete、方向键。F7 和 Ctrl+C 可按需自行添加。手机草稿旁的「清空」只清手机内容。终端对快捷键的处理各不相同，声键无法判断当前标签页、进程或草稿内容，也不能撤销已提交的请求。

**手动发送**支持左右调整发送键，也可选点击开始和结束录音。**松开自动发送仅 Mac 可用**，按住说话，在松开且识别完成后粘贴并按一次 Enter。手改草稿、常用语和输入法听写不触发自动回车。终端收到 Enter 可能执行命令。

## 离线转写

### 手机听写

Android 内置 Vosk Small，首次启动模型需解压和加载。未连接电脑时可先存入草稿。系统语音服务可能联网，错误 2 表示联网失败。没有系统语音服务时可在草稿区使用输入法语音再手动填入。iPhone 默认要求本机 Apple 听写，取决于设备和语言资源。关闭离线限制后 Apple 可能联网处理录音。

### Windows Whisper

1. 在电脑点「选择模型」或「管理模型」，选择 **Base（148 MB）** 或 **Large V3 Turbo Q5_0（574 MB）**。老电脑建议先试 Base。打开对应子菜单，从 Hugging Face 或第三方 HF-Mirror 下载。下载可取消或重试。程序启动时不会自行下载模型。
2. 如果 Base 下载失败，先尝试切换来源。程序支持当前用户的 Windows 手动代理，环境变量 `HTTPS_PROXY` 优先。系统手动代理不稳定时，可选「HF-Mirror（第三方镜像 · 直连）」让本次下载不经过代理。若浏览器能下载，可保存下表中的文件，再在对应模型子菜单选择「从文件导入…」。请下载实际二进制文件。不要使用仅英语的 base.en、其他量化版本或 Mac 的 Core ML 文件。
3. 下载和导入均校验大小、SHA-256 并尝试加载。校验失败时重新下载，写入失败时检查磁盘空间与权限，加载失败时释放内存或改用 Base。文件存放于 `%LOCALAPPDATA%\VibeKeyMobile\`。两个模型可共存，切换时会校验。移除仅删除当前模型，不影响配对。
4. 等待「已就绪」，在 Android 设置选择「Whisper · Windows 离线」或在 iPhone 启用 Windows Whisper。Android 更换配对后需重新选择电脑转写。Windows 需手动确认发送。

| [whisper.cpp](https://github.com/ggml-org/whisper.cpp/tree/v1.5.4) 模型 | SHA-256 |
| --- | --- |
| [ggml-base.bin](https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin) | `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe` |
| [ggml-large-v3-turbo-q5_0.bin](https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin) | `394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2` |

### Mac WhisperKit

点菜单栏「下载 WhisperKit · Large V3 Turbo (632 MB)」。再次打开菜单查看进度。首次加载会生成本地缓存，等模型就绪后，在 Android 选择「WhisperKit · Mac 离线」或在 iPhone 开启 Mac WhisperKit。模型存放于 `~/Library/Application Support/VoicePad/WhisperKit`。菜单内可移除模型并保留配对。采用 [WhisperKit 1.1.1](https://github.com/argmaxinc/argmax-oss-swift/tree/v1.1.1) 和 [Large V3 Turbo](https://huggingface.co/argmaxinc/whisperkit-coreml/tree/main/openai_whisper-large-v3-v20240930_turbo_632MB)。

### 自定义词库和长录音

选择电脑转写后，在手机设置打开「自定义词库」。每行一个词，保留希望识别的大小写，如 `Nuxt`、`TypeScript`、`Claude Code`。保存时去掉空行和重复词，使用英文逗号和空格连接，总计最多 200 个 UTF-8 字节。清空保存即可停用。词库保存在手机上，仅在电脑转写时与录音一同加密发送。词条可引导识别，仍需检查专有名词和路径。

电脑转写每次最长两分钟，录音在内存中处理，接收端不保存音频文件。首次加载或旧 CPU 可能耗时较长，建议分段。手机最多等待转写 4 分钟，录音开始时取得的焦点凭证有效期为 3 分钟。过期后请检查手机草稿，重新确认电脑光标后手动填入。

## 连接排查

- **连接超时。** 检查 TCP 39681、防火墙、访客网络或路由器设备隔离。Windows 使用私网 IPv4，多网卡时点「切换网络」，刚联网可点「刷新网络」。Mac 优先 en0，双栈配对提供 IPv4 和 IPv6 链路本地地址。手机仅在连接或等待初始挑战失败时换地址，已发请求不会重放。可改用手机热点，地址变化后重新扫码。
- **收到提示但没有文字。** 先在普通文本框测试。Mac 写入剪贴板并模拟 Cmd+V，Windows 使用 Unicode 模拟输入，部分管理员窗口、终端和自绘控件可能不接收。手机显示「已发送」仅代表已派发。超时后先检查电脑，避免重复输入。
- **焦点变化。** 自动填入会比较开始录音和提交时的目标。网页和终端可能将不同输入位置报告为同一控件。常用语、手动填入和按键直接作用于当前焦点。避免在敏感窗口使用。
- **配对安全。** 二维码和配对串就是控制凭据，请勿分享或将端口暴露到公网。所有已配对手机共享同一密钥。「忘记」只删除手机记录，丢失手机时请从电脑撤销所有配对。密钥保存在 Android 应用私有偏好、iPhone 钥匙串、Windows 当前用户 DPAPI 保护的文件和 Mac 的用户级 Application Support/VoicePad 目录。Mac 未使用硬件密钥库。
- **数据流向。** 手机与接收端使用 AES-256-GCM 和每次请求的新随机挑战，直接传输文字、按键、电脑转写录音及词库，接收端返回前台应用名。无独立中转服务器。手机系统或输入法听写取决于对应服务。

## 构建与测试

从仓库根目录运行各端脚本，首次构建需要网络。

| 目标 | 命令与依赖 |
| --- | --- |
| Android | JDK 17、Android SDK platform 35、build-tools 35.0.0。设置 `ANDROID_HOME` 后运行 `bash android.sh`，下载并校验 Vosk 中文模型、Vosk Android、JNA 和 ZXing core 3.5.3，许可见 `android/assets`。 |
| Windows | Linux 或 WSL，Go 1.20.14，MinGW-w64 i686 POSIX 编译器（Ubuntu 的 `g++-mingw-w64-i686-posix`）。`bash windows.sh` 校验固定版 whisper.cpp，内嵌 SSE2 与 AVX2 引擎，运行主机测试和静态检查。在 Windows 执行 `build/receiver.test.exe`。 |
| Mac | 安装 Xcode，运行 `bash mac.sh` 获取并校验 WhisperKit 源码，再运行 `bash test.sh`。本机 39682 模拟接收端测试 Java/Swift 认证、中文传输、凭证复用拒绝和快捷键，不投递真实按键。 |
| iPhone | 在已启动的模拟器执行 `bash ios.sh`，可用 `SIMULATOR` 指定 UDID。先构建 Mac，再用专用模拟器执行 `bash ios.sh test`，会修改并恢复第一个默认按键。模拟器使用手动配对，模拟器包不能安装到真机。 |

模型权重另行下载。发布前请在目标系统验证扫码、局域网、听写质量、应用切换和实际输入。

### Android 签名与升级

官网从 0.7.1 开始使用正式签名。已安装官网 0.7 的用户可直接安装新版，无需先卸载。APK 包含签名轮换证明，用于保留原有的配对和设置。其他密钥签名的自行构建版本可能无法覆盖安装。卸载会清除本地数据。

用 `apksigner verify --verbose --print-certs VibeKeyMobile.apk` 验证安装包。正式签名证书的 SHA-256 指纹为 `e2e66fb98572cdbd54d84d072fbe5b7dfbd3db88efa69be476e210de078926cb`。

- 开发时运行 `bash android.sh` 生成 `dist/VibeKeyMobile-debug.apk`。WSL 可使用 Windows JDK 和 SDK，将 `ANDROID_HOME` 设为挂载路径。若安装的是 SDK 34，设置 `ANDROID_PLATFORM=34` 和 `ANDROID_BUILD_TOOLS=34.0.0`。
- 维护者运行 `bash android.sh release` 生成官网使用的 `dist/VibeKeyMobile.apk`。用 `VIBE_SIGNING_DIR` 指向包含 `release.p12`（别名 `vibe-key-mobile`）和 `release.lineage` 的目录，`VIBE_SIGNING_PASSWORD_FILE` 指向独立的密码文件。请在仓库外分别安全备份，后续发布继续使用同一密钥和轮换证明。

## Nuxt 网站与 Vercel

网站有九种语言，每种包含首页和使用指南，共 18 页。中文为 `/` 和 `/guide/`。其他语言在路径前加 `en`、`ja`、`ko`、`es`、`pt`、`fr`、`de` 或 `ru`，如 `/ja/guide/`。九语 Android 界面截图使用测试环境和示例草稿。

访问 `/` 或 `/guide/` 时，网站按浏览器偏好顺序匹配支持的语言。没有匹配项时显示英文。手动选择的语言保存在当前浏览器中，选择「跟随浏览器」可恢复自动匹配。带语言前缀的链接始终显示指定语言。

使用 Node.js 22.12+ 或 24，开发时在 `web/` 执行 `npm ci` 和 `npm run dev`。静态发布时替换以下域名。

```sh
cd web
npm ci
export SITE_URL=https://your-domain.example
npm run generate
npm test
```

部署 `web/.output/public/` 到域名根目录。Vercel 导入仓库时将 **Root Directory 设为 `web`**，使用 `web/vercel.json` 自动构建与测试。修改变量或更新文件后重新部署。

| 环境变量 | 说明 |
| --- | --- |
| `SITE_URL` | 完整 HTTPS 根地址。默认使用 [VERCEL_PROJECT_PRODUCTION_URL](https://vercel.com/docs/environment-variables/system-environment-variables)。没有域名时省略规范链接、语言互链及站点地图。Preview 加入 noindex 并省略站点地图。 |
| `GITHUB_REPO_URL` | 导航栏和页脚仓库地址，默认 `https://github.com/Shiuwn/voice-pad`。检查匿名访问权限。 |
| `ANDROID_DOWNLOAD_URL`、`WINDOWS_DOWNLOAD_URL`、`MAC_DOWNLOAD_URL` | 安装包的公开 HTTPS 直链，优先于本地 `dist/`。Git 忽略构建产物，建议先上传到 GitHub Releases 或对象存储。无链接和文件时显示暂未发布。请勿写入密钥，发布后验证外链可下载。 |
