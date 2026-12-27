# 追光浏览器（原 KaihongBrowser）更新日志

> 适用平台：KaihongOS / OpenHarmony x86（API 23，ArkWeb 内核）
> 包名（bundleName）：`com.positive2007.browser`（保持不变，避免签名与 profile 失效）
> 每个版本均经过 hvigor release 真编译 + SignHap 签名 + `hap-sign-tool` 验签（verify-app / verify-profile 均通过，apl = normal）。

---

> **更新日志写入规则（自 v2.76.0 起）**：按日期聚合。同一天内发布的多个版本合并为该日最终版本一条，省略中间版本号；不同日期各自独立成条。语言简洁、不口语化。面向用户展示的数据见 `entry/src/main/ets/common/ChangelogData.ets`，下方历史明细按日期顺序保留，供追溯。

---

## v2.84.22 图标与书签优化、起始页搜索及地址栏输入体验升级（2026-12-27）

- 起始页快捷方式图标策略优化；书签栏打开网站后实现图标即时更新。
- 书签导入新增「导入为书签栏文件夹 / 直接导入」层级选项；修复书签管理器切换文件夹时串显其他文件夹书签的问题。
- 起始页搜索框简化为纯文本输入，回车直接搜索；从起始页打开网站后，点击「后退」可直接返回起始页。
- 地址栏输入体验优化：输入首个字符即可智能补齐；修复选中文字或补齐后缀后自动恢复的问题；新增「总是显示完整网址」选项（默认关闭，改动即时生效），直接输入完整网址回车即可访问。
- 工具栏图标右键新增「取消固定」「自定义工具栏」菜单；开发者工具布局修改；修复左上角刷新按钮失效的问题。
- 翻译卡片弹出即显示默认翻译服务与语言对，识别到英文网页时自动给出「英语 → 中文（简体）」提示。
- 另存网页为 HTML、打印为 PDF 后均在下载管理中显示；降低后台资源占用，页面加载与窗口操作更轻快。

## v2.83.2 脚本一键安装与更新、资源嗅探及问题修复（2026-12-26）

- 安装管理脚本更方便：脚本管理器新增「搜索脚本」，直达脚本猫搜索页，支持一键安装，无需脚本猫；支持自动与手动检查更新升级。
- 修复HTML文件在文件夹和浏览器内部打开异常的问题；下载管理移除当前不支持的「打开方式」「打开至文件夹」入口。
- 地址栏「Cookie 和网站数据」支持第三方 Cookie 开关与按站点管理设备端网站数据；修复站点权限重复询问的问题。
- 更改暗号、2FA 等验证内容的填充策略为下拉选择填入。
- 自定义工具栏新增可选「资源嗅探」按钮，支持 m3u8、图片、音视频及文档直链；增强下载文件的稳定性。

## v2.82.5 书签排序、下载路径、站点权限三档与表单记忆（2026-12-25）

- 书签管理器为书签和文件夹新增「↑ / ↓」上下移动按钮。
- 书签管理器「编辑 / 重命名」与「移动到文件夹」弹窗统一调整为收藏书签时的窄卡片样式。
- 密码管理器的「导入」及手动粘贴 CSV 入口移至「已保存密码」上方，密码条目较多时也能快速找到。
- 修复书签导出失败的问题。
- 修复深色模式下某些按钮与文字未随外观模式自适应的问题。
- 缩放交互改进：Ctrl 加滚轮的缩放比例实时同步到工具栏，按站点记忆缩放比例。
- 修复胶囊地址栏「生成页面二维码」与「翻译」按钮无法自定义开关的问题，并消除重复按钮。
- 地址栏内联自动补齐：按域名前缀、输入次数、访问频次与最近访问时间动态选出最相关网址，优先提供一级域名，回车直达。
- 地址栏左侧新增「查看站点信息」快速管理入口，点击弹出站点连接安全性、Cookie 和网站数据、网站设置直达面板。
- 更新日志页正文支持选中复制。
- 下载管理新增「默认下载路径」设置，可通过系统文件选择器指定保存目录，设置目录后下载完成不再弹出保存位置选择器；下载文件采用服务器真实文件名，不再出现随机字符命名。
- 大文件导出改为异步分块复制，修复覆盖安装残留状态引发的大文件下载闪退风险。
- 下载管理页全部操作按钮完成标准化处理，新增「打开至文件夹」，以及单条记录「删除」。
- 下载气泡的暂停/继续、取消按钮改为 Edge 风格圆形图标，扩大点击热区并加入悬停高亮。
- 新增 mhtml / mht 文件的打开方式支持；完善 PDF、HTML、MHTML 的文件关联声明，支持在浏览器内下载管理页直接打开相应文件。
- 优化上传/下载链路：加快特定类型网站文件上传的速度；提升文件下载的稳定性。
- 安全浏览新增危险下载提醒：下载可执行程序或安装包前二次确认，可通过「关闭此类提示」选项快捷管理；可在隐私设置中开关。
- 清空下载记录、删除单条下载、清除 Cookie、清空历史记录与删除浏览数据均加入二次确认弹窗，避免误操作。
- 支持「删除浏览数据」：可按时间范围与数据类型（浏览记录、Cookie、缓存、下载记录等）勾选清理。
- 新增「站点设置」：含「允许 / 询问 / 屏蔽」三档，可按网站单独控制 JavaScript、图片、弹出窗口、通知、声音、自动下载与自动翻译提示，并列出已单独设置的网站。
- 支持密码保存/更新，并支持「不再提醒」该站点；新增 Edge 式非密码表单记忆：自动识别暗号、邀请码等文本字段，提交后记住并在下次访问同站点时自动填充，密码管理器中可查看条数与一键清除。
- 修复 PDF 标签悬停预览卡片发黑或延迟。
- 开发者工具补充 DOM 结构摘要、网络资源耗时与本地/会话存储查看；密码管理器支持生成 16 位强密码。
- 补齐快捷键：Ctrl+Shift+A 标签搜索、Ctrl+Shift+D 全部标签收藏、Ctrl+Shift+M 静音、Ctrl+Shift+S 另存为、Ctrl+Shift+O 书签管理器、Ctrl+9 最后一个标签。

## v2.81.5 全局深色外观、真实标签预览与鼠标操作修复（2026-12-24）

- 外观设置新增「浅色 / 深色 / 设备」模式，对齐 Chrome 的外观方案：深色模式同步让浏览器界面、起始页、书签栏、设置及全部内部页面、搜索框与网页切换深色，设备模式跟随系统；网页「强制暗色」保持为独立开关。
- 地址栏左侧与起始页搜索框右侧各增加搜索引擎切换入口，可分别选择搜索引擎并独立保存，互不影响。
- 标签悬停预览改为预抓取并缓存真实页面缩略图：新打开的网址悬停即显示预览，不再出现「正在生成页面预览」等待；起始页、设置等内部页显示真实页面快照，不再使用示意骨架。
- 修复标签栏滚轮切换标签：在顶部标题栏任意位置（标签、空白、按钮）滚动一格即精准切换一个相邻标签，向下切下一个、向上切上一个，滚到末尾后循环回到第一个；修复滚轮连发跳跃、切换后偶发失效，以及循环时整条标签栏突然横向跳动的问题。
- 修复「中键关闭标签」开关无效的问题，开启后鼠标中键点击标签即可关闭该标签。
- 查看已保存密码前需先通过系统身份验证（锁屏密码、指纹或人脸）；设备未设置锁屏密码时直接查看。
- 常规设置中的「浏览器标识（UA）」改为折叠项，点击「自定义」后展开，减少误触；网页实际 UA 可在开发者工具中查看。
- 删除常规设置中与下载内容重复的「常用功能 / 下载管理」入口。
- 设置分类重新归类：「隐私安全与密码管理」收录密码与自动填充；「翻译与下载」收录下载内容；「数据与脚本」收录脚本与扩展。
- 取消独立的脚本管理页面，脚本管理改为折叠在「数据与脚本」中；移除内置脚本库中的「隐藏顶部/底部悬浮广告条」与「移除新窗口跳转限制」。
- 脚本管理的展开收起、内置脚本库与扩展商店的展开收起、自定义工具栏与 UA 折叠，以及「改」「删」按钮均加入悬停高亮。
- 修复展开内置脚本库后设置页无法继续向下滚动的问题；精简关于页面说明文案。
- 起始页快捷站点图标改用通用清晰度策略：自动探测站点高清大图标直接铺满，低分辨率图标按原尺寸清晰显示、不再放大或垫底色，完全取不到时才显示首字色块。

## v2.80.2 自定义工具栏、标签与打开行为、主题配色与标题栏区分、完整离线保存与打印（2026-12-23）

- 工具栏菜单文案改为「关于追光浏览器」。
- 外观新增「自定义工具栏」：按「工具栏 / 您的追光 / 工具和动作」分组显示或隐藏按钮、调整顺序并支持重置为默认设置；主页按钮按 Chrome 标准顺序移至刷新与在拆分视图中打开之间，新增「恢复」按钮重新打开最近关闭的标签。
- 主页支持设为新标签页，也可指定自定义网址；设置主页为当前网页时自动切换到自定义网址模式。
- 标签页设置补齐标签搜索及排序、关闭标签后激活方式、关闭最后一个标签时的行为、双击/右键/中键关闭、滚轮切换、悬停激活与悬停预览卡片。
- 新增「书签与打开行为」栏目，补齐新建标签位置、输入网址与书签打开方式、打开大量书签提示与阈值、主页链接打开方式、网页链接打开方式、弹出窗口打开方式。
- 网页右键「另存为」改为保存完整离线网页：内联可读样式与已加载图片，并多层解包内核返回内容，修复保存后在系统浏览器打开只见字符的问题。
- 下载记录新增「打开方式」：按官方 FileOpen 规范以 UTD 类型与读授权拉起系统应用选择框；`module.json5` 声明 `general.html` / `com.adobe.pdf` FileOpen 能力，使追光出现在 HTML 与 PDF 的打开方式列表中。
- 修复历史记录搜索框输入后未筛选输出的问题：分组 ForEach 的 key 此前只取组名，筛选后组名不变导致旧分组被复用，改为包含组内条目签名。
- 修复「打印（另存为 PDF）」无效的问题：保存时正常弹出位置与命名选择，生成的 PDF 可交由系统应用打开，且不再受网页另存为影响。
- 修复设置页所有选择项左侧标题被右侧换行 Flex 挤成零宽而消失的问题。
- 网页右键菜单原生化评估结论：保持现有自绘浮层，原因是 ArkUI `bindContextMenu` 会先于 `Web.onContextMenuShow` 拦截，拿不到链接、图片、选中文字等上下文信息，且 API 23 原生菜单不支持当前滚动与子引擎切换；工具栏与标签右键菜单已是原生 Menu。
- 外部文件与链接打开行为对齐 Chrome：从文件管理器打开 HTML/PDF 或由外部应用传入链接时，在现有窗口的新标签页打开，不再另起窗口；主动「新建窗口 / 无痕窗口」仍创建独立窗口。
- 补齐 Chrome 快捷键与鼠标操作：Ctrl+L 聚焦并全选地址栏、Esc 还原地址栏或停止加载、Ctrl+Shift+B 显示或隐藏书签栏、Alt+Home 回到主页、F12 与 Ctrl+Shift+I/J 打开开发者工具、Ctrl+S 另存网页、鼠标侧键前进后退。
- 打开设置、密码管理、书签管理器、历史记录等内部页面时改为每次在新标签页打开，不再切换回先前已打开的同名页面；新标签插入位置遵循「新建标签位置」设置（对齐 Chromium `Browser::OpenURL` 的 `NEW_FOREGROUND_TAB`）。
- 主题与标题栏渲染对齐 Chromium ColorProvider（`kColorTabBackgroundActiveFrameActive = kColorToolbar`、`kColorTabBackgroundInactiveFrameActive = kColorSysHeader`、`kColorTabBackgroundInactiveHoverFrameActive` 40% 混合、`GetToolbarTopSeparatorColor`）：当前标签与工具栏同色连成一体，非活动标签与标题栏使用主题色，悬停与分隔线自动按对比度推导；外观设置新增预设配色与自定义 `#RRGGBB` 主题色，无痕模式使用深色标题栏。
- 标签悬停预览卡片：起始页与内部功能页无 Web 快照可用，改为按真实页面布局绘制缩略示意并显示对应功能图标，替代原先空白中的一个小蓝点；标签栏内功能页标签也改用对应功能图标。
- 修复标签搜索面板「关闭」按钮无效：根因是容器 `HitTestMode.Block` 阻塞子组件触摸测试，改为 `Default` 并给关闭按钮显式尺寸；只有纯遮罩才允许用 `Block`。
- 修复设置页大量选项按钮点击后要重启才生效的问题：ArkUI `@Builder` 多参数按值传递时状态变化不刷新内部 UI，全部设置行 Builder 改为单参数对象字面量按引用传递，选中态、开关与依赖分支即时更新。
- 历史记录多选修复：原生 Checkbox 的 `onChange` 与整行 `onClick` 双重触发导致勾选第二条时进程无响应，改为自绘勾选圆并只让点击落在其自身或标题区；删除加防重入保护。
- 历史记录每条新增可见的「×」直接删除按钮，删除与「⋯」按钮悬停时显示圆形灰底与图标加深反馈。
- 起始页标语改为「追光而行，一搜即达」；起始页快捷站点与地址栏、起始页搜索框中的历史/书签联想结果加载真实网站图标（优先使用浏览时落盘的 favicon，其次站点 favicon.ico），加载失败自动回退首字色块或通用图标。
- 起始页图标渲染对齐 Chromium/Edge：对照 `components/ntp_tiles/icon_cache_impl.cc`（`large_icon_url` 优先、`kTouchIcon` > `kFavicon`、帧尺寸 128）与 `most_visited.html`（48px 图标底内仅放 24px 图标），页面加载完成后从 DOM 探测 `apple-touch-icon` / 大尺寸 `link[rel=icon]` 并持久化，图标统一在 56vp 圆角白底卡片内居中显示 40~44vp、`ImageFit.Contain` 保比例，不再把 16/32px favicon 用默认 `Cover` 铺满卡片造成裁切、放大与变形。
- 删除「性能与行为」中与「书签与打开行为」冲突的「链接在新标签打开」开关，网页链接打开方式统一由「书签与打开行为」管理。
- 打印 PDF 补齐 Chrome 风格预览面板：左侧改为真实网页预览（网页标签用 `webPageSnapshot`，起始页/功能页用 `componentSnapshot`，替换原来的假横线示意；`aboutToAppear` 在 Web 初始化前调用 `enableWholeWebPageDrawing()`）；右侧含目标打印机（另存为 PDF / 系统打印对话框）、页面范围（全部 / 自定义页码，按对象级 PDF 子集真实截取）、布局、色彩、17 种 Chromium 预设纸张与自定义宽高、默认/窄/无/自定义四边边距、默认/适合页面宽度/自定义 50%~200% 缩放、页眉和页脚（`@page` 边距框逐页输出标题、日期、网址与页码）与背景图形；按 API23 `WebviewController.createPdf` 的 `PdfConfiguration` 落实全部参数，灰度经打印期 CSS filter 落实，系统打印无 `ohos.permission.PRINT` 时降级为文件打开方式；生成后统计 PDF 页数并用 `DocumentViewPicker` + FileOpen Want 打开。
- 主工具栏改为完全按 `settings.toolbarButtons` 的真实开关与顺序生成（统一 `tbButton()` 分发全部 22 个可配置按钮），修复此前仅 11 个按钮接 `tbHas()`、其余 11 个选项未渲染以及 ↑↓ 排序不影响工具栏的问题；↑↓ 增加圆形胶囊悬停高亮与边界禁用态；`mergeSettings()` 一次性迁移旧配置，恢复用户原有工具栏按钮（保留脚本管理器、不默认加入书签菜单），并加 `toolbarConfigVersion` 标记防止二次覆盖。
- UA 切换立即生效：`setCustomUserAgent` 仅影响新导航，故在 `applyUserAgentToAll()` 中检测 UA 变化并对已打开的网页标签执行 `loadUrl` 重新导航，无需重启浏览器。
- 标签页设置补齐生效：右键关闭开启时把原生上下文菜单改为长按触发，避免拦截右键关闭；滚轮切换改用 API17+ `onAxisEvent` 捕获鼠标滚轮垂直轴（原 `onScroll` 仅在标签栏溢出时触发），并降低横滑阈值；中键、右键关闭默认改为关闭，滚轮切换默认保持开启。
- 「恢复」按钮图标改用 Chromium `ash/resources/vector_icons/undo.icon`（BSD 授权）按字体 em 缩放写入 `kh-icons.ttf` 的 `U+F0E2`，与其他工具栏图标共用同一字体渲染路径，视觉与刷新图标明确区分。
- 修复打印预览下拉列表展开时当前值与边框被遮挡、选项与选择框间距过大的问题：下拉选项紧贴当前项显示并保留完整边框与当前值，选中项蓝色高亮；顶栏「全部页面」与关闭按钮加入悬停高亮。
- release BUILD SUCCESSFUL；verify-app / verify-profile 通过；bundleName 不变、apl=normal。

---

## v2.76.7 地址栏联想、书签与标签栏交互对齐 Chrome（2026-12-22）

- 修复书签管理器「移到根目录」无法把子文件夹内的书签移出到根目录：摘除节点后重新取目标数组再写入，避免状态数组引用失效导致「移出但未落入」；根目录条目不再显示无效入口，移动选择框与右键菜单明确标注当前位置，重复移动给出提示。
- 网页内选中文字右键搜索对齐 Chromium `RenderViewContextMenu::ExecuteCommand`：默认处置为 `WindowOpenDisposition::kNewForegroundTab`，现改为在新标签页打开搜索结果，保留当前页面；「使用其他搜索引擎搜索」同样在新标签页打开。
- 链接打开对齐 Chromium `RenderFrameHostImpl::CreateNewWindow`：`target="_blank"`、GET 表单 `target="_blank"` 及 `window.open(url, '_blank')` 由 ArkWeb 内核在当前 Web 组件直接导航的问题已接管，统一按新前台标签打开（例如 B 站搜索框）；仅处理明确要求新标签且非登录/认证类地址，普通链接、POST 表单与登录流程保持原生行为不受影响。
- 地址栏与起始页搜索框输入即时显示候选：历史网址、默认引擎搜索、内置页面；候选主行显示页面真实标题，副行显示完整网址，同站点多条记录标题相同时附加路径或检索词以便区分。不再用站点通行名代替真实标题；没有真实标题时如实显示网址。
- 历史写入改用实时标题，页面真实标题晚到时回填；重新访问同一网址时若新标题仍是网址派生名，保留此前已保存的真实标题。
- 输入前缀自动补全并高亮选中后缀；回车、方向键、点击均可选用，点击外部收起；下拉行高按实际内容计算，避免只显示一两条候选。
- 书签拖动对齐 Chromium `BookmarkBarView::CalculateDropLocation()`：仅缝隙显示定位线、可拖入文件夹并悬停展开指定位置、停顿后仍可准确放下、拖 A 移 B 防护。
- 标签栏三处对齐 Chromium 源码：关闭后按 `GetNextExpandedActiveTab` 优先选右邻居再左邻居；拖拽按 `TabContainer::GetDropIndex` 四分区（左右 1/4 插缝隙、中间 1/2 占位）并用中性深灰定位线；固定标签收窄为图标宽。
- 网页右键「另存为」改为拉起系统 DocumentViewPicker.save()：可命名、选目录，写入用户可见位置后回写下载记录；修复此前只写沙箱却提示成功、下载目录找不到文件的问题。写入前为 HTML 注入 base href 保证相对资源可解析。
- 工具栏「更多工具」新增轻量开发者工具：Web onConsole 收集网页控制台日志（按标签、带级别/来源/行号，上限 300 条），展示当前网页 21 项基础信息（标题、网址、编码、User-Agent、语言、DOM/链接/图片/脚本/样式/表单、视口/屏幕/像素比、Cookie/存储、加载耗时、资源数），并提供 JavaScript 表达式执行；从网页切换进入时自动定位目标标签。
- 标签栏「+」按钮补齐悬停圆形底色、阴影、轻微放大与提示气泡。
- 点击地址栏首次全选当前网址，再次点击按落点定位光标；直接输入即可替换，不再拼接到旧网址末尾。
- 页面缩放对齐 Chromium ZoomController / ZoomBubbleView：地址栏放大镜改为弹出缩放气泡显示当前真实比例，提供缩小、放大、重置；通过 window.visualViewport.scale 动态读取内核真实缩放（含 Ctrl+滚轮原生缩放），按 Chrome 预设档位以相对倍率施加，修正此前 zoom(factor) 把绝对比例当相对倍率导致显示与实际脱节、无法还原的问题；缩放按站点记忆并在切回时恢复。
- 当日其余版本（v2.68.0 ~ v2.76.6）改进按新规则并入本条。
- release BUILD SUCCESSFUL；verify-app / verify-profile 通过；bundleName 不变、apl=normal。

---

## v2.75.0 地址栏与起始页搜索框联想对齐 Chrome（2026-12-22）

- **用户反馈**：地址栏「联想没有真正实现」——输入后没有分组候选；Chrome 截图里输入 `a` 即出现历史网址（补全后缀选中）、`a - 百度 搜索`、历史记录、内置页；起始页搜索框输入回车也筛不到目标历史。
- **源码依据（Chromium main）**：
  - `components/omnibox/browser/autocomplete_controller.cc`：Provider 聚合 → `SortAndCull` → 选默认项。
  - `components/omnibox/browser/history_quick_provider.cc`：URL/标题命中打分、前缀与多次出现加分、近期访问加分；HQP 分数低于 URL-what-you-typed。
  - `components/omnibox/browser/search_provider.cc`：verbatim 搜索行用 `CollapseWhitespace(input)`，URL 输入时降低搜索 relevance。
  - `components/omnibox/browser/builtin_provider.cc` + `chrome/browser/autocomplete/chrome_autocomplete_provider_client.cc`：`GetBuiltinsToProvideAsUserTypes()` 在输入 scheme 前缀时给出 chrome-urls / flags / settings / version；本项目映射为 about:history / settings / bookmarks / changelog。
  - `components/omnibox/browser/autocomplete_result.cc`：去重 key=目标 URL，`FindTopMatch` 在 allowed-to-be-default 中取最高分并旋转到首位，桌面最多 8 条。
- **实现**：
  - 候选顺序：默认项（URL-what-you-typed 或历史最高分）→ 默认引擎搜索行（用原始输入前缀）→ 历史 → 书签 → 内置页；按目标 URL 去重，上限 8。
  - Chrome 内联补全：`TextInputController.setTextSelection()` 选中补全后缀；搜索行仍用用户真正敲下的前缀，复刻截图里 `aliyun.com` 与 `a - 百度 搜索` 的关系。
  - 未按方向键时回车应用第 0 行默认项（Chrome 行为）；Tab 只接受补全；Esc 撤销补全。
  - 起始页搜索框复用同一套候选，输入即出下拉，回车直达目标历史/内置页；历史页搜索维持实时筛选。
  - 修掉点击候选落空：blur 延迟 180ms 清理，onClick 先取消定时器。
  - 浮层被遮的三层原因：外层 UI Column zIndex 1100 低于书签栏 1150；工具栏 Row 未抬层；x86 ArkUI 在固定高度父 Stack 里只画溢出 Column 的第一行。分别改为外层 1250、工具栏 Row 1200、下拉显式 height(suggestions.length×26+14) 且 clip(false)。
  - `setTextSelection` 会产生一次伪 blur，180ms 后把刚出现的联想框清掉；加 `omniSelecting` 标志忽略伪 blur，起始页空白处 onClick 主动清浮层。
  - 同域名不同页面必须逐条列出：按输入 host 匹配历史 host（忽略 www.）后按 URL 去重，不再只留一条；搜索行对域名式输入也保留。
- **勿回退**：搜索行不能用补全后的整串；内置页在 scheme 前缀与内置页名前缀（ch→更新日志）两种情况下都要列出；历史打分必须含前缀/标题/近期因子且同域名多页面逐条保留；默认项必须排第 0 且可回车直达；下拉高度必须显式给、clip 必须 false；工具栏 Row 与外层 UI 的 zIndex 不能降回去。
- versionCode 1001105。

---

## v2.74.0 书签拖动对齐 Chrome（2026-12-22）

- **背景**：v2.73.x 用户实测反馈——分割线只在新建书签时偶现、拖动时没有；拖进文件夹功能丢失；停顿后松手落空；「拖到左/右半就换位」逻辑混乱。
- **根因**：
  1. 书签栏插入线用 `@Builder bmInsertLine(show: boolean)` 传值，ForEach item 不重建时 @State 变化不重绘 builder 内部 → 线不显示（标签页蓝线是内联 `if` 读 @State 才有效）。
  2. v2.73 把「拖到文件夹=移入」误改为同级排序，丢功能。
  3. 悬停展开 popup 后 popup 项的 `onDragStart` 覆盖全局 `bmDragId` → 拖 A 移 B。
  4. onDrop 用 onDragMove 缓存的 insertIndex，停顿期间状态被清 → 落空。
- **修复（严格照搬 Chromium `BookmarkBarView::CalculateDropLocation()`）**：
  - 普通书签：左半插前、右半插后；文件夹三段式（左边缘 `kDropBetweenPixels=3` 插前 / 中段进入文件夹 / 右边缘插后）；指示线改为 2vp 黑色细线画在目标位置，仅非"进入文件夹"时绘制。
  - 所有插入线调用点从 @Builder 传值改为内联 `if` 读 @State（书签栏/popup/管理器共 5 处）。
  - 恢复「拖到文件夹=移入」+ 悬停约 1s 展开 popup 可放到内部指定位置；popup 项 onDragStart 在已有拖拽源时不覆盖（根治拖 A 移 B）。
  - onDrop 用 event 实时重算落点（等价 Chrome 的缓存 location，兼容 ArkUI 的 onDragLeave 清状态），停顿多久都能放下。
- **验收**：release BUILD SUCCESSFUL；verify-app/verify-profile 通过；bundleName 不变、apl=normal；versionCode 1001104。归档 `追光浏览器-v2.74.0-{arm64,x86_64}-signed.hap`。

---

## v2.73.0 书签拖动定位线 + 落点修正（2026-12-22）

- **现象**：用户反馈书签栏拖动书签时没有明显的分割线，分不清会插到哪里；更严重的是「明明拖的是 A，结果把 B 移出来了」，文件夹里拖动同样无提示且位置错乱。
- **根因**：
  1. 书签栏文件夹项 `onDragEnter` 把插入线索引清成 `-1` 且没有 `onDragMove`，拖到文件夹上永远不显示线；拖到文件夹一律「移入文件夹」，用户只想排序时书签却消失进文件夹。
  2. 拖拽经过文件夹超过 1s 会自动展开 popup，popup 内的行也绑了 `onDragStart` 并覆盖全局拖拽源 `bmDragId`——拖拽源由 A 变成 popup 里的 B，这就是「拖 A 移 B」的直接原因。
  3. 文件夹展开 popup 内完全没有插入线，落点又把深层节点一律 `push` 到末尾，位置全错。
  4. 书签栏 `onAreaChange` 记坐标时把 `globalPosition.x`（Length，可能是字符串）直接 `as number`，与 `getDisplayX()` 比较时类型/数值错配，插入位置算错。
- **修复**：
  - 去掉拖拽悬停自动展开 popup；文件夹项与链接项一视同仁，都按指针落在左/右半显示 3vp 蓝色插入线并同级排序；移入文件夹统一走右键「移动到文件夹」。
  - 书签栏、文件夹下拉、书签管理器三处统一蓝色分割线（竖线/横线两款 Builder），下拉与管理器按上/下半决定插到目标行前/后。
  - 落点用 `bmParentListOf` 找到目标行真实父数组再插入，先摘除源再按 id 定位目标，消除索引偏移；深层节点不再被塞到末尾。
  - 坐标统一经 `bmPx()` 安全转数字。
- **勿回退**：拖拽过程中禁止自动展开 popup（popup 的 `onDragStart` 会劫持 `bmDragId`）；文件夹拖动是同级排序、不是移入；落点必须先摘除源再定位目标。
- versionCode 1001102；release 编译 + verify-app/verify-profile 验签通过、bundleName/apl=normal 复核通过；文件名按用户要求改为纯版本号 `追光浏览器-v2.73.0-{arm64,x86_64}-signed.hap`。

---

## v2.72.3 后台播放恢复 + 标签宽度修复（2026-12-22）

- **现象**：v2.72.x 真机反馈——播放媒体时还在前台就出现「正在运行音视频播放任务」图标与通知；最小化后反而没声音了；另前几个标签关闭按钮不在末尾、右侧留一截。
- **根因**：v2.72.0 把长时任务改由 `refreshMediaPlayingTabs()` 的 600ms 播放轮询驱动。前台播放即申请（弹通知）；最小化后内核 `getMediaPlaybackState()` 读不到 PLAYING，`mediaPlayingIds` 被清空并触发 `syncBackgroundAudioTask(false)` 主动 `stopBackgroundRunning`，把后台保活自己撤掉了。
- **修复**：长时任务改由**窗口可见状态**驱动（`initWindowControls` 里已有的 `windowStatusChange`，能精确识别 `WindowStatusType.MINIMIZE`，这是 2in1 上比 `Ability.onBackground` 更可靠的信号）：
  - 最小化：仅当 `mediaPlayingIds` 非空（确有网页在播）才申请，此时窗口不可见、通知只进通知栏不以前台横幅打扰；同时置 `windowMinimized=true`。
  - 还原（prev===MINIMIZE）：取消长时任务、通知撤销，置 `windowMinimized=false`。
  - `refreshMediaPlayingTabs()` 在 `windowMinimized` 时直接 return，冻结媒体扫描，防止读不到 PLAYING 时的竞态撤保活。
- **标签宽度**：功能/普通标签 Row 固定宽 `tabSlotWidth()`，但标题只有 `constraintSize(maxWidth)` 没有填充，图标+标题+关闭按钮整体靠左挤、短标题右侧空一截。标题后加 `Blank()` 吃掉剩余宽度，把关闭按钮顶到标签末尾。
- **勿回退**：前台不申请长时任务、最小化才申请；`windowMinimized` 冻结轮询不可删；标签关闭按钮前必须有 `Blank()`。
- versionCode 1001101；release 编译 + 验签通过后归档。

---

## v2.72.2 密码页关闭按钮修复（2026-12-22）

- **现象**：用户真机反馈「密码与自动填充」页右上角的「关闭」按钮点击无效，且没有像其他功能按钮一样的胶囊圈底。
- **根因**：`passwordPanel()` 有两处调用——功能标签（`toolbar→密码与自动填充` 走 `openFeatureTab('passwords')`，`featureView` 分发）和浮层（`panel==='passwords'`）。原关闭按钮只执行 `this.panel = 'none'`，但作为功能标签打开时 `panel` 本就是 `'none'`，所以点了毫无反应。
- **修复**：新增 `closePasswordsView()`——浮层路径清 `panel`；功能标签路径（`activeTab().feature==='passwords'`）走 `closeTab(activeTabId)` 真正关闭标签；两种路径都先退出编辑态。关闭/取消按钮改为标准胶囊圈底（`#EAF1FD`/`#F1F3F4` + `borderRadius(14)`，与同页「查看/编辑/删除」规格一致）。
- **勿回退**：功能页类 Builder（密码/脚本/下载/历史等）经 `openFeatureTab()` 打开时，右上角「关闭」不能用 `this.panel='none'` 了事，必须按打开方式判断并 `closeTab`。脚本页 `scriptPanel()` 的关闭（11413 行）仍有同类问题，本次未改（用户只反馈密码页），如后续反馈需同样处理。
- versionCode 1001100；release 编译 + 验签通过后归档。

---

## v2.72.1 离线翻译下载加固（2026-12-22）

- **现象**：用户真机反馈翻译语言包下载偶发失败，提示「全部镜像下载失败」，手动重试多次后能成功——说明链路本身可用，是网络抖动导致单次失败后直接把错误甩给用户。
- **加固**：`OfflineTranslationPack.downloadOneFile()` 新增 90s 超时（超时后 `task.remove()` 取消挂起任务，避免"既不 complete 也不 fail"永久卡住）；`download()` 每个分片改为最多 3 轮 × 2 镜像（6 次机会）自动重试，失败不再立即中断。断点续传（已校验分片跳过）、逐片 SHA256 校验、双镜像回退均保留。
- versionCode 1001099；release 编译 + 验签通过后归档。

---

## v2.72.0 前台不再弹出后台播放通知（2026-12-22）

- **现象**：更新到 v2.70/v2.71 后，每次打开浏览器都会弹出「正在运行音视频播放任务，删除通知后任务将停止」的系统通知。根因是长时任务 `startBackgroundRunning(AUDIO_PLAYBACK)` 在应用启动（前台）时就无条件申请，而系统规则是「申请成功即弹通知栏横幅」，且这条系统通知无法配置成静默。
- **不可行的做法（勿回退）**：长时任务文档建议"前台不想显示通知就推迟到 `onBackground`"，但官方 PC/2in1 文档明确："窗口由可见变为不可见（如点击最小化）时，系统**不会**驱动 UIAbility 进入后台状态"，"2in1 应用只在启动时进前台、退出时才进后台"。所以最小化看后台视频**不会**触发 onBackground，把申请放那里会导致后台播放失效。
- **最终方案**：EntryAbility 启动时只创建常驻 PLAY 的 AVSession，不申请长时任务；长时任务改由 `Index.syncBackgroundAudioTask()` 依据 ArkWeb `getMediaPlaybackState()===PLAYING` 的 600ms 轮询结果驱动——**有网页真正播放音视频时才申请，全部停止则取消**，`aboutToDisappear` 兜底取消。`bgAudioTaskApplying` 防异步重复申请。效果：打开浏览器不播放→不弹通知（用户主要场景）；播放视频/音乐→才申请（后台保活照常）；停止播放→通知撤销。
- **勿回退**：不要在启动/onWindowStageCreate 里调用 `startBackgroundRunning`；不要依赖 onBackground 申请长时任务（2in1 最小化不触发）。
- versionCode 1001098；release 编译与验签记录见下方归档说明。

---

## v2.71.2 网站权限只问一次 + 内置更新日志（2026-12-22）

- **网站权限只询问一次**：摄像头 / 麦克风 / MIDI / 传感器的授权决定从内存 Map 持久化到 preferences（`site_permissions`），启动时加载、用户选择后写盘；无痕窗口只在本次会话记住。设置 → 隐私与安全新增「站点权限」卡片，显示已记住条数并可确认后清除，清除后网站会重新询问。
- **内置更新日志页**：新增 `about:changelog` 功能页（`ChangelogData.ets` + `changelogPanel()`），文案按用户要求只写可感知的界面/功能变化，剔除实现手法、技术术语和不可感知项；工具栏原生菜单在「浏览器设置」与「关于」之间新增「更新日志」，设置 → 关于浏览器也加入口。
- versionCode 1001097；release 编译 BUILD SUCCESSFUL，`verify-app` / `verify-profile` 通过，bundleName 未变、apl=normal；双架构包 SHA256 一致：`6eef4008e4f765d7226f6c2802059476bc2ea66b445b2b41e982866cc2f02e9c`。
- 模拟器：`-U about:changelog` 冷启动已生成「更新日志」标签；页面内容截图验证因 PuraPily 占用模拟器而暂停，待其运行结束后继续。

---

## v2.71.1 校园网门户布局错乱根因修复（2026-12-22）

- **根因不是 viewport，也不是单个站点**：抓该页运行时 DOM 发现站点加载了 `mobile.js`（`loginuse_mobile`、`edit_body width:640px`、登录框 left:15px），而 Chrome 加载的是 `pc.js`（`loginuse_pc`、`edit_body width:1200px`、登录框 left:845px）。服务端模板两份都在，选择逻辑在页面脚本里。
- **两个前置条件导致选错模板**：
  1. Web 组件原来用 `src: tab.initUrl` 直接导航，页面早期脚本在 `setCustomUserAgent` 生效前读到引擎默认 UA；现在 `src` 留空，首次导航移到 `onControllerAttached` 里、`applyUserAgent()` 之后执行（`attachedNavTabs` 防重复），Referer 一并带上。
  2. 站点 `a40.js` 用 `window.orientation` 判断横竖屏：0/180 强制 `page.kind='mobile'` 并把 viewport 改成 `width=640px`，±90 才是 PC。桌面 Chrome 没有 `window.orientation`，ArkWeb 恒为 0。新增 `runJavaScriptOnDocumentStart()`（API15+）在文档开始就把桌面 UA 下的 `window.orientation` 置为 `undefined`，移动 UA 下保留原行为。
- UA 诊断增加 `screen.width/height`、`innerWidth/Height`、`devicePixelRatio`、`window.orientation`，便于复核。
- **模拟器实测**：桌面 UA 下页面侧 `window.orientation="undefined"`；校园网页面登录卡片回到右侧、白色半透明卡片 + 蓝色「登录」按钮完整可见，与 Chrome 参考图一致；控件树能定位到可点击的「登录」按钮。普通网页冷启动（百度）加载正常，未被 `src` 改动影响。
- release 编译 BUILD SUCCESSFUL；`verify-app` / `verify-profile` 通过；`bundleName` 不变；versionCode 1001096；双架构包 SHA256 一致：`4411b797222212fafdde9561557718c9aad8c3913d3e633d7639c8fde6fd0779`。

---

## v2.70.0 原生工具栏菜单 + 后台音频长时任务 + 校园网 viewport（2026-12-22）

- **工具栏菜单换成系统原生菜单**：右上角 ≡ 由自绘 Column + 假遮罩浮层改为 ArkUI `Menu()` + `MenuItem()`，由按钮 `.bindMenu(this.toolsMenu(), { placement: Placement.BottomRight })` 弹出，与标签右键菜单完全是同一套系统菜单接口；原生菜单作为独立弹窗，原生 Web 不再吃掉点击，自绘遮罩与 `.hitTestBehavior(Block)` 一并删除。全部原菜单项保留：新建标签/窗口/无痕窗口、密码、历史、下载、书签、脚本、清除数据、打印、查找、查看源代码、设置、关于、退出；「缩放」和「更多工具」改用 `MenuItem({ builder })` 实现真正的原生子菜单，快捷键走 `labelInfo` 显示在右侧，无需再点开折叠面板。
- **修复「更多工具」里三个会在起始页闪退的动作**：`showPageStats()` / `extractArticle()` / `toggleReaderMode()` / `ctxViewSource()` 原来用 `activeController()` 直接 `runJavaScript`，起始页/功能页的 controller 从未 attach，会同步抛 17100001（`.catch` 抓不到）使整个应用退出；改用 `findableController()` + `safeRunJs()`，无真实网页时给出「请先打开一个网页…」提示。
- **修复真机最小化后视频停止（问题7 根因）**：代码里已有 AVSession + `startBackgroundRunning(AUDIO_PLAYBACK)`，但 `module.json5` 的 EntryAbility 漏声明 `backgroundModes: ["audioPlayback"]`，真机日志报 `9800005 Continuous Task verification failed. The bgMode is invalid.`，长时任务从未申请成功。补上声明后模拟器日志出现 `OnContinuousTaskStart type=2` 与 `audio continuous task started`。权限 `ohos.permission.KEEP_BACKGROUND_RUNNING` 是 normal / system_grant，profile 无需改、apl 仍为 normal。
- **校园网登录页显示异常（问题1）针对性修复**：该门户 viewport meta 为 `width=640px, target-densitydpi=device-dpi`，在真机高 DPI / UA 含 Mobile 时会被 ArkWeb 解析成固定 640px 布局从而放大错位；Web 组件显式 `.metaViewport(this.settings.userAgentMode === 'mobile')`，桌面 UA 下强制忽略网页 viewport meta、按默认桌面布局渲染（与 Chrome 桌面一致），用户主动选 mobile UA 时保留移动端行为。模拟器直接打开该内网地址验证：页面完整正常渲染。
- 无注入 JS 改动；`bundleName` 不变；versionCode 1001094；双架构包 SHA256 一致。

---

## v2.69.1 原生菜单闪退兜底（2026-12-22）

- v2.69.0 首次把工具栏菜单换成原生 Menu 后，模拟器点「更多工具 → 页面字数统计」直接闪退；根因为起始页 controller 未 attach 时同步抛 17100001，属历史遗留缺陷被新菜单暴露。`showPageStats()` 等四个动作改用 `findableController()` + `safeRunJs()` 并给出明确提示，复测不再闪退。
- `bundleName` 不变；versionCode 1001093。

---

## v2.69.0 工具栏菜单原生化（2026-12-22）

- 工具栏 ≡ 从自绘浮层改为 ArkUI 原生 `Menu` + `MenuItem`，由 `bindMenu` 弹出；「缩放」「更多工具」改为原生子菜单，快捷键走 `labelInfo`。删除自绘遮罩与手搓样式。
- `bundleName` 不变；versionCode 1001092。

---

## v2.68.0 真机问题修复（2026-12-22）

- **修复播放视频后切标签仍是旧画面**：`paneZIndex()` 在非拆分态也用 `splitRole()` 判断，而 `splitRole()` 在非拆分态恒为 `''`，导致所有标签 zIndex 都是 1，切标签只靠 ForEach 绘制顺序；正在播放视频的后台标签因保活机制保持 Visible、绘制在活动标签之后就盖住它，表现是「点别的标签却还是新华网画面」。非拆分态改走 `tabZIndex()`（活动=100、后台=1），拆分态逻辑不变。
- **修复视频页误弹下载气泡 / 误报下载失败**：视频站点（如新华网）播放时对 `3g.xinhuanet.com` 等接口的资源请求被内核按 Content-Type 当成下载，触发 `onBeforeDownload` 弹气泡 + `onDownloadFailed` toast「下载失败」。新增 `isPageMediaRequest()` 识别 video/audio/image/text/json/xml/mpegurl 等 MIME 与 m3u8/mp4/ts/图片/静态资源扩展名，这类页面自动请求静默取消，不弹气泡不报失败；用户主动下载不受影响。
- **修复真机离线语言包下载失败（Code 2300023）**：旧实现用 `http.createHttp` + `ARRAY_BUFFER` 把 8MB 分片整块读进 JS 堆，多次 slice 复制写盘，真机内存叠加 ArkWeb/翻译引擎占用后报「Failed to write the received data to the disk or application」。改用系统 `request.downloadFile()` 直接流式落盘到沙箱临时文件，JS 侧不持有文件字节，内存占用恒定；仍逐片校验大小 + SHA256 后 rename，镜像回退逻辑不变。
- **标签栏 Chrome 式自动缩放 + 修复滚不到末尾**：原 `tabContentWidth()` 用 `tabs×(titleMax+50)+140` 估算，与实际 Row 宽度不符，导致滚到头仍有标签被挡。改为 `tabSlotWidth()` 按可见宽度等分（190→88vp 自动压缩），每个标签 Row 固定该宽度、标题宽度与内容宽度按同一公式计算，滚动步长同步；标签少时自然宽度、标签多时自动收窄同屏显示，超出才滚动且能滚到尽头。
- 问题1（校园网页面放大）、问题3（画中画按钮）、问题5（菜单样式）、问题7（最小化后台播放）按用户选择暂不处理/待真机抓 DOM 诊断。
- `bundleName` 不变；versionCode 1001091。

---

## v2.67.1 翻译页排版修复 + 冷启动首屏黑屏自愈（2026-12-21）

- **翻译设置页「离线翻译语言包」排版修复**：此前「英译中（en → zh）」状态行与「重新下载 / 删除」按钮行没有左右内边距，贴着卡片边框、与同卡片的说明文字和开关（均有 24vp 缩进）不齐、视觉上挤成一团。现两行加 `padding({ left: 24, right: 24 })` 对齐，按钮行加大行距并加一条分隔线隔开自动提示开关。
- **首次冷启动网页黑屏自愈**：反馈为「刚装完 / 首次启动后，从历史记录点开页面全黑，接着点其他网址也黑，关闭浏览器重开即恢复」。根因是 x86 ArkWeb 首次冷启动时渲染进程 / surface 尚未就绪，首个网页虽完成 DOM 加载（`onPageEnd` 触发）却合不出画面，且同一会话后续导航同样黑屏；进程重启后内核已热即正常。修复：本次进程第一个加载完成的前台真实网页，延迟 1.2s 自动 `refresh()` 一次（API23 `WebviewController` 无 `reload()`，用 `refresh()` 重载；此时内核已完成合成）即可恢复；用一次性实例字段保证每进程只做一次，起始页 / 功能页 / 错误页 / 后台标签不触发。
- **外部 URI 拉起内部页白屏修复**：以 `-U about:settings` 等从命令行/外部应用拉起时，`wantUrl` 原直接走 `navigateTo()` 把 `about:` 当普通网址交给 Web 组件导致白屏；现与地址栏一致，先用 `featureFromUrl()` 判断，内部页走 `openFeatureTab()` 分发。
- 无 JS 注入改动；`bundleName` 不变；versionCode 1001090。

---

## v2.67.0 设置页重组 + 密码管理器按钮整改（2026-12-21）

- **设置页左侧新增「翻译」栏目**：位于「标签与书签」与「下载内容」之间。原「常规」页里的「工具箱菜单（右上角 ≡）」条目删除；「离线翻译语言包」整块（下载/删除按钮、自动提示开关）移入新栏目，并在其中新增「默认翻译服务」下拉（Edge / GLM / MyMemory / 离线英译中，选中 GLM 显示 API Key 输入、选中离线显示语言包就绪状态），与右上角「文/A」气泡共用同一份 `translateProviderIndex`。翻译弹窗中「请先下载语言包」提示同步改指「设置 → 翻译」。
- **密码管理器已保存密码条目按钮整改**：删掉「填充」按钮；「查看、编辑、删除」三个按钮同一行依次排列、横向间距 8→16，各加圆角底色（查看/编辑蓝底 #EAF1FD、删除红底 #FDECEC）；密码明文从第二行「查看」移出，查看态切换并入首行的「查看/隐藏」按钮。手动「当前站点自动填充」入口保留。
- **CSV 导入按钮收窄**：「选择 CSV 文件并导入」不再占满整行，缩小高度 40→32、去掉全宽，放到「从 Chrome / Edge 导入」标题同一行右侧。
- 无 JS 注入改动；`bundleName` 不变；versionCode 1001089。

---

## v2.66.4 离线翻译漏翻修复（2026-12-21）

- **根因：语言检测误判，不是离线引擎翻不动**。Chrome/China Daily 首页上三句英文未翻译（`1 killed, 19 injured in Beirut clashes…` / `Local operations essential in overseas strategy` / `Tariffs serve no one's interests`），逐句复现确认 `detectLatinLanguage()` 把它们判成了 `it` / `it` / `es`：旧英文停用词表缺 `in`、`no`，而 `in` 在意大利语表、`no` 在西班牙语表里，整页翻译「只翻 en」过滤器把这三句整句跳过。
- **修复语言识别**：补全英文高频词 `in/on/of/to/no/one/will/can…`；非英语语种必须「得分 ≥ 0.20 且高出英语 ≥ 0.05」才采纳，英文作为默认语种。已验证三句均判回 `en`，真实法/德/西语句子仍能正确识别。
- **节点采集上限 260 → 1200**：长页面后半段此前直接不参与翻译。
- **局部失败隔离**：批量回退逐个翻译和超长节点翻译各自 try/catch，单处失败保留原文继续翻其余节点，不再拖垮整页。
- **划词翻译不再截断 450 字符**：改用 `translateFullText()` 自动分块。
- **离线引擎空译文保护**：引擎偶发返回空串时保留原文，避免回填脚本 `if(map[k])` 跳过导致看起来未翻译。
- `bundleName`、apl、签名配置未改；versionCode 1001088。

---

## v2.66.3 垂直标签按钮纵向布局 + 右键菜单修复（2026-12-21）

- **垂直标签顶部按钮改纵向布局**：原三个按钮（布局切换/新建/折叠）横排共 72vp，折叠态侧栏仅 44vp（内容区 36vp）必然溢出到网页区。改为竖排、每个按钮撑满侧栏宽度，彻底消除溢出。
- **按钮交互反馈补齐**：三个按钮加 hover 底色（Ui.BG_HOVER）、轻阴影、`bindPopup` 文字提示（切换为水平标签/新建标签页/折叠·展开标签栏）；图标统一改用 Ico 字体字形，替换掉裸文本 `+`。
- **修复普通态网页右键菜单丢失**：`onContextMenuShow` 里 `splitRole()===''` 就 `return false`，而 `splitRole()` 在非拆分态恒为空（设计如此），导致所有普通网页的空白处右键菜单与选中文本右键菜单被吞。改为非拆分时统一按 `'left'` 传入 `handleContextMenu`，拆分态逻辑不变。
- 真机验证：垂直标签展开/折叠两态按钮均不溢出；hover 有底色与文字提示；空白处右键菜单（返回/前进/重载/另存为/打印/翻译/查看源代码/检查）与选中文本右键菜单（复制/搜索/剪切/粘贴/全选等）均恢复。用户已确认可行。
- 交付 `追光浏览器-v2.66.3-arm64-signed.hap` / `追光浏览器-v2.66.3-x86_64-signed.hap`（versionCode 1001087，纯 ArkTS 双包字节一致，SHA256 `c2413747…76c5c`），release 编译 + verify-app/verify-profile 通过。

---

## v2.66.1 图标四角完整重做（2026-12-21）

- 旧图标用 `rounded_rect(radius=22%)` 把四角画成透明，导致启动器/某些容器里四角被裁切。
- 重写 `tools/gen_icon.py`：方形铺满、四角不透明、对角蓝色渐变（#2F6BFF→#1848CC）+ 白色地球经纬线 + 橙色导航点，4x 超采样 LANCZOS 缩放。全部 4 个槽位重生成，另导出 1024×1024 高清主图 `追光浏览器-图标-1024.png`。
- 真机验证：模拟器桌面 dock 图标四角铺满，系统自行加圆角遮罩，无裁切缺口。
- 交付 `追光浏览器-v2.66.1-icon-fullbleed-signed.hap`（versionCode 1001085），release 编译 + verify-app/verify-profile 通过。

---

## v2.66.0 ARM64 交付包（2026-12-21）

- 上架应用市场需要 x86 与 ARM 双架构包。工程为纯 ArkTS（HAP 内只有 `ets/modules.abc` 字节码，无 native `.so`），同一份字节码跨架构通用。
- 按官方方式给 entry 模块临时配置 `externalNativeOptions.abiFilters=["arm64-v8a"]` 重新 release 编译并验签；产物 SHA256 与 x86 包字节完全一致（622db293…080e54），证明纯 ArkTS 包本身即为双架构通用包。
- 归档 ARM 交付包 `追光浏览器-v2.66.0-omnibox-translate-arm64-signed.hap`，验签通过（bundleName `com.positive2007.browser`、apl=normal、type=release 均未变）；编译后已恢复原构建配置。
- 本次不启用模拟器（被其他工程占用），仅做 release 编译 + 验签。

## v2.66.0 地址栏翻译入口（2026-12-20）

- 按用户要求把「文/A」翻译按钮从右上角工具栏移入胶囊地址栏右端（缩放按钮与收藏星标之间），复用原有 `translatePopupVisible` 状态与翻译弹窗，不新建 Web/controller，也不改动页面导航逻辑。
- 按钮颜色、hover 底色与地址栏内放大镜 / 星标 / 二维码统一走 `Ui.TEXT_2` / `Ui.BG_HOVER`；弹窗打开时按钮保持高亮。
- 真机（MateBook Pro x86 模拟器，API 23）验证：地址栏按钮可正常展开翻译卡片；卡片打开时连续点击相邻缩放 / 星标 / 二维码按钮无崩溃、无异常日志；重新安装最终包后再次冒烟通过。

## v2.65.0 Gitee 语言包镜像（2026-12-20）

- 新增 Gitee 镜像 `https://gitee.com/Positive07/translations/raw/master/enzh-2026.1125.0/`，语言包下载改为逐文件多镜像回退：jsDelivr 优先，HTTP 失败 / 大小不符 / SHA256 不符时自动切换 Gitee；只有所有镜像都失败才报错。
- 仓库已推送 9 个模型/词库分片、manifest、SHA256SUMS 与 MPL-2.0 许可证，仓库设为公开后匿名 raw 可读。
- 真机验证：清掉已装语言包后重新下载，9 个文件从 Gitee 拉取全部通过 SHA256，设置页显示「已安装 · 47.6 MB」；随后用新下载的语言包离线翻译英文测试页成功（已翻译 2 处文本）。

## v2.64.0 语言过滤与自动提示（2026-12-20）

- **只翻译对应语言**：整页翻译前对每个文本节点做语言识别（中文 / 日文 / 韩文 / 俄文 / 阿拉伯文 / 希伯来文 / 希腊文 / 泰文 + 拉丁语高频词评分）。离线英译中只送到模型的 `en` 节点；在线服务显式指定源语言时同样只翻该语种，其他语言节点原样保留，结果提示「跳过 N 处其他语言」。划词翻译在离线模式下拒绝非英文选区并给出明确提示，避免把俄语 / 阿拉伯语喂进英中模型产生乱码。
- **检测到英文网页自动弹卡片**：页面加载完成后抽样正文（前 3000 字），无中文 / 日文 / 韩文 / 西里尔 / 阿拉伯文字且拉丁字母占比 ≥45% 时自动展开翻译气泡并 toast 提示；同一站点本次会话只提示一次，可在「设置 → 常规」关闭「检测到英文网页时提示翻译」。
- 真机（MateBook Pro x86 模拟器，API 23）验证：打开纯英文 README 页自动弹出翻译卡片；切到「离线英译中」翻译整页，页面英文段落正确回填中文，提示「已翻译 8 处文本 · 离线英译中（无需联网）」；中英日混合页不弹卡片。
- 修复本地语言包读取：沙箱文件读取由 `buf.slice(off)`（读到副本、原 buffer 全 0，导致 SentencePiece abort）改成固定 chunk 读入后 `view.set()`，词表字节头正确，模型加载稳定。
- release 编译 + 正式 profile 签名 + `verify-app` / `verify-profile` 通过，`bundleName` 与 apl 未变。

## v2.63.0 离线翻译（2026-12-20）

- 新增 Firefox 式**离线语言包**：设置 → 常规 →「离线翻译语言包」首次下载英译中模型（约 48 MB）到应用沙箱，逐片 SHA256 校验，之后永久保留、完全离线可用，不需要 API Key。语言包从 jsDelivr 的 npm 镜像直链拉取（GitHub / HuggingFace / Mozilla CDN 在当前网络不可达），支持断点续传与删除。
- 翻译弹窗服务新增「离线英译中（无需联网）」，复用原有整页文本采集 / 标记 / 回填链路，只把在线接口换成 ArkWeb 内的 Bergamot WASM 推理；隐藏引擎 Web + Blob Worker 实例化一次、模型常驻，多次翻译复用同一 service。
- 运行时（worker / WASM / 配置）随 HAP 分发，模型不内嵌：HAP 从 60 MB 降到约 12 MB。
- 真机（MateBook Pro x86 模拟器，API 23）验证：下载完成后翻译 example.com 显示「已翻译 6 处文本 · 离线英译中（无需联网）」，英文段落正确回填中文；卸载重装后语言包仍在沙箱、翻译继续可用。
- 已知边界：43 MB int8 模型对英译中可用，但页面混入俄语 / 阿拉伯语时质量明显下降，属于模型能力边界而非链路故障。

## v2.48.0 → v2.62.1 汇总更新日志（2026-12-20）

覆盖 v2.48.0 至 v2.62.1 全部版本。以下只列**最终保留**的改动；期间出现过又被撤销的实现（CNKI JSONP 强制格式化、UA 写死 140、favicon 锁定 Set、自绘 Path 五角星、工具栏菜单动画、拆分视图独立 Web 等）不列入。所有版本均 release 真编译、正式 profile 签名，`verify-app` / `verify-profile` 通过，`bundleName=com.positive2007.browser`、apl=normal 全程未变；v2.56.5 起在 MateBook Pro x86 模拟器（API 23）实机验证。

### 一、视频播放
- 修复 B 站等站点视频默认静音：显式关闭 ArkWeb 播放手势门槛（`mediaPlayGestureAccess(false)`），页面加载即有声播放，无需每个标签手动点喇叭；标签右键「静音标签」仍按标签独立控制。

### 二、UA 与站点兼容
- **UA 治本**：不再虚报内核版本。运行时读取真实默认 UA，只把 `(Phone; OpenHarmony 6.1)` 形态段替换为桌面 Windows 标识，Chrome/132 与 ArkWeb 版本如实保留。
- **UA 可配置**：设置页提供桌面 Chrome / Edge / Firefox / 移动设备 / 系统默认 / 自定义六种预设，切换即时推送到所有已挂载 Web（含拆分窗格）；站点因 UA 拒绝时无需发版即可自助切换。
- **UA 诊断**：一键采集引擎真实默认 UA、当前覆盖值、Web 实际生效 UA 与页面侧 `navigator` / `userAgentData`（含 Client Hints 高层熵），可整段复制。

### 三、起始页与视觉
- 起始页重做为「现代简洁」：克制墨色标题 + 浅副标，搜索框白底柔和阴影 / 24 圆角 / 去灰边；快捷方式改为品牌实色底 + 白色粗体首字的方形卡片，编辑浮层全屏遮罩 + 居中。
- 移除换背景 / 壁纸（必应图库、本地图片、铅笔入口、版权文字），起始页固定柔和纯色（无痕为深色）；首页快捷卡片上方去掉「常用网站」小标题。
- 图标字体 `kh-icons.ttf`：设置分类、工具菜单、窗口三键、书签栏 / 下载 / 历史 / 脚本等图标统一走 Ico 码点；配色统一 `UiToken`。主页按钮改为黑边空心房子；前进 / 后退 / 刷新按 Chrome 配色（可用黑、禁用灰），书签栏文件夹用金色区分。
- 顶栏标签行加高到 56vp；工具菜单移到组件树根层，贴工具栏下缘显示，不再被书签栏遮挡；透明遮罩 `HitTestMode.Block` 让点击外部可靠关闭浮层。
- 前进 / 后退 / 刷新状态统一 `refreshNavButtons()` 在多处刷新，避免长期置灰。

### 四、标签页与拆分视图
- 修复「标签标题 / favicon 停在 A」：ForEach key 由仅 `tab.id` 改为 `id+title+favicon` 复合键，标题或图标变化强制重建子组件；连续导航、书签连点均正确跟进。
- **拆分视图按 Chrome 逻辑重构**：
  - 拆分关系归属标签对（`splitWithId`），共用同一条标签栏；切到未拆过的第三个标签自动单窗格，切回拆过的标签恢复双窗格。
  - 点拆分按钮进入标签选择器，选已打开网页放入另一侧；支持左右 / 上下布局与反转。
  - 焦点侧机制：地址栏、前进 / 后退 / 刷新、右键菜单均作用于当前焦点侧；右键拆分按钮提供七项菜单（取消拆分 / 关闭左 / 右视图 / 上下布局 / 反转 / 在右侧打开链接 / 同步滚动）。
  - 选择 / 取消拆分不重载页面：复用已有 Web，仅改外层容器几何；修复右侧窗格右键菜单跑到左侧的坐标偏移问题。
- 最大化状态下标签栏支持鼠标拖拽排序，仅调整数组顺序、不重载页面；还原态仍用标题栏拖动窗口。
- 标签关闭按钮补 hover 圆形灰底反馈。

### 五、书签
- 收藏弹窗收窄为 340vp，名称 / 网址可直接编辑（保存前校验非空、网址变更清旧 favicon）；弹窗内可新建自定义名称文件夹并直接收藏。
- 书签栏空白处右键：新建文件夹 / 打开书签管理器。
- 书签管理器改为左右分栏：左侧文件夹树、右侧当前目录内容；条目右键菜单（修改 / 删除 / 剪切 / 复制 / 粘贴 / 无痕 / 拆分 / 新标签 / 新窗口 / 移到根目录），支持拖拽移动与排序；单击链接直接打开、双击文件夹展开；保留批量选择 / 全选 / 批量移到根目录 / 退出批量。
- 防「僵尸页」：点击只绑标题行，操作按钮为兄弟节点，避免父级吞掉点击 / 右键 / 拖拽。

### 六、密码管理器
- 新增密码编辑：按旧记录快照定位替换（避免改站点 / 账号残留两条），preferences + Asset Store 双写并返回真实落盘结果；面板内联编辑表单（站点 / 网址 / 账号 / 密码 + 显示密码 + 保存）。
- 修复「已保存密码显示 0 条」：启动即加载凭据；设置页计数由 `@Builder` 按值传参改为内联绑定 `@State` 直接读取。

### 七、历史与下载
- 历史页对齐 Chrome：搜索框、按日期 / 按网站分组、多选删除、时间列、每行 ⋯ 与右键菜单（新标签打开 / 拆分打开 / 复制链接 / 删除）。
- 下载卡片左右内边距对齐气泡；下载气泡数值实时刷新经模拟器连拍验证（字节 / 百分比 / 速度同步推进），`.exe` 等扩展名不被改写为 `.txt`。

### 验证
- 全部版本 release 真编译 0 error；`hap-sign-tool verify-app` / `verify-profile` 均通过，正式 release profile 签名（type=release）。
- v2.56.5 起在 MateBook Pro x86 模拟器（API 23）实机验证下载气泡真进度、视频有声播放、书签 / 历史 / 拆分交互；最终交付包 `追光浏览器-v2.62.1-bookmark-bar-context-signed.hap`。

---

## v2.52.0-refresh（2026-12-19）

### 一、砍掉换背景功能与接口
- 用户反馈：换背景功能没多少用处还一堆 bug（铅笔位置、壁纸预览看不见、本地图只显示一截、必应缩略图 404……）。整体删除：
  - 删除 `common/WallpaperStore.ets` 模块（必应图库拉取、缩略图/大图下载、本地图片复制、壁纸偏好全部移除）。
  - `Index.ets` 移除壁纸状态（wallpaper/bingImages/captionVisible/homeAreaW、homeAreaH）、`wallpaperPanel()` 面板、`applyXxxWallpaper()` 系列、`toggleCaptionVisible()`、aboutToAppear 里的壁纸恢复、起始页底层壁纸图 / 右下铅笔 / 版权文字、设置说明里的"可切换壁纸"字句、onAreaChange 定位。
- 起始页永久为柔和纯色背景（无痕为深色），不再有背景编辑入口。

### 二、起始页「现代简洁」重做
- 去掉刺眼的大号蓝色标题与灰色边框：品牌改为克制墨色标题 + 一行浅副标。
- 搜索框白底柔和阴影、24 圆角、去掉灰边；快捷方式由大号纯色圆圈改为白底圆角方形卡片 + 柔和阴影 + 站点色首字母；新增卡片改虚线描边。新增「常用网站」小标题。
- 保持功能不变：搜索跳转、快捷方式增删改、无痕深色配色。

### 三、UA 治本：不再虚报内核版本 + 修诊断误判
- 用户拍板方向：默认只去 Phone 形态标识、如实保留内核版本。
- 真机诊断（v2.51）实测 `getDefaultUserAgent()` = `Mozilla/5.0 (Phone; OpenHarmony 6.1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36 ArkWeb/6.1.0.35`，证实内核是 132、无需虚报 140。
- `BrowserModels.realDesktopUserAgent()`：运行时取真实 UA，只把 `(Phone; OpenHarmony 6.1)` 形态段换成 `(Windows NT 10.0; Win64; x64)`，Chrome/132 与 ArkWeb 标识如实保留。默认预设 desktop 走此函数，Edge 预设版本也改回 132。
- 修正诊断脚本两个 bug：① `getUserAgent()` 不能单独判断"是否生效"（SDK 注释都写错成 Gets the title），改显示 `getCustomUserAgent()`（setCustomUserAgent 写入值）+ `getUserAgent()` 对比；② 页面探针用 async IIFE 导致 runJavaScript 拿到 Promise 序列化成 `{...}`/`null`，改为同步 IIFE。
- 保留设置页 UA 预设/自定义（用户可自行选 Edge/Firefox/移动/系统默认），默认改为真实内核桌面形态。

产物：`追光浏览器-v2.52.0-refresh-signed.hap`（6,920,698 字节，versionCode 1001063）。release `BUILD SUCCESSFUL in 34 s 391 ms`、0 error；正式 release profile 签名，`verify-app`/`verify-profile` 通过（profile type=release、bundleName=com.positive2007.browser、apl=normal），无残留构建进程。

---

## v2.51.0-uadiag（2026-12-19，诊断版）

### 目的：为 UA 方案拍板采集真机事实，暂不改动任何 UA 行为
- 用户质疑："Chrome/Edge 不用调 UA，追光虚报 Chrome/140 是不是伪装高内核？有无其他风险？" 确认两点属实：① 去掉 `Mobile` 是合理的桌面形态伪装，业界通用；② 把版本写成 `140` 属于虚报内核版本，存在特性检测错配、Client Hints 矛盾、JS 指纹穿帮、写死版本终将过期四类风险。
- 决策：不擅自改 UA，先出诊断版在真机抓数据再定夺。
- 新增「UA 诊断」（工具菜单 → 更多工具 → UA 诊断，或设置 → 常规 → 浏览器标识 → UA 诊断）：一键采集并展示四段信息，可整段复制——
  1. 引擎真实默认 UA（`webview.WebviewController.getDefaultUserAgent()`，API 14+，未覆盖前的真实内核版本与平台标识）；
  2. 当前设置模式 + 解析出的覆盖 UA；
  3. 当前 Web 实际生效 UA（`controller.getUserAgent()`，API 23+）；
  4. 页面侧 `navigator.userAgent` / `platform` / `appVersion` / `vendor` / `webdriver` / `language`，以及 `navigator.userAgentData` 的 `brands` / `mobile` / `platform` 与 `getHighEntropyValues()` 高层熵（`fullVersionList` / `platformVersion` / `architecture` / `bitness` / `model`）。
- 注入探针为单段 async IIFE 且结尾带分号，已过 `node --check`。当前页非网页（起始页/功能页）时只展示前 3 段并提示打开网页后再诊断。
- 本版 UA 行为与 v2.50 完全一致，未做任何伪装策略改动。
- 产物：`追光浏览器-v2.51.0-uadiag-signed.hap`（6,955,672 字节，versionCode 1001062）。release `BUILD SUCCESSFUL in 22 s 522 ms`、0 error；`hap-sign-tool verify-app/verify-profile` 通过，type=release、bundleName 不变、apl=normal，无残留构建进程。

---

## v2.50.0-ua-config（2026-12-19）

### 网易无图：从"写死版本"改为"治本可配置"
- 根因复盘（这次查实，推翻 v2.49 "强制改 UA"的治标说法）：问题**不在网易，在追光把桌面 UA 写死成 `Chrome/131.0.0.0`**。网易 CDN（`static.ws.126.net`）恰好只拒绝这一个版本——curl 实测 114/120/126/130/133/136/140 全 200，唯独 131 连续 3 次 403，且与 Referer 无关。Edge/Chrome 用各自真实较新版本，不会是 131，所以只有追光中招。
- 排除项（用真实规则文件忠实模拟，非猜测）：uBlock 对网易首页 574 个子资源仅拦 3 个广告脚本（googlesyndication / mediav），关键 CSS 未命中；CNKI 首页 252 个资源 0 命中。
- **治本做法**：UA 不再写死单一版本，改为设置页可配置——「常规 → 浏览器标识（UA）」提供桌面 Chrome / 桌面 Edge / 桌面 Firefox / 移动设备 / 系统默认 / 自定义 六种，默认用实测安全的 Chrome/140。任何站点再因 UA 版本拒绝加载时，用户可自助切换预设或填自定义 UA，改动即时推送到所有已挂载 Web（主标签 + 拆分视图），无需等发版。
- 撤销 v2.49 针对 CNKI 的 JSONP 强制格式化注入：Edge 打开同一登出 URL 也显示原始 JSONP（仅顶部按钮文案为"优质打印"），确认是站点返回内容的兼容性表现而非浏览器缺陷，按用户要求不再干预。

### CNKI 登出页 / 检索入口说明
- 检索入口 token 链接实测返回 `200 Content-Length: 0`（Cloudflare），需带 `Referer: https://2.shutong2.com/` 才种下 token cookie 并返回"进入"页；JWT 有效期 1 小时且绑定签发时 UA（Chrome/131）。"第一次能打开、后面不行"属该站点 token 时效/Referer 机制，非浏览器缺陷，不在本版修改范围。

产物：`追光浏览器-v2.50.0-ua-config-signed.hap`（6,944,802 字节，versionCode 1001061）。release 真编译 `BUILD SUCCESSFUL in 23 s 204 ms`，0 error（仅既有 deprecation 警告）；正式 release profile 签名（非 debug），`verify-app` / `verify-profile` 通过，profile `type=release`、bundleName `com.positive2007.browser`、apl=normal。

---

## v2.49.0-sitefix（2026-12-19）

### 三个站点/状态 bug
1. **网易首页无图无样式**（真机图二）：根因是桌面 UA 写死 `Chrome/131.0.0.0`，而网易 CDN（`static.ws.126.net`）恰好只对这个版本返回 403，其余版本（114/120/126/130/133/136/140）实测均 200。CSS/JS/图片全被 403 → 页面退化成纯文本裸链接。改 UA 为 `Chrome/140.0.0.0`。已排除 uBlock 规则误伤（574 个子资源 URL 与 hosts.txt/net.txt 交叉检查仅命中 1 条 Google 广告脚本）。
2. **CNKI 退出接口显示一大坨 JSONP 原文**（真机图一，`login.cnki.net/.../Logout?p=2`）：接口 `Content-Type: application/json`，但正文是 `(({"IsSuccess":true,"Msg":"退出成功",...}))` 这种 JSONP 包装，内核 JSON 查看器无法解析成树，直接全选显示原文。新增 `formatJsonpDocument()`：onPageEnd 检测纯 JSONP 文档（`^\(+({...})\)+$`），JSON.parse 后格式化成可读 `<pre>`，顶部显示站点 Msg。（说明：这是站点接口自身返回、且 `TurnToUrl:null`，浏览器不能代替站点做退出跳转，本修复只改善可读性。）
3. **新标签先开 A 再点 B，图标仍是 A 的**：两处根因——① favicon 落盘是异步的，await 期间标签已导航到 B，回调仍把 A 图标写回；② `onFaviconReceived` 闭包捕获的是创建 Web 时的旧 `tab` 对象，`tab.url` 一直是旧网址。修复：回调实时从 `tabs` 数组取当前 url；写入前复核当前 host 与回调 host 一致；跨域导航时先清空旧 favicon（整体替换 TabItem 才重绘）。注入脚本已 `node --check` 通过。

### 起始页背景相关
- 默认空白背景保持（首次安装/无偏好记录均为 blank，不自动拉必应）。
- **铅笔图标跑到左上角**：ArkUI `position({x,y})` 不接受 `calc(100% - 56px)`，解析失败落到 0,0。改为 `onAreaChange` 实测起始页宽高后用数值定位；同一处修正壁纸面板与版权文字的同类 `calc()` 问题。
- **必应图库选框内看不见图片**：Bing 已下线 `_480x270.jpg`（实测稳定 404），改用实测可用的 `_800x480.jpg`；并把缩略图先下载到沙箱再交给 Image（避免网络直显失败），下载失败显示占位图标，不再盲点。
- **本地图片背景只显示上面一截**：Stack 默认 Center + 图片 `position(0,0)` 脱离布局流导致只渲染内容高度。改为 `Stack({alignContent: TopStart})` 且图片不用 position，按 100%×100% + Cover 铺满。

产物：`追光浏览器-v2.49.0-sitefix-signed.hap`（6,947,566 字节，versionCode 1001060）。release `BUILD SUCCESSFUL in 16 s 633 ms`，0 error（仅既有 deprecation 警告）；正式 release profile 签名（非 debug），`verify-app`/`verify-profile` 通过，profile `type=release`、bundleName `com.positive2007.browser`、apl=normal，无残留构建进程。

---

## v2.48.0-autoplay（2026-12-18）

### 修复：B 站视频每个标签页默认静音，需手动恢复声音
- 根因：ArkWeb `Web` 组件 `mediaPlayGestureAccess` 默认为 `true`——**有声视频必须有用户手势才能自动播放**；静音视频不受该开关管控。B 站等站点页面加载时调用 `video.play()` 被内核拦截后，播放器会自动降级为 `video.muted=true` 静音起播，于是每个标签页都要手动点喇叭恢复。并非标签右键「静音标签」状态被误设（代码里只有主动点击静音才写 `muted`）。
- 改法：主 Web 与拆分视图 Web 均显式加 `.mediaPlayGestureAccess(false)`，交还桌面浏览器的有声自动播放体验。SDK 23 的 `web.d.ts` 标注该属性 API 9+ 支持，默认 `true`。
- 保留：标签右键「静音/取消静音」仍按标签独立控制；网页自身的静音按钮不受影响。若某站点自己记住了静音偏好（存于站点 localStorage/Cookie），仍需在网页里关闭一次，浏览器不替用户覆盖站点偏好。

产物：`追光浏览器-v2.48.0-autoplay-signed.hap`（6,936,630 字节，versionCode 1001059）。release `BUILD SUCCESSFUL in 16 s 794 ms`，0 error（仅既有 deprecation 警告）；正式 release profile 签名（非 debug），`verify-app` / `verify-profile` 通过，profile `type=release`、bundleName `com.positive2007.browser`、apl=normal，无残留构建进程。

---

## v2.47.0-prefetch（2026-12-18）

### 预加载 API（降低首屏等待）
- `WebviewController.initializeWebEngine()`：在 `aboutToAppear` 最开头、首个 Web 组件创建前调用，消除首次开网页的内核冷启动（静态 API，UI 线程，晚了无效）。
- `WebviewController.prepareForPageLoad(url, true, 2)`：地址栏联想出真实网址时预解析 DNS + 预连接；按 URL + 1.5s 去重节流，避免每键入一个字符都发请求。
- `controller.prefetchPage(url)`：鼠标悬停联想项时预取页面资源（不执行 JS、不渲染），5s 内同一 URL 只预取一次；起始页/功能页无 attach controller 时静默跳过。
- 未做 `precompileJavaScript`：追光的注入脚本是按页面动态生成的字符串（凭据/规则每次不同），不是通过 URL 加载的独立 JS 文件，生成 code cache 无命中场景，收益为零反而增加开销。

### 修复：多账号选择器常驻遮挡网页
- 根因：`buildFillJs` 注入末尾直接调 `window.__khPickerTry()` 立即弹出，且 MutationObserver 的 tick 每次强制 `box.style.display="block"`，浮层永远挂在页面上挡住内容。
- 改法：浮层改为只创建一次、默认 `display:none`；给账号框/密码框绑定 click（只绑一次，`data-kh-picker-bound` 标记），点击才 `openPicker(anchor)` 锚定弹出；document 捕获阶段监听点击，点到浮层外或其它元素即 `closePicker()`；选中某套后关闭。MutationObserver 现在只补绑新出现的输入框、不再强制显示。手动填充 toast 文案同步改为「点按账号或密码框可切换账号」。
- 注入 JS 已用 `node --check` 校验拼接结果语法。

产物：`追光浏览器-v2.47.0-prefetch-signed.hap`（6,936,709 字节，versionCode 1001058）。release `BUILD SUCCESSFUL in 21 s 721 ms`，0 error（仅既有 deprecation 警告）；正式 release profile 签名（非 debug），`verify-app` / `verify-profile` 通过，bundleName 不变，apl=normal。

---

## v2.46.0-precise-media（2026-12-18）

真机反馈两项：① v2.44 的「全标签 Visible」保播放方案有效但导致多标签并发渲染卡顿；② 悬停预览图只放大页面左上角局部、不展现全貌。本版修复：

- **精准保活**（解决卡顿，保留保播放）：`tabVisibility()` 改为「当前标签 + 真正在播媒体的后台标签 = Visible，其余后台标签 = Hidden，退休标签 = None」。播放状态用 ArkWeb 内核原生 `getMediaPlaybackState()`（API12+，`webview.MediaPlaybackState.PLAYING`）每 600ms 轮询，不依赖 JS 注入。`activateTab()` 在切换前先采一次状态——此刻旧标签仍 Visible、内核状态真实，避免隐藏后 onInactive 挂起媒体被误判为「没在播」而停播。数组内容变化才整体替换 `@State mediaPlayingIds`，避免高频重绘。这样开 7 个标签只有 1 个播视频时，并发渲染从 7 路降到 2 路。
- **预览图全貌**：`webPageSnapshot()` 的 `SnapshotInfo.size` 传纯数字时单位是 vp，内核会按 280×180vp 重新渲染一个小视口，所以只截到左上角局部。改用百分比 `{width:'100%',height:'100%'}` 按当前完整视口渲染，卡片 Image 由 `ImageFit.Cover` 改 `Contain` 等比显示全貌、不裁切。
- **移除 v2.45 诊断代码**：网页 PiP 真机实测不可用（pipEnabled=false / requestPiP=undefined / src=blob），诊断浮层与 toast 回读已删除。

产物：`追光浏览器-v2.46.0-precise-media-signed.hap`（6,939,653 字节，versionCode 1001057）。release 真编译 `BUILD SUCCESSFUL in 15 s 26 ms`（0 error，仅既有 deprecation 警告），正式 release profile 签名（非 debug，验签 `type: release`），`verify-app` / `verify-profile` 均通过，bundleName `com.positive2007.browser`，apl=normal，无残留构建进程。

待真机验证：精准保活是否既消除卡顿、又保持「切标签后正在播的视频继续播」（关键在内核 `getMediaPlaybackState()` 在开鸿 ArkWeb 是否如实返回 PLAYING）；`webPageSnapshot` 用 `100%` 视口后预览图是否展现整页全貌。

---

## v2.45.0-pip-diag（2026-12-18，诊断版，正式版会移除）

产物：`追光浏览器-v2.45.0-pip-diag-signed.hap`（6,938,543 字节，versionCode 1001056）。release 真编译 `BUILD SUCCESSFUL in 17 s 579 ms`（0 error，仅既有 deprecation 警告），正式 release profile 签名（非 debug，验签 `type: release`），`verify-app` / `verify-profile` 均通过，bundleName `com.positive2007.browser`，apl=normal。

**目的**：验证开鸿 ArkWeb 是否实现网页原生画中画 API（`document.pictureInPictureEnabled` / `HTMLMediaElement.prototype.requestPictureInPicture`）。这决定"切标签后视频继续播放"能否用零成本的网页 PiP 实现——若内核支持，`requestPictureInPicture()` 产生的浮窗独立于标签，切标签天然不中断，无需 AVPlayer + 系统 PiPWindow 那套高成本方案。

**做法**：
- `browserHooksScript()` 末尾新增诊断 IIFE：检测到任意页面时把 `pictureInPictureEnabled`、`typeof requestPictureInPicture`、`typeof exitPictureInPicture`、video 数量、首个视频 src 协议、`pictureInPictureElement` 写入 `window.__khPipDiag`，并在页面右上角画一个绿色（支持）/红色（不支持）浮层，真机打开视频站即可截图为证。
- 非 document-start 阶段延迟 4s 通过 `runJavaScript` 回读诊断结果，原生 toast 显示 `DIAG PiP ON/OFF ...`。
- 已有 PiP 注入脚本（2810 行）用 `document.pictureInPictureEnabled` 作开关——若实测为 false，按钮永不注入，这就是画中画"从没生效"的根因。
- 诊断脚本拼接后用 `node --check` 校验通过（ArkTS 编译不校验注入 JS 语法）。

**真机判读**：打开 B 站/任意视频站播一个视频 → 看右上角浮层。`pipEnabled=true` 且 `requestPiP=function` 表示可走网页 PiP；任一为 false/undefined 则网页 PiP 不可用，需转评估 AVPlayer + 系统 PiPWindow（源提取对 MSE/blob 站点仍无解）。

---

## v2.44.0-media-preview（2026-12-18）

产物：`追光浏览器-v2.44.0-media-preview-signed.hap`（6,933,142 字节，versionCode 1001055）；release 真编译 `BUILD SUCCESSFUL in 31 s 551 ms`（0 error，仅既有 deprecation 警告），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl=normal，无残留构建进程。

### 1. 切换标签后视频继续播放（重写，旧 Hidden 方案作废）
- **Chromium158 参考结论**：该 HAP 是原生 C++ Chromium 内核（`chromium-ohos` 编译的 .so），每个标签是内核级 tab，切标签只是替换 XComponent surface，媒体天然不中断；`web_engine` 里没有 ArkTS 层的"切标签保播放"代码（MediaAdapter 只做相机预览 surface）。纯 ArkWeb 应用没有同款内核机制，**无法照搬**。
- **真因**：旧 `tabVisibility()` 对后台标签返回 `Visibility.Hidden`。ArkWeb 收到 Hidden 会向内核发 onInactive / `visibilitychange(hidden)`，媒体管线被挂起——`AVSession` + `AUDIO_PLAYBACK` 长时任务只保后台进程、救不了被 onInactive 的 Web 媒体，这正是此前"仍未实现"的根因。
- **改法**：所有未关闭的网页标签一律 `Visibility.Visible`（媒体永不挂起）；"只显示当前标签"改由 Stack 内 `zIndex()` 实现——活动标签 zIndex=100 盖上层，其余 zIndex=1 仍在树里被遮住；已关闭的退休标签才 `Visibility.None` 从树移除并停播。

### 2. 标签悬停预览卡片（错位 + 无图，重写）
- **错位真因**：卡片 `.position()` 写死 `{x:14, y:47}`——那是第一个标签的坐标，指向任何标签都落在第一个下面。
- **无图真因**：旧卡片只有标题/图标/网址，从未生成网页预览图。
- **改法**：每个标签 `onAreaChange` 采 `globalPosition` 到 `tabAreaRects`；悬停 350ms 后按该标签真实 x/y 定位（水平模式 x 收敛到窗口内，垂直模式落在竖条右侧）。用 `webPageSnapshot()`（API12+，`SnapshotInfo.size` 280x180）抓渲染进程真实静态图像显示在卡片顶部；起始页/功能页/未就绪用图标占位。异步快照带序号防抖，切标签后旧图 `release()` 作废。`webPageSnapshot` 对视频区只给占位图是 SDK 明示的内核限制。

---

## v2.43.0-adapters（2026-12-18）

产物：`追光浏览器-v2.43.0-adapters-signed.hap`（6,930,103 字节，versionCode 1001054）；release 真编译 `BUILD SUCCESSFUL in 26 s 762 ms`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl=normal，无残留构建进程。

借鉴 Chromium 158 桌面 HAP（`nimmi114514/chromium-desktop-ohos`）的 ArkTS 系统适配层思路，只搬系统能力写法与交互设计，**不搬 C++ 内核 / FIDO2 / DRM / HMS 专有能力**。

- **下载进度"真真假假"根因修复**：旧 `updateActiveDownload()` 在总大小未知时用 `received/1024/128 % 96` 编造百分比，导致进度在 0% 与假值之间乱跳；同时轮询读的是 `onBeforeDownload` 阶段的旧 item 快照。现在：
  - 总大小未知一律 `percent=-1`，UI 显示「大小未知 + 已接收字节」，绝不编造数字；
  - 百分比只取内核真值或 `received/total` 真算，单调不倒退；
  - `onDownloadUpdated` 每次把最新 item 覆盖进 map，轮询只读最新快照；
  - 暂停状态取自 `WebDownloadItem.getState() === PAUSED`。
- **下载卡片三件套**：气泡与下载页共用同一个 `activeDownloadCard`，内嵌「暂停/继续」「取消」按钮；取消时 `item.cancel()` + 删除半成品 + 抑制随后的 `onDownloadFailed` 误报；进度条与字节数在同一框内动态刷新。
- **FilePickerAdapter 借鉴**：保存窗改用默认模式 + `defaultFilePathUri='file://docs/Download'` + 显式 `fileSuffixChoices`。SDK 明确规定 `pickerMode=DOWNLOAD` 时 `newFileNames/fileSuffixChoices` 全部失效，这正是 `.user.js` 被改写成 `.txt` 的根因；不支持默认目录的设备自动回退下载目录模式。
- **ExternalProtocolAdapter 借鉴**：`mailto:` / `tel:` / 自定义 scheme 不再塞给 WebView 白屏，用 `Want('ohos.want.action.viewData')` 交系统；失败时按上游做法解析 `#want;...;S.market_referrer=store://...;end` 跳应用市场，再失败才提示无可用应用。地址栏输入与 `onLoadIntercept` 两个入口都接入。
- **DragDropAdapter 借鉴（可落地部分）**：Web 区 `allowDrop(FILE_URI/FILE)` + `onDrop`，从 UDMF 取文件 URI 后新标签打开。ArkWeb 没有上游那种 C++→ArkUI 拖放桥接，网页内容拖到桌面这一半做不了。
- **AppWindowAdapter 借鉴**：新窗口带 `StartOptions`，相对当前窗口错开 32vp，不再完全重叠。全屏链序与拖动策略未改动（已有 `ENTER_IMMERSIVE_DISABLE_TITLE_AND_DOCK_HOVER`，避免破坏已验证链序）。
- 能力边界：保存窗仍需下载完成后才弹（ArkWeb `onBeforeDownload` 同步限制）；拖入文件只能新标签打开，无法塞进网页 `<input type=file>`；密码库二次验证按用户决定不做。

---

## v2.42.0-ghaccel（2026-12-18）

产物：`追光浏览器-v2.42.0-ghaccel-signed.hap`（6,926,589 字节，versionCode 1001053）；release 真编译 `BUILD SUCCESSFUL in 12 s 527 ms`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal，无残留构建进程。

- **新增内置「GitHub 加速」组件**（源自对 FastGithub 的移植评估，规划落地）：FastGithub 本体是 .NET 7 + dnscrypt-proxy + WinDivert + 自签 CA MITM，HAP 沙箱搬不动也不必搬；本版重写其核心价值为纯 ArkTS 组件 `common/GitHubAccelerator.ets`：
  - 本地 HTTP/CONNECT 代理监听 `127.0.0.1:38457`（`@ohos.net.socket` TCPSocketServer），处理 `CONNECT host:443` 与普通 http 请求，双向字节转发。
  - GitHub 域名 DoH 纯净解析（阿里 `dns.alidns.com` / 腾讯 `doh.pub` 双源）+ 内置候选 IP 兜底 + 并发 TCP 测速选最快 IP + 5/3 分钟缓存。
  - **CONNECT 隧道透传 TLS，不做 MITM/自签 CA**，证书校验照常由 ArkWeb 完成；非白名单域名在代理内退化为系统 DNS 直连。
  - 与浏览器集成：`webview.ProxyController.applyProxyOverride`（API 15+）+ `insertProxyRule` 指向本地代理 + `insertBypassRule`(GitHub 域名) + `enableReverseBypass(true)`——**只有 GitHub 域名走代理，其他流量直连**（合规：只优化 GitHub，不做全局翻墙）。关闭时 `removeProxyOverride` + 停代理。
  - 设置 →「性能与行为」新增「GitHub 加速」开关（持久化到 settings.githubAccelerate），启动时按设置自动启用，面板显示运行状态与连接统计。
- **能力边界（实机待验证）**：仅浏览器内生效，系统 git/其他 App 不受影响；SSH(22)/git(9418) 协议不走 HTTP 代理；最大不确定性是 `applyProxyOverride` 在 KaihongOS 真机 ArkWeb 是否被完整实现（SDK 声明为 API 15+，需真机实测）。
- 遵循 ArkTS 硬约束：禁用 `new URL()`（改手写 authority 解析）、禁 any/unknown（DoH JSON 解析用显式 `Object[]`）、`http.createHttp()`、Import `BusinessError`。

---

## v2.41.1-multiacct-dlring（2026-12-18）

产物：`追光浏览器-v2.41.1-multiacct-dlring-signed.hap`（6,899,477 字节，versionCode 1001052）；release 真编译 `BUILD SUCCESSFUL in 12 s 871 ms`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

- **同域名多账号可选**：根因是 `preparePageForms` 只取 `creds[0]` 且填完打 `data-kh-filled` 锁死。现在 `buildFillJs(creds[], forceInitial)` 接收全部凭据，网页内渲染账号选择浮层（绝对定位、高 zIndex、每行自绘底色、跟随账号框定位），点选某套即用该套账号+密码强制重填；分步登录由 MutationObserver tick 调 `__khPickerTry` 重新定位。手动填充入口同样弹选择列表。注入脚本已 `node --check`。
- **下载进度真正动起来**：根因是 `onDownloadUpdated` 在部分环境极稀疏/不触发，且无轮询、发起时不弹气泡。现在下载发起即自动弹气泡并启动 350ms 轮询直读 `WebDownloadItem` 实时进度（force 跳过节流）；`getPercentComplete` 恒 -1 时用 received/total 推算、仍未知按已收字节粗估保证环会动；完成/失败自动收气泡并停轮询。
- **圆环进度**：工具栏下载图标由「下方横线」改为 `ProgressType.Ring` 圆环包围图标（Edge 样式）。
- ArkTS：新增顶层 `interface CredentialPair` 替代内联 `{u:string;p:string}`（否则报 10605040/10605038）。

## v2.41.0-dlprogress（2026-12-18）

产物：`追光浏览器-v2.41.0-dlprogress-signed.hap`（6,903,046 字节，versionCode 1001051）；release 真编译 `BUILD SUCCESSFUL in 19 s 677 ms`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

- **下载实时进度（Edge 式）**：接入 ArkWeb 原生 `WebDownloadDelegate.onDownloadUpdated`（API 11+），用 `getPercentComplete/getReceivedBytes/getTotalBytes/getCurrentSpeed` 驱动。
  - 工具栏下载图标在有活动时变蓝并挂底部进度条；点击弹出 Edge 式下载气泡（进度条+百分比+字节数+速度），点外部关闭。
  - 下载管理页顶部新增「正在下载」实时区，完成后自动移入历史列表。
  - 活跃下载是内存态 `ActiveDownload[]`，`@State` 数组整体替换触发重绘；进度回调 100ms 或跨 1% 才更新，避免高频重绘。
  - 注意：保存窗仍在 `onDownloadFinish` 后弹出（`onBeforeDownload` 是同步回调，SDK 不支持 await 文件选择器）——这次解决的是"让用户明确知道在下载"的进度反馈，不是把保存窗提前。
- **下载文件名修复**：服务器把 `.user.js` 标成 `text/plain` 时 ArkWeb 建议名会变 `.txt`；现在 URL 末段有明确扩展名时以 URL 为准。中文文件名不再被 sanitize 成下划线。保存 toast 改用 picker 实际返回的文件名（用户改过后不再提示旧名）。

## v2.40.1-livefill（2026-12-18）

产物：`追光浏览器-v2.40.1-livefill-signed.hap`（6,880,439 字节）；release 真编译 `BUILD SUCCESSFUL in 15 s 546 ms`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。改后的 fill 脚本与四段完整拼接均用 node --check 校验通过；账号框语义正则实测（loginfmt 命中、passwd/q 不误判）。

- **修复：Bing / Microsoft 登录分步框填不上密码（login.live.com）**。用户澄清：登录全程在 `login.live.com` 完成、密码也按该 origin 保存，`queryByOrigin` 精确匹配本就能命中——v2.40.0 加的「cn.bing.com→login.live.com 凭据链」用不上（保留作兜底无害）。真正根因是**注入时机**：旧 `buildPageFormScript` 只在 onPageEnd 后固定重试 4 次（400/1400/3000/6000ms，共 6 秒），而 login.live.com 是第一步填账号、点「下一步」后密码框才动态插入，那一刻 6 秒窗口早关闭，没人再调填充。`buildFillJs` 改为账号框/密码框各自独立判定（谁出现填谁，不再要求密码框必须存在），微软账号框 name=`loginfmt` 加入语义正则；填过的元素打 `data-kh-filled` 标记保证幂等；`buildPageFormScript` 把固定重试换成**页面内常驻 MutationObserver**（监听 childList + style/class/type 属性变化，同页面只注册一个），密码框何时插入何时填，覆盖分步登录完整生命周期。保留前 3 次短重试兜底首屏渲染。

## v2.40.0-linkreferer-pwd-bing（2026-12-18）

产物：`追光浏览器-v2.40.0-linkreferer-pwd-bing-signed.hap`（6,880,595 字节）；release 真编译 `BUILD SUCCESSFUL in 13 s 301 ms`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。改了注入脚本，已用 node --check 校验 browser/fill/watcher/form 四段拼接结果全部通过；登录白名单正则单独实测（passport/login/sh315 命中、q=login 不误伤）。

- **修复：sh315.com 登录报 Referer Error + 百度登录跳 passport（同一根因）**。根因是 v2.32 引入的「所有 `<a>` 点击在捕获阶段 preventDefault+stopPropagation → openInTab 新标签 src 加载」：掐断了站点自己的 JS（百度登录弹层失效），且新 Web src 首次加载不带来源头，丢 Referer。这版把全局劫持改为对齐 Chrome/Edge：只接管网页明确写了 `target="_blank"` 的链接（新标签用 `loadUrl(url,[{headerKey:'Referer',headerValue:来源URL}])` 补 Referer，SDK 确认 loadUrl 第二参数支持 WebHeader）；普通链接完全交还内核原生导航（Referer 自动带、页面 JS 不打断）。登录/SSO/验证码类 URL（passport/login/signin/sso/auth/oauth/account/security/verify/captcha 及 live.com 等）即使带 target=_blank 也不接管。ScriptBridge.openInTab 增加可选 referer 参数，TabItem 加 referer 字段，addTab 传递。
- **修复：导入密码提示 N 条但面板 0 条、不可查看**。根因 `PasswordVault.save()` 里 `writeFallback()` 的 preferences 写入 try/catch 静默吞异常返回 void，Asset Store 写入失败也只 warn，最后**无条件 return true**——导入 toast 用返回值累加，于是「提示成功 N 条」但两个存储都没落盘，刷新后 listAll 读到空。改为 `writeFallback()` 返回 boolean，`save()` 以 `prefOk || assetOk` 作为真实结果返回，导入 toast 显示真实成功数。同时密码面板每条增加「查看/隐藏」明文切换（@State revealedPwdKey），ForEach key 带上 pwdReloadKey 强制刷新。整条密码链路是纯 ArkTS（preferences + Asset Store），与 JS 注入无关。
- **修复：cn.bing.com 分步登录填不上密码**。根因有两层：(1) `buildFillJs` 原来 `if(!p)return 0` 要求必须先有可见密码框，bing 第一步只有账号框直接放弃；(2) 第二步跳 `login.live.com`，`queryByOrigin` 按当前域名查不到 cn.bing.com 存的凭据。改法：无密码框时也填「严格语义账号框」（autocomplete=username/email、name/id/placeholder 含 user/login/account/email/passport/账号等，搜索框 name=q 不会命中）；新增标签页级凭据链 `tabFillOrigin`，在登录类域名查不到时回退到同一标签导航链上一次填充用的凭据 origin（cn.bing.com→login.live.com），关闭标签时清理。
- 明确回答用户质疑：不强制新标签完全能实现主流体验——Chrome/Edge 本身就是「普通链接当前标签、仅 target=_blank 新标签」，之前是我用 JS 全局劫持走歪了，不是平台限制，也不是必须靠 JS 注入。

## v2.39.2-findfix-bgplay-pwd（2026-12-17）

产物：`KaihongBrowser-v2.39.2-findfix-bgplay-pwd-signed.hap`（6,875,858 字节）；release 真编译 `BUILD SUCCESSFUL`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。未改网页注入脚本（只在 ArkTS 层改密码查询与版本号读取），跳过 node --check。

- **修复：点右上角查找按钮闪退**。根因是 openFindBar/doFind/findNext 直接对 `activeController()` 调 `runJavaScript`，当当前是起始页/功能页时 controller 从未 attach 到 Web 组件，同步抛 17100001，`.catch()` 抓不住同步异常直接崩溃。新增 `findableController()`（排除 home/feature 标签，起始页提示"先打开网页"）+ `safeRunJs()`（同步 try 包住 runJavaScript，异步 catch 包住脚本错误），四个查找入口全部走安全通道。
- **修复：关于页版本号不跟进**。原来硬编码 `2.37.0`。改为 `@State appVersion` 默认值 2.39.2，aboutToAppear 里用 `bundleManager.getBundleInfoForSelfSync(GET_BUNDLE_INFO_WITH_APPLICATION).versionName` 运行时读取真实版本号（try 兜底），关于页拼 `this.appVersion`。以后改 app.json5 版本号会自动同步。
- **落实：切标签后视频/音频继续播放**。原来所有非活动标签用 `Visibility.None` 从渲染树移除，ArkWeb 挂起媒体。新增 `tabVisibility()`：仍在 tabs 列表里的后台标签改 `Visibility.Hidden`（不可见、不接收事件，但 Web 引擎继续运行，音视频不中断）；已关闭的 retiredTabs 仍用 None 停播。标签栈外层与 webView 内层两处都改用该方法。多标签媒体并发的最终出声仍由系统音频焦点策略决定（EntryAbility 已持 AVSession + AUDIO_PLAYBACK 长时任务保活）。
- **修复：百度登录跳 passport.baidu.com 后密码无法填充**。百度登录跳到 `passport.baidu.com` 子域，`preparePageForms` 用该 origin 查密码，而密码本里存的是 `baidu.com`，原来的精确匹配 + 去 www 都命中不了。改造 `PasswordVault.queryByOrigin` 增加父域后缀回退：凭据 host 是当前 host 的 `.` 边界后缀（passport.baidu.com → baidu.com 命中，evilbaidu.com 不会误命中），返回按 精确 > 去www > 父域 排序。与 Chrome/Edge 按可注册主域跨子域填充行为一致。

## v2.39.1-drag-hotzone（2026-12-17）

产物：`KaihongBrowser-v2.39.1-drag-hotzone-signed.hap`（6,877,663 字节）；release 真编译 `BUILD SUCCESSFUL`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。未改注入脚本，跳过 node --check。

- **修复还原态窗口拖动热区太窄**：用户反馈还原状态下只有标题栏最左侧能拖，靠近中间的空白区点不动。根因是 Scroll 内部行用 `justifyContent(Start)` 靠左排，标签/+ 按钮右侧那一大片留白没有任何子组件承载 onTouch，只有末尾固定 100px 的把手绑了拖动事件。
- 把标签栏尾部拖动区从固定 `.width(100)` 改为 `.layoutWeight(1)`，让它吃掉「最后一个标签/+ 按钮右侧 → 三键左侧」的全部剩余空间。这样在最后一个标签右侧与三大控件之间的任意位置按下都能移动窗口（仍要求还原态；最大化态 `onDragTouch` 会拒绝启动拖动）。
- 拖动协议不变：Down 标记、`Move` 时调 `window.getLastWindow(ctx).startMoving()`（自由窗口模式，逆向观星同款）。

## v2.39.0-iconfont-visual（2026-12-17）

产物：`KaihongBrowser-v2.39.0-iconfont-visual-signed.hap`（6,877,664 字节）；release 真编译 `BUILD SUCCESSFUL`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。编译产物已确认打入 `resources/rawfile/kh-icons.ttf`（16,160 字节）。未改注入脚本，跳过 node --check。

### 观感改版（按高保真对比预览落实，用户拍板四项全做）
用户反馈浏览器观感比 Chrome 粗糙。核实结论：ArkWeb 基于 Chromium（开鸿 6.1 = M132），网页内容层与 Chrome 同源；粗糙感主要来自手写 ArkUI 外壳。按 `_preview/追光浏览器_观感改进预览.html` 的四项改进全部落实：

1. **矢量图标字体**：把散落的 Unicode 字符图标（☆≡⚙×↻⌂▧◫⇤⇥🧩🔍 等 59 处 + 工具菜单 22 处）全部替换为图标字体码点。字体为 Font Awesome Free 6.7.2 子集（SIL OFL 1.1 授权），用 fonttools 裁剪至 77 个图标 / 16 KB，放 `resources/rawfile/kh-icons.ttf`；刻意只用 PUA 码点 U+Fxxx，避开 U+1Fxxx emoji 码点（否则被系统彩色 emoji 字体抢先渲染导致图标字体失效）。新增 `common/IconFont.ets` 集中管理码点；EntryAbility 在 loadContent 回调里 `font.registerFont({familyName, familySrc: $rawfile('kh-icons.ttf')})` 全局注册。
2. **统一 design token**：新增 `common/UiToken.ets`，把颜色（主题蓝 #1A73E8、灰底 #F1F3F4、发丝边 #DADCE0 等）、圆角、间距集中管理；标签栏、工具栏、菜单、地址栏配色统一走 token。
3. **状态与动效**：主页/后退/前进/刷新、地址栏内放大镜/星标/二维码按钮全部补 hover 圆形底色（120ms 过渡）；新增 `navBtnHover`/`omniBtnHover`/`omniboxHover` 状态。
4. **胶囊形地址栏**：TextInput 改为透明嵌入，整条地址栏容器灰底 + radius 18 胶囊形，聚焦转白底 + 主题蓝发丝边（160ms 过渡），caret 改主题蓝。
- 菜单由条件渲染控制，未改挂载方式（避免 ArkUI 挂载动画导致菜单闪现/点击错位），此项保守未做淡入。
- 分步验证：先编译图标字体方案（BUILD SUCCESSFUL），再编译 token/动效/胶囊（BUILD SUCCESSFUL），最后终版编译，全程 0 error。

---

## v2.38.5-freemode-drag（2026-12-17）

产物：`KaihongBrowser-v2.38.5-freemode-drag-signed.hap`（6,847,211 字节）；release 真编译 `BUILD SUCCESSFUL`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。编译产物 `module.json` 已确认写入 `supportWindowMode:["fullscreen","split","floating"]`。

### 修复（窗口拖动，逆向观星浏览器 v1.5.5 找到真正根因）
- 用户反馈观星浏览器同样是自绘控件却能拖动。对观星 HAP 用官方 `ark_disasm` 反汇编其 `ets/modules.abc`，定位 `BrowserTabBar.onStripTouch` / `startMovingWindow` 的字节码，逐条比对后确认真正根因：**不是 API 调用写法，而是窗口启动模式**。
- **真正根因**：我此前 `module.json5` 没有 `supportWindowMode`，2in1/x86 上应用默认以 FULL_SCREEN（non-freeform）启动。SDK 明确规定 `startMoving()` / `moveWindowTo()` 对 non-freeform 主窗口无效（1300004/1300002）——这就是连续多版拖不动的根本原因。观星的 `module.json` 声明了 `supportWindowMode:["fullscreen","split","floating"]`，以 FLOATING（自由窗口）启动，`startMoving()` 才生效。
- 观星字节码实证：拖动只在标签栏空白处按下，`TouchType.Down` 标记 `stripDragging`，**`TouchType.Move` 时才调 `window.getLastWindow(ctx).then(w => w.startMoving().catch(()=>{}))`**；全程序不调用 `setWindowTitleMoveEnabled`。
- **本次修复**：
  1. `module.json5` 的 EntryAbility 补上 `supportWindowMode:["fullscreen","split","floating"]`（决定性修复）；
  2. EntryAbility 删除 `setWindowTitleMoveEnabled(true)` 的显式调用（观星全程序不碰该 API，保持系统默认）；
  3. Index.ets 拖动逻辑改为观星同款：`onDragTouch` 在 Down 标记、`Move` 调 `startWindowDrag()`，后者用 `window.getLastWindow(this.context)` 取窗口并调 `startMoving()`；删除无效的 `moveWindowTo` 手动兜底与误导性提示。
- 拖动把手仍在标题栏空白区（左侧 16px、标签尾部 100px、垂直模式顶部空白）；需在窗口**还原态**（非最大化）下拖动。
- 未改注入脚本，跳过 node --check。

---

## v2.38.4-drag-rootcause（2026-12-17）

产物：`KaihongBrowser-v2.38.4-drag-rootcause-signed.hap`（6,853,710 字节）；release 真编译 `BUILD SUCCESSFUL`（0 error），`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

### 修复（窗口拖动根因，用户强烈不满）
- **根因**：v2.38 用 `startMoving()` 做自绘标题栏拖动，但 SDK 明确规定 non-freeform 模式主窗口不支持该 API（1300004，编译日志一直有 `startMoving not supported on all devices` 警告）；v2.38.2 的手动兜底 `moveWindowTo()` 同样对 non-freeform 主窗口无效（1300002）。更严重的是 v2.38.2 误调 `setWindowTitleMoveEnabled(false)`，把系统自带的标题栏拖动热区也关掉了——三条路全断，导致窗口彻底拖不动。
- **修复**：EntryAbility 恢复 `setWindowTitleMoveEnabled(true)`，把拖动交还窗口管理器的原生标题栏热区（这是 non-freeform PC 主窗口唯一可靠的拖动路径）。自绘区 `startMoving()` 保留但失败时不再默默用无效的 moveWindowTo 兜底，而是把真实错误码通过 Toast 显示一次（并用 console.warn 记录），便于真机定位。
- 拖动把手仍在标题栏空白区（左侧 16px、标签尾部 100px、垂直模式顶部空白）；系统热区生效时按住这些空白区即可拖动。

### 说明 / 限制
- 若开鸿 x86 连系统标题栏热区也不响应拖动，则是系统窗口管理器层的能力限制，应用级 API 无法绕过；Toast 显示的错误码可用于确认。
- 未改注入脚本，跳过 node --check。

---

## v2.38.3-zoom-icon-position（2026-12-17）

产物：`KaihongBrowser-v2.38.3-zoom-icon-position-signed.hap`（6,846,365 字节）；release 真编译 `BUILD SUCCESSFUL`，`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

### 调整
- **缩放入口改放大镜图标并换位**：原先缩放百分比数字直接放在工具栏最右侧（≡ 菜单之后），现删除该数字，改为放大镜 🔍 图标按钮，放到地址栏右端「收藏本网站」☆ 星标左侧（与截图一致）。点击仍重置整页缩放为 100%，hover 提示显示当前比例。
- 缩放行为与工具菜单缩放行保持不变（真整页缩放 `WebviewController.zoom(factor)`，无改动注入脚本）。

---

## v2.38.2-drag-zoom-fix（2026-12-17）

产物：`KaihongBrowser-v2.38.2-drag-zoom-fix-signed.hap`（6,846,616 字节）；release 真编译 `BUILD SUCCESSFUL`，`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

### 修复（v2.38 引入的三处回归）
- **还原态窗口拖不动**：根因是官方两步法只做了一半——`setWindowDecorVisible(false)` 后没调 `setWindowTitleMoveEnabled(false)`，系统透明标题栏热区的默认拖动抢占了自绘区域 onTouch；且 `startMoving()` 返回 Promise，旧的同步 try/catch 抓不到失败。现补齐：EntryAbility 加 `setWindowTitleMoveEnabled(false)`（try/catch 容错），Index 拖动区绑完整 Down/Move/Up，首选 `startMoving()`（.catch 兜底），失败时用 `moveWindowTo()` 逐帧跟随（displayX/Y 的 vp 差经 vp2px 换算成 px 加到 windowRect.left/top）。
- **缩放只能点一次**：`onToolsMenuAction` 过去对所有动作都强制关菜单，缩放点一次就隐藏。现 `zoomin/zoomout/zoomreset/fullscreen` 执行后保持工具菜单打开，可连续点击。
- **Ctrl+滚轮从整页缩放退化成文字缩放**：v2.38 在注入脚本里劫持 wheel 转成伪按键走 `textZoomRatio`（仅文字缩放），破坏了 ArkWeb 原生 Ctrl+鼠标滚轮整页缩放。现已删除该劫持，Ctrl+滚轮完全交还内核（Web 的 `zoomAccess(true)`）；工具栏/菜单/Ctrl+-= 的缩放改用真整页缩放 `WebviewController.zoom(factor)`，不再改 `textZoomRatio`。工具菜单缩放行选择保持打开。
- 设置页「网页文字大小」滑块保留为独立的基础字号设置，不再与整页缩放联动。

### 说明 / 限制
- ArkWeb 未提供读取当前缩放比例的 API，`zoom()` 是相对倍率；工具栏显示的百分比只反映工具栏/快捷键主动设置的缩放，Ctrl+滚轮的原生缩放不会刷新该数字（内核不回调当前比例）。
- `setWindowTitleMoveEnabled` / `moveWindowTo` 在部分非 freeform 设备可能报能力不支持；已全部 try/catch，运行时不支持时不影响其它功能。拖动在开鸿 x86 真机的跟手程度需实机确认。
- 注入脚本拼接结果经 `node --check` 通过，wheel 劫持残留为 0。

---

## v2.38.1-toolbar-menu（2026-12-17）

产物：`KaihongBrowser-v2.38.1-toolbar-menu-signed.hap`（6,848,567 字节）；release 真编译 `BUILD SUCCESSFUL`，`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

### 调整
- **移除账号入口**：工具菜单中的「未登录 Kaihong 账号（仅演示）」整条删除，动作分发中的 `account` 演示分支一并清理。
- **浏览器设置上移**：从菜单最底部移到「更多工具」之后、「关于 KaihongBrowser」之前，保留蓝色高亮样式。

---

## v2.38.0-gallery-layout-split-zoom（2026-12-17）

产物：`KaihongBrowser-v2.38.0-gallery-layout-split-zoom-signed.hap`（6,847,689 字节）；release 真编译 `BUILD SUCCESSFUL`，`verify-app` / `verify-profile` 通过，bundleName `com.positive2007.browser`，apl = normal。

### 新增 / 修复
- **起始页必应壁纸多图可选**：背景面板拉近 8 张缩略图网格，点哪张下载哪张（大图下载到沙箱后渲染），「换一批」按 idx 往前翻 8 天再取一组；当前壁纸按所选缩略图 URL 精确打「当前」标记，不再固定第一张。版权文案移到右下角、半透明、带关闭按钮，显隐写入 preferences，重启保持。
- **本地图片背景铺满**：Picker 选图保留原始扩展名（`.img` 后缀 Image 无法解码，是渲染不全的根因），配合 `objectFit(Cover)` + 满宽高 + `position(0,0)` 铺满起始页。
- **标签栏布局切换按钮**：标题栏左上角常驻 `▥/▤`，一键在水平标签与左侧垂直标签间切换；垂直条顶部也留了切回水平的入口，设置页原开关保留。
- **垂直标签折叠自适应**：垂直标签条从绝对定位浮层改为 Row 首列参与布局，44px（折叠）/190px（展开）变化时 Web 区宽度自动伸缩，不再压住网页；面板坐标改按 Web 区宽度计算。
- **还原态窗口可拖动**：标题栏左侧把手、标签尾部空白区、垂直模式顶部空白区按住即可调用窗口 `startMoving()`；最大化态不触发，不影响标签/按钮点击。
- **强制网页暗色生效**：根因是 `@State` 对象的字段原地改动不保证属性绑定刷新；现在切换开关时经 `mergeSettings()` 整体替换 settings，Web 的 `darkMode(On)` + `forceDarkAccess(true)` 能真正重新求值。
- **标签悬停预览卡片**：鼠标停在标签 350ms 后弹出卡片，显示真实 favicon、标题、网址，浮在最外层且点击穿透，鼠标快速划过不闪烁。
- **缩放统一与实时显示**：工具栏常驻百分比（点击重置 100%），Ctrl+滚轮 / Ctrl+-= / Ctrl+0 / 工具菜单共用同一个缩放值，网页侧 wheel 钩子经 `khKeyBridge` 接入，注入脚本拼接结果已通过 `node --check`。
- **拆分视图及右键菜单**：标签右键「拆分到右侧」、网页链接右键「在右侧拆分打开」、工具菜单「拆分视图 / 退出拆分」三个入口；右侧独立 Web 窗格带后退/刷新/前进/关闭，左侧普通标签栈不变，各占 50% 宽度。

### 限制
- 缩放采用 ArkWeb `textZoomRatio`（网页文字缩放），不是整页 CSS zoom；部分固定尺寸布局的页面视觉变化有限。
- 悬停卡片展示站点信息，不含页面截图缩略图（ArkWeb 未向应用暴露稳定的网页快照接口）。
- 拆分视图为左右等宽，暂不支持拖动分隔条调整比例或纵向拆分。
- 无开鸿真机，实际触控/窗口管理器行为需实机确认；接口均按 ArkUI 官方 API 实现并通过编译验签。

---

## v2.32.0 → v2.35.0 按问题合并更新日志（2026-12-13 ~ 2026-12-14）

覆盖 v2.32.0 / v2.33.0 / v2.34.0 / v2.35.0。同一问题跨版本迭代的修复已合并为一条，括号内标注引入版本。逐版本原始记录见下方各节。

### 一、标签页体验（v2.32 → v2.35 持续迭代）
- **垂直标签页**：纯 ArkUI 左侧竖排浮层，支持水平/垂直切换，垂直模式下可折叠为仅显示图标；不改动 ArkWeb 内核。（2.32）
- **标签显示真实站点图标**：`TabItem` 增加 `favicon` 字段，`onFaviconReceived` 落盘后整体替换标签对象并重新赋值数组触发重绘；水平与垂直（含折叠态）标签都显示站点图标，静音改用单独小标识。修复「折叠后只有灰色圆点、认不出网站」。（2.35）
- **多标签时右侧被吞**：滚动区按「窗口宽 − 箭头/新建按钮 − 窗口三键」计算固定视口，`onAreaChange` 移到外层标题栏；新建按钮与 ◀▶ 滚动箭头固定在滚动区外，标题宽度随实际视口压缩。标签再多也不会丢关闭/新建按钮。（2.35）
- **省内存模式**：设置页可开关，阈值 5 / 15 / 30 分钟；超时非活动标签冻结，切回时重新加载。（2.32）
- **任务管理器**：Shift+Esc 或「更多工具 → 任务管理器」打开，列出全部标签的类型/标题/站点/状态/JS 堆内存，支持按内存/名称/创建顺序排序、每 3 秒自动刷新；每行可切换、静音/取消静音、冻结/解冻、重载、结束任务，与省内存模式共用冻结标记。内存只显示网页 `performance.memory` 自报值，取不到明确写「不可用」，不用估算值冒充真实进程内存。（2.33）

### 二、地址栏联想（v2.34 → v2.35 连续修复）
- **下拉透明与吞点击**：每行建议自绘不透明白底（不再依赖父容器背景）；父容器 `HitTestMode.Transparent`、每行 `HitTestMode.Block`，只有点到具体建议才消费点击，空白区透传给网页输入框。修复「网页右上角输入框点了没反应」。（2.34）
- **联想不该一直挂着**：新增焦点标志 `addressFocused`，无焦点不生成建议；导航回写 `TextInput.text` 不再弹出历史联想，`onBlur` 立即清空，网页/功能页点击兜底关闭。（2.35）

### 三、视频倍速控制条（v2.34 → v2.35 连续修复）
- **只在有视频的页面出现**：控制条默认隐藏，检测到 `<video>` 元素或资源嗅探到 mp4/m3u8/webm/ogg/flv 等视频请求时才显示；用户关闭后本次页面内不再自动弹出。（2.34）
- **可拖拽并记住位置**：标题栏作为拖拽手柄，`left/top` 定位，松开后位置写入 localStorage；变速保持原音调不变。注入 JS 拼接结果单独通过 `node --check`。（2.35）

### 四、网页交互与导航（v2.32）
- **主页按钮回空白页**：根因是原地改 `tab.home=true` 再 `loadUrl('about:blank')`，ArkUI 观测不到渲染分支切换。改为整体替换标签（换 id + 新 `WebviewController`），强制切回起始页。
- **右键菜单补齐**：对照 Chromium 补上返回/前进/重新加载、另存为、打印、图片搜索、阅读模式、二维码、翻译整页/选中文本、查看源代码、检查；选中文字区新增「使用XX搜索」「复制指向链接」「使用其他搜索引擎」子菜单（7 个引擎）。屏蔽元素归 uBO 扩展，不重复实现。
- **链接默认新标签打开**：DOM 捕获阶段拦截用户点击的 `<a href>`，经 JS 桥 `khGMBridge.openInTab()` 新开标签；修饰键点击、`target=_self`、锚点、下载链接保持原行为，设置页可关闭。
- **阅读模式快捷键**：Alt+Shift+R 切换阅读模式，右键菜单同步加入口。

### 五、密码自动填充（v2.35）
- 根因是「保存按钮监视脚本」与「填充脚本」两段 IIFE 直接拼接且结尾缺分号，被 JS 解析成把上一段返回值（数字）当函数调用，整段注入抛 TypeError 作废。补分号、扩展账号框匹配（同 form 内语义匹配失败时回退首个可见文本框）、增加 6 秒重试；拼接后的完整 JS 单独做过语法检查。

### 验证与限制
- 四个版本均 release 真编译 `BUILD SUCCESSFUL`，`verify-app` / `verify-profile` 均 success，bundleName `com.positive2007.browser`，apl = normal。
- 待真机确认：密码填充是否覆盖用户实际登录页、favicon 是否成功落盘显示、标签箭头滚动手感、倍速框拖拽时 ArkWeb 鼠标事件是否完整到达、联想空白区点击是否真正透传。
- 最终产物：`KaihongBrowser-v2.35.0-favicon-taboverflow-omnibox-drag-signed.hap`（含此前全部改动）。

---

## v2.37.0-loaderror-menu-wallpaper（2026-12-14）

1. **加载失败页明示原因**：用 ArkWeb `onErrorReceive` / `onHttpErrorReceive` 拿真实错误码，自绘仿 Chrome/Edge 的错误页。区分域名解析失败（DNS_PROBE_FINISHED_NXDOMAIN，提示可能是网址拼写或域名失效）、连接超时/拒绝、证书不可信、HTTP 4xx/5xx；只有真正检测到设备无网络才提示"未连接到网络"。带重新加载按钮，不再一律让人误以为是网络故障。
2. **工具栏菜单与设置合并**：取消右上角 ⋮ 三点按钮；≡ 三横杠改为打开原工具菜单（用户已确认预览方案）；「浏览器设置」作为菜单最后一项。设置页相关文案同步改为右上角 ≡。
3. **起始页壁纸**：接入必应每日壁纸接口（HPImageArchive，含版权署名）；起始页右下角铅笔按钮可切换"必应壁纸 / 本地图片 / 空白背景"，图片落盘到沙箱后正确渲染，重启保留选择。新增 `WallpaperStore.ets`。

产物：`KaihongBrowser-v2.37.0-loaderror-menu-wallpaper-signed.hap`

---

## v2.36.0-bookmark-live-tabbar-restore（2026-12-14）

1. **书签编辑即时生效**：根因是编辑只原地改 `bookmarkTree` 深层节点属性，`persistBookmarkTree()` 只写盘不换数组引用，ArkUI 观测不到变化。现在写入后深拷贝整体替换 `bookmarkTree` 并递增 `bmRevision`，两处 ForEach key 带上版本号强制重建；重命名/改网址/删除/移动保存后立即显示，无需重启。
2. **标签栏恢复原样式**：撤销 v2.35 的常驻 `◀ ▶` 箭头和固定在最右的新建按钮，`+` 跟在最后一个标签后面（图二原样式），标签多时随滚动区滚动，不再怼在右上角。
3. **窗口三键顶到右上角**：滚动区改为 `layoutWeight(1)` 吃满三键以外空间，`tabViewportWidth` 从「窗口宽−258」改为「窗口宽−150」，消除三键右侧留白。
4. **起始页精简**：删除「隐私优先 · 基于 ArkWeb」副标题和「选择本地 PDF / 文本打开（无需复制路径）」入口；只读打开本地文档的能力仍保留在工具箱菜单中。

产物：`KaihongBrowser-v2.36.0-bookmark-live-tabbar-restore-signed.hap`

---

## v2.35.0-favicon-taboverflow-omnibox-drag（2026-12-14）

1. **修复导入密码后自动填充失效**：根因是「保存按钮监视脚本」与「填充脚本」两段 IIFE 直接拼接且结尾缺分号，被 JS 解析成把上一段的返回值（数字）当函数调用，整段注入抛 TypeError 作废。补分号、扩展账号框匹配（同 form 内语义匹配失败时回退首个文本框）、增加 6 秒重试。注入拼接后的完整 JS 已单独做语法检查。
2. **标签页显示真实站点图标**：`TabItem` 增加 `favicon` 字段，`onFaviconReceived` 落盘后整体替换对应标签触发重绘；水平与垂直标签（含折叠态）都显示站点图标，静音单独用小标识表示。
3. **修复多标签时右侧被吞**：滚动区改为按「窗口宽 - 箭头/新建 - 窗口三键」计算固定宽度，标题宽度随实际视口压缩；新建按钮和左右滚动箭头固定在滚动区外，标签再多也不会消失。
4. **地址栏联想不再常驻**：导航回写 `TextInput.text` 也会触发 `onChange`，此前因此把历史联想一直挂在页面上。增加焦点判定，`onBlur` 立即清空，网页/设置页点击兜底关闭。
5. **倍速控制框可拖拽**：标题栏作为拖拽手柄，位置写入 localStorage 记忆；无视频页面隐藏、用户关闭后本次会话不再弹出的逻辑保持不变。

产物：`KaihongBrowser-v2.35.0-favicon-taboverflow-omnibox-drag-signed.hap`

---

## v2.34.0-omnibox-hittest-videogate（2026-12-13）

1. **地址栏联想下拉透明/吞点击**：给每一行建议画不透明白底（不再依赖父容器背景），父容器设为 `HitTestMode.Transparent`、每一行设为 `Block`；只有点到具体建议才响应，空白区域点击透传给网页输入框，修复「网页右上角输入框点了没反应」。
2. **视频倍速脚本只在视频页出现**：控制条默认隐藏，只有检测到 `video` 元素，或资源嗅探到 mp4/m3u8/webm/ogg/flv 等视频请求时才显示；无视频网页不再出现悬浮倍速条。用户手动关闭后本次页面内不再自动弹出。

产物：`KaihongBrowser-v2.34.0-omnibox-hittest-videogate-signed.hap`

---

## v2.33.0-task-manager（2026-12-13）

1. **浏览器任务管理器**：右上角菜单「更多工具 → 任务管理器」或 Shift+Esc 打开，列出全部标签的类型、标题/站点、状态、JS 堆内存；可按内存/名称/创建顺序排序，每 3 秒自动刷新。
2. 每行可切换、静音/取消静音、冻结/解冻、重载、结束任务，与省内存模式共用冻结标记。
3. 内存列只显示网页 `performance.memory` 自报值，取不到时明确写「不可用」；开鸿 ArkWeb 未向应用暴露逐标签进程内存，不用估算值冒充真实数据。

产物：`KaihongBrowser-v2.33.0-task-manager-signed.hap`

---

## v2.32.0-contextmenu-newtab-vertical-mem（2026-12-13）

1. **主页按钮回空白页**：根因是旧实现只原地改 `tab.home=true` 再 `loadUrl('about:blank')`，ArkUI 观测不到渲染分支切换，仍走 Web 视图加载成空白。改为整体替换标签（换 id + 新 controller），强制切回起始页渲染分支。
2. **网页右键菜单补齐**：对照 Chromium 补上返回/前进/重新加载、另存为、打印、图片搜索、阅读模式、二维码、翻译整页/选中文本、查看源代码、检查；选中文字区新增「使用XX搜索」「复制指向突出显示内容的链接」「使用其他搜索引擎」子菜单（7 个引擎）。屏蔽元素交给 uBO 扩展，不重复实现。
3. **链接默认新标签打开**：document 捕获阶段拦截用户点击的 `<a href>`，通过 JS 桥新开标签；修饰键点击、`target=_self`、锚点、下载链接保持原行为。设置页可关闭。
4. **阅读模式快捷键**：Alt+Shift+R 切换阅读模式（右键菜单同步加入口）。
5. **垂直标签页**：纯 ArkUI 左侧竖排标签浮层，支持水平/垂直切换，垂直模式下可折叠为仅图标。不触碰 ArkWeb 内核。
6. **省内存模式**：设置页可开关，阈值 5/15/30 分钟；超时非活动标签标记为冻结，切回时重新加载内容。

产物：`KaihongBrowser-v2.32.0-contextmenu-newtab-vertical-mem-signed.hap`

---

## v2.31.0-window-resize-batch-bookmarks（2026-12-12）

1. **窗口无法缩放/最小化（普通窗口即如此）**：根因是常态调用 `setWindowLayoutFullScreen(true)`——移动端沉浸式布局接口在开鸿 x86 PC 上会把窗口钉成不可缩放布局。现在启动时只隐藏 decor 保持标准窗口模式；`setWindowLayoutFullScreen(true)` 只在视频全屏进入时开启，退出时 `setWindowLayoutFullScreen(false)` 关回去。
2. **书签批量操作**：书签管理器顶部新增「批量选择」，进入后每条书签显示勾选框（点整条也可切换），提供「全选」和「批量移到根目录」，一次落盘。

产物：`KaihongBrowser-v2.31.0-window-resize-batch-bookmarks-signed.hap`

---

## v2.30.0-window-unlock-fix（2026-12-12）

修复 v2.28/v2.29 遗留的窗口锁死：用户反馈「整个窗口被锁死，无法拖拽缩放，也无法最小化」，不止是自绘按钮失效。根因是视频全屏退出时 `pre === FULL_SCREEN` 分支什么都不做，而常态开着 layout full screen，进入前读到的状态很可能就是 FULL_SCREEN，于是退出后窗口永远停在 FULL_SCREEN（无边框、无拖拽手柄、最小化/最大化失效）。

1. `restoreWindowAfterFullscreen()` 无条件先 `recover()` 拉回普通窗口，再按需要重新 maximize；不再存在「什么都不做」的分支。
2. `rehideSystemDecor()` 只做一次延迟 decor 隐藏，去掉第二次补关，减少状态切换期间对窗口管理器的干扰。
3. 常态布局保持启动时一次 `setWindowLayoutFullScreen(true)`（v2.25 起已验证），状态回调里绝不重复调用。

产物：`KaihongBrowser-v2.30.0-window-unlock-fix-signed.hap`

---

## v2.29.0-window-maximize-fix（2026-12-12）

修复 v2.28.0 引入的回归：`windowStatusChange` 回调里重复调用 `setWindowLayoutFullScreen(true)`，会在窗口状态切换中途再次重建 decor，并把 MAXIMIZE/FLOATING 拽回去，导致自绘最大化按钮点击无反应。

1. 状态回调只在「最小化还原 / FLOATING ↔ MAXIMIZE 互切」后补关 decor，最小化时完全不动窗口。
2. `rehideSystemDecor()` 移除 `setWindowLayoutFullScreen(true)`，只保留两次延迟 `setWindowDecorVisible(false)`，避免和 `maximize()/recover()` 抢窗口状态。
3. 最大化按钮改为实时读取 `getWindowStatus()` 决定 `maximize()` 还是 `recover()`，不再依赖可能错位的缓存布尔值；接口不可用时才回退到原布尔值。

产物：`KaihongBrowser-v2.29.0-window-maximize-fix-signed.hap`

---

## v2.28.0-window-decor-bgmedia-drag（2026-12-12）

修复用户反馈的三个问题：
1. **窗口状态切换后双控件**：最小化还原、缩小再放大会让窗口管理器重建 decor，系统标题栏三键再度浮出，和自绘三键叠成两套。在 `windowStatusChange` 回调里延迟重跑严格链序（layout → decor，decor 最后），并二次延迟隐藏以压住悬停浮出。
2. **后台音视频**：申请 `AUDIO_PLAYBACK` 长时任务 + 常驻 PLAY 状态的 AVSession（normal 级 system_grant 权限，profile 无需改），让退后台的网页媒体不被系统静音冻结。多流并发最终由系统音频焦点策略决定。
3. **链接拖到地址栏**：地址栏 TextInput 接 `allowDrop` + `onDrop`，从 UDMF 的 HYPERLINK/PLAIN_TEXT 记录取 URL，在新标签页打开。

产物：`KaihongBrowser-v2.28.0-window-decor-bgmedia-drag-signed.hap`

---

## v2.27.0-script-popup-root-button（2026-12-09）

产物：`KaihongBrowser-v2.27.0-script-popup-root-button-signed.hap`（7,670,570 字节）

### 变更
- **右上角快捷栏改为脚本管理器**：拼图入口的悬浮文案、下拉标题和列表内容改为脚本管理器；保持原有下拉宽度、圆角、阴影和两枚底部按钮的样式。列表显示用户脚本，可直接启停、点名称编辑、新建脚本、进入完整管理器；工具栏菜单里的「扩展程序」同步改为「脚本管理器」。
- **书签管理器恢复“移到根目录”**：每条书签/文件夹操作区新增「移到根目录」直达按钮；「移动到文件夹」选择框首项也明确显示为「移动到根目录」。

---

## v2.26.0-tab-scoped-loading（2026-12-09）

产物：`KaihongBrowser-v2.26.0-tab-scoped-loading-signed.hap`（7,672,536 字节）

### 修复
- **历史网址总盖在新标签页上方**：空输入不再展示「最近访问」下拉；单纯点一下地址栏也不会复活上一次算出的建议。切标签、新开标签、导航到新网址时统一清空联想状态，只有真正键入内容才会出现历史/书签/搜索建议。
- **加载进度串到别的标签**：原来 `loading/progress` 是全局单份，A 标签开始加载后切到 B（或起始页/设置页），A 的 `onPageEnd` 因「不是当前标签」被丢掉，蓝色进度条就永久挂在 B 上。现在按标签 id 分别记录加载状态，界面只投影当前标签；后台标签完成时也会收回自己的状态，切回来不会假装在加载。停止加载、关闭标签时同步清理。

---

## v2.25.0-fullscreen-chain-omnibox（2026-12-09）

产物：`KaihongBrowser-v2.25.0-fullscreen-chain-omnibox-signed.hap`（6,728,590 字节）

### 修复
- **全屏标题栏/任务栏又冒出来**：按 x86 实测的严格链序重写窗口切换——先切窗口模式（`recover`/`maximize`），再依次 `setWindowLayoutFullScreen(true)` → `setWindowSystemBarEnable([])` → `setWindowDecorVisible(false)`。前两步会重建 decor，所以隐藏标题栏必须放在最后；内核 `onFullScreenEnter` 与网页 `fullscreenchange` 同次重入也已拦截。退出时先恢复系统栏和窗口模式，最后再关一次 decor。
- **地址栏回车把网址当搜索**：原来只要下拉展开，回车就默认执行第 0 条（搜索兜底）。现在只有用户按过上下键/鼠标选中才应用建议；未选中时按输入内容本身走 `resolveInput`，`www.xxx.com`、`bilibili.com` 等直达网站。
- **历史/书签联想看不见也不全**：下拉框从跟随布局的 `margin` 改为绝对定位 + 高层级，不再被下方 Web 区盖住；带协议的输入也参与历史/书签匹配；空输入聚焦时展示最近访问 5 条；搜索兜底挪到末尾且完整网址时不出现。

---

## v2.24.0-true-fullscreen-pitch（2026-12-08）

产物：`KaihongBrowser-v2.24.0-true-fullscreen-pitch-signed.hap`（6,729,336 字节）

### 修复
- **网页视频真全屏**：此前窗口若处于系统 MAXIMIZE（标题栏 + 任务栏常驻），直接调用沉浸式最大化参数会被系统忽略。现在先读取真实窗口模式，MAXIMIZE 时先 `recover()` 再以 `ENTER_IMMERSIVE_DISABLE_TITLE_AND_DOCK_HOVER` 重新最大化，并关闭 Decor、状态栏与悬停浮出；退出时按进入前模式恢复。
- **倍速变调**：内置全局倍速脚本原先把 `preservesPitch` 设为 `false`，等价于强制变声；改为同时设置标准/WebKit/Mozilla 前缀的 preservesPitch 为 `true`，浏览器钩子在应用倍速时也显式恢复，变速后保持原声调。

---

## v2.23.0-settings-left-scroll（2026-12-08）

产物：`KaihongBrowser-v2.23.0-settings-left-scroll-signed.hap`（6,730,353 字节）

### 修复
- **设置页左栏分类无法滚动**：原先只有导航列表使用 `Scroll + layoutWeight(1)`，父级 Column 高度按内容解析时 Scroll 被一同撑高，低分辨率下「常规 → 关于浏览器」滚不动。现在左栏整体套一个高度确定为 `100%` 的 Scroll，与右侧使用同一套锁定视口的方式，并启用滚动条。

---

## v2.21.0-zhuiguang-full（2026-12-08）

产物：`KaihongBrowser-v2.21.0-zhuiguang-full-signed.hap`（6,730,885 字节）

### 变更
- **应用更名为「追光浏览器」**：启动图标名、首页标题、设置页版本说明全部更新；源码中「开鸿浏览器」零残留。包名不变。

### 新增
- **起始页「添加网址」快捷方式**：此前入口用 `position({x:'88%',y:'100%'})` 落在容器底边之外被裁切，用户看不到；现改为网格内常驻的「＋ 添加网址」卡片，编辑浮层加全屏遮罩 + 居中定位，保存/删除走本地持久化，重启不丢。
- **标签页右键菜单**：固定 / 静音 / 复制网址 / 在新窗口打开 / 关闭其他 / 关闭右侧 / 关闭标签。
- **快捷键补全**：`Ctrl+Shift+T` 恢复误关标签（最近 30 个快照）、`Ctrl+Tab` / `Ctrl+Shift+Tab` 循环切换标签、`Alt+←` / `Alt+→` 前进后退。
- **站点权限记忆**：摄像头 / 麦克风 / MIDI / 传感器按 `origin + 资源类型` 授权，弹窗只询问一次，会话内记住。
- **画中画**：内核支持时给视频注入悬浮「画中画」按钮，调用 `requestPictureInPicture()`。
- **按域名缩放记忆**：`Ctrl+0/+/-` 与工具箱缩放调整后记住当前站点，切回该站自动恢复。
- **关闭其他标签时在新窗口打开**：`startNewWindow` 支持传入 URL，经 `want.uri` 传递并在新窗口启动导航。

### 修复
- **地址栏回车搜索双重加载**：回车时 `onKeyEvent` 与 `onSubmit` 各触发一次导航，同一网页加载两遍导致白屏/卡顿；加导航去重闸门（同一 URL 500ms 内只真正导航一次）根治。
- **Esc 统一关闭浮层**：按层级从内到外逐级关闭（快捷方式编辑器 → 书签编辑器 → 选择器 → 地址栏联想 → 右键菜单 → 工具栏菜单 → 翻译 → 扩展 → 侧面板）。

---

## v2.20.0-perf-omnibox（2026-12-08）

产物：`KaihongBrowser-v2.20.0-perf-omnibox-signed.hap`（6,714,067 字节，比上一版更小）

### 性能优化
- **规则预编译与按需加载（P0-1）**：9.65 万条无条件 host 规则从 `net.txt` 拆到独立 `hosts.txt`，`net.txt` 由 13.1 万行降到 3.5 万行；运行时 `split → Set` 一次构造，不再逐条解析对象。五份规则资源并行读取；条件规则每 4000 行让出一次 UI 线程；1.4 万条元素隐藏 CSS 延迟到首次访问网页才解析，启动阶段完全不碰。
- **拦截匹配索引化与缓存（P0-2）**：9038 条子串规则改为 4-gram 倒排索引，每个请求只比对 URL 中实际出现的关键词对应规则，不再全表扫描；2128 条无锚点短规则走线性兜底，198 条正则不变；新增 4096 条上限的决策缓存。
- **正确性验证**：B站广告接口拦截、B站日志接口放行、Google 广告脚本拦截、主文档不拦截——4/4 通过；抽样 200 条规则检查索引召回，零缺失。

### 新增
- **地址栏智能建议（P1-4）**：输入时下拉显示历史 / 书签 / 搜索引擎三类建议，带类型图标、标题与网址副标题；上下键循环选择、回车/Tab 直达、Esc 关闭、鼠标 hover 选中；搜索项走默认引擎模板。

### 备注
- 修复 ArkTS 限制：不支持数组解构，改为按下标逐个取值。

---

## v2.19.0-ublock-engine（2026-12-07）

产物：`KaihongBrowser-v2.19.0-ublock-engine-signed.hap`（7,966,818 字节，含约 7MB 规则表）

### 新增
- **内置 uBlock Origin 官方过滤引擎，默认启用**：解包用户提供的 uBlock Origin 1.73.0 CRX（4.68MB，MV2），将其自带的 EasyList / EasyPrivacy / uBO filters / badware / privacy / unbreak / quick-fixes / UrlHaus 规则预编译进包。
- **网络层真实拦截**：接 `Web.onInterceptRequest`，命中后返回 204 空响应；元素隐藏用 CSS 注入。共 131,539 条网络规则、14,577 条 CSS、10,231 条公共后缀表。设置页显示实际规则统计。
- 不支持的规则（需改写响应的 `$csp`/`$redirect`/`$rewrite`/`$header`/`$removeparam`/主文档 `$document` 共 9,734 条，scriptlets 10,088 条，程序化选择器 27,788 条）明确跳过并计数，不虚报「全部可用」。

### 修复
- **`$badfilter` 语义错误**：它是「取消既有规则」，最初误编码成重要拦截，会把 B 站日志放行规则顶掉；已修正为例外语义。
- **ArkUI API 差异**：组件回调里的 `WebResourceRequest` 不带 `getFrameUrl()` / `getRequestResourceType()`；改为由 Web 组件传当前标签 URL 作发起页，并按 URL 推断资源类型。
- **B站关键用例验证**：`cm.bilibili.com/cm/api/` 拦截、`data.bilibili.com/v2/log/web` 放行、`adsbygoogle.js` 拦截、主文档不拦截——4/4 通过。

---

## v2.18.0-bookmark-edit-perf（2026-12-07）

产物：`KaihongBrowser-v2.18.0-bookmark-edit-perf-signed.hap`（756,470 字节）

### 修复
- **书签栏右键「修改 / 重命名」无响应**：编辑器浮层只存在于「书签管理」标签内，而右键发生在网页标签上，原代码只置 `bmShowEditor = true` 却不切页；现自动切到书签管理标签再打开编辑器。
- **全屏权限核对结论**：按本地 API 23 SDK 声明逐项核对，`onFullScreenEnter` / `FullScreenExitHandler`、窗口沉浸式与系统栏接口均无 `@permission`；全屏不需要新增权限，`module.json5` 保持不变。

### 性能优化
- 密码保存监视 + 自动填充由每页 3~6 次跨进程 `runJavaScript` 合并为 1 次，SPA 延迟渲染重试留在页面内部执行。
- 批量打开书签加 `batchRunId` 代次令牌与可取消兜底定时器，超时 8s → 6s，新批次作废旧批次，避免旧定时器复活或重复推进。
- 视频倍速去掉常驻 `setInterval(700)`，改为 `play` / `timeupdate` 事件驱动 + 400ms 节流 + 12 次有限重试。
- 隐藏 Web 保留池 8 → 4；favicon 同一 host 一次会话只落盘一次。

---

## v2.17.0-fullscreen-fallback-settings-scroll（2026-12-07）

产物：`KaihongBrowser-v2.17.0-fullscreen-fallback-settings-scroll-signed.hap`（756,384 字节）

### 修复
- **全屏增加网页侧兜底通道（不依赖内核回调）**：用户截图显示视频只铺满 Web 区，说明 `onFullScreenEnter` 在这台 x86 内核上未到达。新增 `khFullscreenBridge`，监听 `fullscreenchange` / `webkitfullscreenchange` / `mozfullscreenchange` / `webkitbeginfullscreen` / `webkitendfullscreen`，检测到网页全屏后直接隐藏浏览器 UI 并进入 PC 沉浸式。
- 修复兜底失效隐患：通用钩子在 `document-start` 注入时若 `document` 未就绪，原标记会导致后续注入全被跳过；全屏监听改用独立标记并带 0ms / 300ms 重试安装。
- 无内核退出句柄时，Esc 改走网页的 `document.exitFullscreen()` / `webkitExitFullscreen()`，让网页自带退出路径生效。
- **低分辨率设置页看不到底、划不动**：右侧 `Scroll` 直接吃 `layoutWeight(1)` 被内容撑高超出屏幕；改为外层 `Column` 拿权重并加高度约束，内层 `Scroll` 用确定高度，左侧分类导航同样处理。

---

## v2.16.0-pc-immersive-fullscreen（2026-12-07）

产物：`KaihongBrowser-v2.16.0-pc-immersive-fullscreen-signed.hap`（751,121 字节）

### 修复
- **按官方机制重做视频全屏**：ArkWeb 网页全屏只会把视频铺满 Web 组件区域，要达到系统级全屏必须由应用隐藏自身 UI。全屏时隐藏标签栏 / 地址栏 / 进度条 / 书签栏 / 商店条 / 查找栏并屏蔽所有浮层，Web 区铺满窗口。
- 删除上一版自行添加的「退出全屏」胶囊——视频网站全屏后自带退出按钮，点击走 `document.exitFullscreen()` 正好触发内核回调，属于重复造轮子；Esc 三层兜底保留。
- **任务栏真正消失**：使用 PC 专属接口 `maximize(ENTER_IMMERSIVE_DISABLE_TITLE_AND_DOCK_HOVER)` + `setTitleAndDockHoverShown(false, false)`，鼠标悬停热区时也不浮出标题栏和 Dock；退出时按进入前状态恢复。启动态的 `setWindowLayoutFullScreen(true)` 常开，退出全屏时不再切换它。

### 调研结论
- 官方《Web 组件支持的视频沉浸式全屏播放》文档与 `VideoProcessBaseWeb` 示例确认：需保存 `event.handler`，退出时调 `exitFullScreen()`。

---

## v2.15.0-tabs-fullscreen-scripts（2026-12-06）

产物：`KaihongBrowser-v2.15.0-tabs-fullscreen-scripts-signed.hap`（752,653 字节）

### 修复
- **标签栏自适应与可达性**：标签变多时后面的标签够不着；标签标题最大宽度随数量从 170px 收缩到 34px，并用 `Scroller` 自动滚动到当前标签。
- **视频倍速生效**：浏览器钩子遍历同源 `video`，点击页面上的 `x` 倍率按钮后同步设置 `playbackRate`，并保存到 `localStorage` 供下次恢复。
- **用户脚本页面内不生效**：区分 `document-start` 与 `onPageEnd` 注入时机，改用标签自身的 controller 而非全局活跃 controller，用 `__khRan` 标记去重。
- **批量打开书签白屏**：改为队列式逐个打开，新增 `loadedTabIds` 与 `ensureTabLoaded()`，对未加载标签补 `loadUrl()`。
- **快捷键体系重写**：统一 `keyFromCode()` / `handleKeyEvent()` / `handleWebKey()` / `handleShortcut()`，F5 / Esc / Ctrl 组合键生效，页面侧经 `khKeyBridge` 兜底。

---

## 说明

- 以上版本均保留了当时的签名 HAP 产物在工程根目录，命名格式为 `KaihongBrowser-v<版本>-<代号>-signed.hap`。
- 标记「需实机确认」的行为（全屏、站点权限弹窗、画中画等）受限于开发环境无开鸿真机，仅保证按官方接口实现并编译验签通过。
- 更早版本（v1.x ~ v2.0.2）的详细记录见 `README.md`。
