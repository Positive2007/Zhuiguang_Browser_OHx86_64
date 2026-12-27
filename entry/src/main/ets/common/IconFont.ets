/**
 * 图标字体常量（追光浏览器 v2.39 观感改版）
 *
 * 字体文件：resources/rawfile/kh-icons.ttf —— Font Awesome Free 6.7.2 子集，
 * 依 SIL Open Font License 1.1 授权，商用/内嵌均允许。裁剪后仅 14 KB / 67 个图标。
 * 所有码点均为 PUA 私用区 U+Fxxx（刻意避开 U+1Fxxx emoji 码点——
 * emoji 码点会被系统彩色 emoji 字体抢先渲染，图标字体将失效）。
 *
 * 用法：Text(Ico.back).fontFamily(Ico.FONT).fontSize(18)
 */
export class Ico {
  static readonly FONT: string = 'khIcons';

  // 导航
  static readonly back: string = '\uF060';       // ← 后退
  static readonly forward: string = '\uF061';    // → 前进
  static readonly up: string = '\uF062';         // ↑ 上一个
  static readonly down: string = '\uF063';       // ↓ 下一个 / 下载
  static readonly refresh: string = '\uF021';    // ⟳ 刷新
  static readonly reload: string = '\uF2F9';     // ↺ 重载
  static readonly restore: string = '\uF0E2';    // ↩ 恢复已关闭标签（直接取自 Chromium ash/resources/vector_icons/undo.icon，BSD 授权）
  static readonly home: string = '\uF015';       // ⌂ 主页
  static readonly search: string = '\uF002';     // 🔍 搜索 / 缩放放大镜

  // 常用操作
  static readonly starOn: string = '\uF005';     // ★ 已收藏
  static readonly starOff: string = '\uF005';    // ☆ 未收藏（同字形，靠颜色区分）
  static readonly menu: string = '\uF0C9';       // ≡ 菜单
  static readonly close: string = '\uF00D';      // × 关闭
  static readonly closeCircle: string = '\uF057';// ⊗ 圆形取消（Chrome 下载项）
  static readonly pause: string = '\uF04C';      // ⏸ 暂停（Edge/Chrome 下载项）
  static readonly play: string = '\uF04B';       // ▶ 继续（Edge/Chrome 下载项）
  static readonly stop: string = '\uF04D';       // ■ 停止
  static readonly minus: string = '\uF068';      // ─ / − 最小化 / 减
  static readonly plus: string = '\uF067';       // ＋ 加号
  static readonly check: string = '\uF00C';      // ✓ 勾选
  static readonly ellipsis: string = '\uF141';   // ⋯ 更多
  static readonly chevron: string = '\uF054';    // › 右箭头
  static readonly expand: string = '\uF065';     // ⛶ 全屏
  static readonly swap: string = '\uF07E';       // ⇄ 切换

  // 窗口三键
  static readonly winMin: string = '\uF068';     // 最小化
  static readonly winMax: string = '\uF0C8';     // □ 最大化（方形）
  static readonly winRestore: string = '\uF2D2'; // 还原

  // 标签栏 / 工具栏
  static readonly tabList: string = '\uF03A';    // ▤ 标签列表
  static readonly foldLeft: string = '\uF104';   // ⇤ 折叠
  static readonly foldRight: string = '\uF105';  // ⇥ 展开
  static readonly activeDot: string = '\uF192';  // ◉ 当前标记
  static readonly split: string = '\uF0DB';      // ◫ 拆分视图
  static readonly taskmgr: string = '\uF00A';    // ▧ 任务管理器
  static readonly grid: string = '\uF00A';       // ▦ 网格
  static readonly circleDot: string = '\uF192';  // ◍ 空状态圆点
  static readonly edit: string = '\uF304';       // ✎ 编辑
  static readonly download: string = '\uF019';   // ⤓ 下载
  static readonly wallpaper: string = '\uF03E';  // 🖼 壁纸
  static readonly info: string = '\uF05A';       // Ⓘ 信息
  static readonly mute: string = '\uF026';       // 🔇 静音
  static readonly script: string = '\uF121';     // 🧩 脚本 / 代码
  static readonly folder: string = '\uF07B';     // 📁 文件夹

  // 菜单
  static readonly settings: string = '\uF013';   // ⚙ 设置
  static readonly sliders: string = '\uF1DE';    // ☰ 站点信息（Chrome 地址栏左侧滑块）
  static readonly cookie: string = '\uF564';     // 🍪 Cookie 和网站数据
  static readonly unlock: string = '\uF13E';     // ⚠ HTTP 非安全连接
  static readonly history: string = '\uF1DA';    // 历史
  static readonly bookmark: string = '\uF02E';   // 书签
  static readonly print: string = '\uF02F';      // 打印
  static readonly code: string = '\uF1C9';       // 源代码
  static readonly copy: string = '\uF0C5';       // 复制
  static readonly trash: string = '\uF1F8';      // 删除
  static readonly globe: string = '\uF0AC';      // 网址 / 域名
  static readonly shield: string = '\uF3ED';     // 安全 / 协议
  static readonly clock: string = '\uF017';      // 时间
  static readonly checkCircle: string = '\uF058';// 成功

  // 工具菜单专用（语义图标）
  static readonly mNewTab: string = '\uF067';    // ＋ 新标签
  static readonly mNewWindow: string = '\uF2D2'; // ▢ 新窗口
  static readonly mIncognito: string = '\uF070'; // ◑ 无痕
  static readonly mKey: string = '\uF109';       // ⚿ 密码
  static readonly mClear: string = '\uF1F8';     // ⌫ 清除数据
  static readonly mPuzzle: string = '\uF0E0';    // ▦ 脚本管理器
  static readonly mCode: string = '\uF121';      // ⌘ 源代码
  static readonly mTools: string = '\uF7D9';     // ⚒ 更多工具
  static readonly mReader: string = '\uF02D';    // ▤ 阅读模式
  static readonly mExtract: string = '\uF52D';   // ✂ 提取正文
  static readonly mStats: string = '\uF080';     // ▦ 字数统计
  static readonly mDoc: string = '\uF15C';       // ▧ 文档预览
  static readonly mExit: string = '\uF2F5';      // ⏻ 退出
}
