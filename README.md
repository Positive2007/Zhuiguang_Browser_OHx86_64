# 追光浏览器（Zhuiguang Browser）

面向 **KaihongOS / OpenHarmony x86_64** 的桌面浏览器，基于系统自带 **ArkWeb（Chromium 132 内核）**，以 ArkTS / ArkUI 独立实现浏览器外壳与功能层，目标是在开鸿桌面环境下提供接近 Chromium 的日常浏览体验。

- 当前版本：**v2.84.22**（versionCode 1001179）
- 包名：`com.positive2007.browser`（已与正式签名绑定，不可更改）
- 兼容 SDK：**API 23**
- 协议：**Apache-2.0**（见 [LICENSE](LICENSE)、[NOTICE](NOTICE)、[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)）

---

## 主要功能

### 浏览与标签
- 多标签页、标签缩略图、中键关闭、滚轮切换（循环、一滚一格）、双击/右键关闭可选
- 拆分视图、垂直标签页、标签搜索、悬停预览卡片、省内存自动冻结
- 前进/后退/刷新、起始页与主页分离、会话恢复、外部链接统一入口

### 地址栏（对齐 Chromium Omnibox 行为）
- 候选排序参考 `ScoredHistoryMatch`：按主机词边界、路径/标题相关性、键入次数（typed visit 权重 20）与访问近期度综合打分，不按字母序
- 内联自动补齐：输入首字符即给出最相关网址，选中后缀可直接覆盖或删除，不反弹
- 「总是显示完整网址」开关（默认关闭，改动即时生效；聚焦编辑时始终显示完整网址）
- 站点信息快速入口、搜索引擎独立切换（地址栏 / 起始页 / 默认）、站内与搜索行分离

### 起始页与书签
- 快捷方式图标统一策略：仅 ≥64px / touch 大图标 56vp 满铺，低清图标以首字/首字母 56vp 色块替代
- 书签栏与书签管理器（左右分栏、文件夹树、↑↓ 排序、拖拽落点对齐 Chromium `CalculateDropLocation`）
- 书签导入支持「导入为书签栏文件夹 / 直接导入」；打开网站后图标即时更新，无需重启

### 隐私与安全
- 内置 uBlock 规则引擎（网络层 `onInterceptRequest` + 元素隐藏 CSS 注入，默认启用）
- 站点设置三档（允许 / 询问 / 屏蔽）：JavaScript、图片、弹窗、通知、声音、自动下载、自动翻译等
- 第三方 Cookie 默认屏蔽、危险下载二次确认、安全浏览提醒、无痕模式
- 密码管理器（preferences + Asset Store）、非密码表单记忆、2FA/暗号下拉选择填入

### 下载、工具与扩展能力
- 真实下载进度、默认下载目录、真实文件名、断点/失败重试、带 Referer 下载
- 资源嗅探（m3u8、图片、音视频、文档直链，仅自定义工具栏按钮触发，不主动弹窗）
- 另存网页为完整离线 HTML、打印为 PDF（真快照 + 17 种纸张预设），两者均进入下载管理
- 开发者工具（基础信息 / 元素 / 网络 / 存储 横向菜单）、源代码查看、查找、页面统计
- 用户脚本兼容层：支持脚本猫 / Tampermonkey 检测、`.user.js` 一键安装与自动/手动更新，不内置扩展、不接入 CEF
- 整页翻译（Edge / GLM-4-Flash / MyMemory / 离线英译中）、阅读模式、二维码、页面缩放（应用接管）
- 原生贴边菜单 + 自定义工具栏（右键工具栏图标可「取消固定」或进入「自定义工具栏」）

---

## 下载与安装

正式签名包在 [Releases](https://github.com/Positive2007/Zhuiguang_Browser_OHx86_64/releases) 发布，每个版本提供两个同内容的架构标识包：

| 文件 | 说明 |
|---|---|
| `Zhuiguang_Browser-v2.84.22-x86_64-signed.hap` | x86_64 模拟器 / 桌面环境 |
| `Zhuiguang_Browser-v2.84.22-arm64-signed.hap` | arm64 设备 |

安装（以 x86_64 模拟器为例）：

```bash
hdc -t 127.0.0.1:10001 install Zhuiguang_Browser-v2.84.22-x86_64-signed.hap
hdc -t 127.0.0.1:10001 shell aa start -b com.positive2007.browser -a EntryAbility
```

> 两个包 SHA256 相同，均为正式签名；覆盖安装前请确认签名与原应用一致。

---

## 从源码构建

1. 使用 **DevEco Studio**（API 23 SDK）打开本工程根目录 `KaihongBrowser/`。
2. 复制 `build-profile.template.json5` 为 `build-profile.json5`，填入你自己的签名材料（`.cer`、`.p12`、`.p7b` 与密码）；`build-profile.json5` 已加入 `.gitignore`，不会泄露个人签名凭据。
3. 保持 `AppScope/app.json5` 中 `bundleName` 为 `com.positive2007.browser`；若更换包名需重新申请签名与 profile。
4. 命令行构建（PowerShell）：

```powershell
$devEco = "D:\Program Files\Huawei\DevEco Studio_1"
$env:JAVA_HOME = "$devEco\jbr"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
Set-Location "KaihongBrowser"
& "$devEco\tools\node\node.exe" "$devEco\tools\hvigor\bin\hvigorw.js" assembleHap `
  --mode module -p module=entry@default -p product=default -p buildMode=release --no-daemon
```

5. 产物位于 `entry/build/default/outputs/default/entry-default-signed.hap`，可用 `hap-sign-tool` 执行 `verify-app` / `verify-profile` 校验。

---

## 目录结构

```
KaihongBrowser/
├── AppScope/app.json5              # bundleName、版本号
├── build-profile.template.json5    # 签名配置模板
├── entry/src/main/
│   ├── ets/
│   │   ├── pages/Index.ets         # 主界面与浏览器核心逻辑
│   │   ├── common/                 # 存储、过滤、翻译、嗅探、导出、脚本引擎等
│   │   ├── model/                  # 数据模型与设置默认值
│   │   └── entryability/           # 应用入口与外部链接处理
│   ├── module.json5                # 权限、FileOpen skill、Ability 声明
│   └── resources/rawfile/          # 图标字体、uBlock 规则、离线翻译引擎
├── CHANGELOG.md                    # 历史更新日志
├── LICENSE / NOTICE / THIRD_PARTY_LICENSES.md
└── README.md
```

---

## 更新日志

完整历史见 [CHANGELOG.md](CHANGELOG.md)。当前版本 v2.84.22（2026-12-27）要点：

1. 起始页快捷方式图标策略优化；书签栏打开网站后实现图标即时更新。
2. 书签导入新增「导入为书签栏文件夹 / 直接导入」层级选项；修复书签管理器切换文件夹时串显其他文件夹书签的问题。
3. 起始页搜索框简化为纯文本输入，回车直接搜索；从起始页打开网站后，点击「后退」可直接返回起始页。
4. 地址栏输入体验优化：输入首个字符即可智能补齐；修复选中文字或补齐后缀后自动恢复的问题；新增「总是显示完整网址」选项（默认关闭，改动即时生效），直接输入完整网址回车即可访问。
5. 工具栏图标右键新增「取消固定」「自定义工具栏」菜单；开发者工具布局修改；修复左上角刷新按钮失效的问题。
6. 翻译卡片弹出即显示默认翻译服务与语言对，识别到英文网页时自动给出「英语 → 中文（简体）」提示。
7. 另存网页为 HTML、打印为 PDF 后均在下载管理中显示；降低后台资源占用，页面加载与窗口操作更轻快。

---

## 开源协议

本项目代码以 **Apache-2.0** 发布：宽松、带明确专利授权、允许商用与闭源分发，且与 Chromium 的 BSD-3-Clause 等宽松协议兼容。

项目为原创实现，部分交互与算法设计参考了 Chromium 开源代码，内置 uBlock Origin 过滤规则与 Bergamot 离线翻译组件；相关版权与许可声明见 [NOTICE](NOTICE) 与 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。

**商标声明**：本项目不是 Google / Chromium 官方产品，与 OpenAtom Foundation、KaihongOS 权利人无隶属或背书关系。

---

## 已知限制

- 不接入 CEF、不自研内核、不内置通用 CRX 扩展；用户脚本通过 ArkWeb 兼容层实现。
- 受平台能力限制，下载管理不提供「打开方式」「打开至文件夹」入口。
- 画中画能力因内核与平台限制已整体撤销。
- 系统打印框架需要普通应用不可申请的 `ohos.permission.PRINT`，打印入口提供「另存为 PDF」与回退的系统打开方式。

---

## 贡献与反馈

欢迎通过 Issue 反馈问题或提出建议，也欢迎 Pull Request。提交前请确认：
- 不修改 `bundleName`；
- 不提交个人签名凭据（`.p12`、密码、`build-profile.json5`）；
- 遵循现有 ArkTS / ArkUI 代码风格并通过 release 编译与验签。
