/**
 * 视觉设计 token（追光浏览器 v2.39 观感改版）
 * 把散落在 Index.ets 各处的颜色/圆角/间距/阴影统一到一处，
 * 与 _preview/追光浏览器_观感改进预览.html 中的 CSS 变量一一对应。
 */
export class Ui {
  // 表面
  static readonly BG: string = '#F1F3F4';        // 胶囊地址栏 / 输入区灰底
  static readonly BG_HOVER: string = '#E8EAED';  // hover 底色
  static readonly SURFACE: string = '#FFFFFF';   // 卡片 / 浮层
  static readonly SURFACE_2: string = '#F8F9FA'; // 次级表面
  static readonly TABBAR: string = '#DEE1E6';    // 标签栏底
  static readonly TAB_ACTIVE: string = '#FFFFFF';// 活动标签

  // 文字
  static readonly TEXT: string = '#202124';      // 主文字
  static readonly TEXT_2: string = '#5F6368';    // 次要文字
  static readonly TEXT_DISABLED: string = '#C0C0C5';
  static readonly TEXT_ON_ACCENT: string = '#FFFFFF';

  // 强调 / 状态
  static readonly ACCENT: string = '#1A73E8';    // 主题蓝（Chrome 蓝）
  static readonly ACCENT_SOFT: string = '#E8F0FE';
  static readonly GOLD: string = '#F9AB00';      // 收藏星标
  static readonly DANGER: string = '#D93025';
  static readonly SUCCESS: string = '#1A9D55';

  // 边框（1px 发丝线）
  static readonly BORDER: string = '#DADCE0';
  static readonly BORDER_LIGHT: string = '#E8EAED';

  // 圆角
  static readonly R_PILL: number = 18;   // 地址栏胶囊（高度 36 的一半）
  static readonly R_BTN: number = 16;    // 圆形按钮（宽 30~32 的一半）
  static readonly R_CARD: number = 12;   // 卡片 / 浮层
  static readonly R_SM: number = 8;      // 小控件

  // 阴影
  static readonly SHADOW_CARD: string = '#33000000';
}

/** 主题色预设：值取自 Chromium CR23 系统色（kColorSysHeader / 灰度基线 / 深色帧） */
export interface ThemePreset {
  name: string;
  color: string;
}

export const THEME_PRESETS: ThemePreset[] = [
  { name: '晴空蓝', color: '#C2E7FF' },  // Chromium kColorRefSecondary90 = kColorSysHeader
  { name: '淡蓝灰', color: '#D3E3FD' },
  { name: '经典灰', color: '#E8EAED' },  // Chromium 灰度基线 kColorRefNeutral90
  { name: '薄荷绿', color: '#D6EFE3' },
  { name: '暖杏色', color: '#F8E4CF' },
  { name: '淡紫色', color: '#E6DEFB' },
  { name: '深空灰', color: '#3C4043' }
];

/** 浏览器外壳（标签栏/工具栏/地址栏）明暗动态色板：对齐 Chromium DarkMode 的 Chrome color roles */
export interface ChromePalette {
  BG: string;
  BG_HOVER: string;
  SURFACE: string;
  SURFACE_2: string;
  TEXT: string;
  TEXT_2: string;
  ACCENT: string;
  ACCENT_SOFT: string;
  GOLD: string;
  BORDER_LIGHT: string;
  R_PILL: number;
  R_BTN: number;
  R_SM: number;
}

/** Chromium 深色模式下的外壳颜色角色（kColorSysSurface / kColorSysOnSurface / kColorSysPrimary） */
export function chromePalette(dark: boolean): ChromePalette {
  if (dark) {
    return {
      BG: '#292A2D', BG_HOVER: '#3C4043', SURFACE: '#35363A', SURFACE_2: '#202124',
      TEXT: '#E8EAED', TEXT_2: '#9AA0A6', ACCENT: '#8AB4F8', ACCENT_SOFT: '#3C4043',
      GOLD: Ui.GOLD, BORDER_LIGHT: '#3C4043', R_PILL: 18, R_BTN: 16, R_SM: 8
    };
  }
  return {
    BG: Ui.BG, BG_HOVER: Ui.BG_HOVER, SURFACE: Ui.SURFACE, SURFACE_2: Ui.SURFACE_2,
    TEXT: Ui.TEXT, TEXT_2: Ui.TEXT_2, ACCENT: Ui.ACCENT, ACCENT_SOFT: Ui.ACCENT_SOFT,
    GOLD: Ui.GOLD, BORDER_LIGHT: Ui.BORDER_LIGHT, R_PILL: Ui.R_PILL, R_BTN: Ui.R_BTN, R_SM: Ui.R_SM
  };
}

/**
 * 内部页面（设置/书签/历史/下载/密码/脚本/开发者工具等）明暗色板。
 * 对齐 Chromium chrome/browser/resources/settings/settings_colors.css 的颜色角色：
 * 深色下背景 #202124、卡片/侧栏 #292A2D、控件 #35363A、边框 #3C4043、主文字 #E8EAED。
 */
export interface InnerPalette {
  BG: string;           // 页面主背景
  SURFACE: string;      // 侧栏 / 次级表面
  SURFACE_2: string;    // 控件 / 输入区
  BORDER: string;       // 外边框
  DIVIDER: string;      // 行分隔线
  TEXT: string;         // 主文字
  TEXT_2: string;       // 次要文字
  TEXT_3: string;       // 辅助说明文字
  ACCENT: string;       // 强调色
  ACCENT_SOFT: string;  // 选中胶囊底色
  CHIP: string;         // 未选中胶囊底色
  CHIP_TEXT: string;    // 未选中胶囊文字
  DANGER_SOFT: string;  // 危险按钮底色
  HOVER: string;        // 悬停底色
}

export function innerPalette(dark: boolean): InnerPalette {
  if (dark) {
    return {
      BG: '#202124', SURFACE: '#292A2D', SURFACE_2: '#35363A',
      BORDER: '#3C4043', DIVIDER: '#3C4043',
      TEXT: '#E8EAED', TEXT_2: '#BDC1C6', TEXT_3: '#9AA0A6',
      ACCENT: '#8AB4F8', ACCENT_SOFT: '#394457', CHIP: '#35363A',
      CHIP_TEXT: '#E8EAED', DANGER_SOFT: '#4A2B2B', HOVER: '#3C4043'
    };
  }
  return {
    BG: '#FFFFFF', SURFACE: '#F7F8FA', SURFACE_2: '#F0F1F3',
    BORDER: '#E6E8EC', DIVIDER: '#F0F1F3',
    TEXT: '#1A1A1A', TEXT_2: '#5F6368', TEXT_3: '#8A8A8E',
    ACCENT: '#2964D6', ACCENT_SOFT: '#EAF1FD', CHIP: '#EDEDF2',
    CHIP_TEXT: '#3C4043', DANGER_SOFT: '#FDECEC', HOVER: '#E8F0FE'
  };
}

/** 由主题色推导出的整套标题栏/标签栏配色（对齐 Chromium ColorProvider 的颜色角色） */
export interface BrowserTheme {
  /** 标签栏/标题栏底、非活动标签底：kColorSysHeader / ui::kColorFrameActive */
  frame: string;
  /** 工具栏底、活动标签底：kColorToolbar / kColorSysBase */
  toolbar: string;
  /** 活动标签前景：kColorSysOnSurface */
  activeFg: string;
  /** 非活动标签前景：BlendForMinContrast(kColorSysOnSurfaceSecondary, inactiveBg) */
  inactiveFg: string;
  /** 非活动标签悬停：40% 向活动色混合（kColorTabBackgroundInactiveHoverFrameActive） */
  inactiveHoverBg: string;
  /** 新建/窗口按钮底色：kColorSysHeaderContainer */
  buttonBg: string;
  /** 标签栏与工具栏之间的分隔线：GetToolbarTopSeparatorColor() */
  topSeparator: string;
  /** 标签分隔线：kColorTabDividerFrameActive */
  tabDivider: string;
  /** 深色帧标志（决定图标/文字取黑白） */
  dark: boolean;
}

function hexChannels(hex: string): number[] {
  const s: string = hex.startsWith('#') ? hex.substring(1) : hex;
  if (s.length !== 6) { return [255, 255, 255]; }
  const r: number = parseInt(s.substring(0, 2), 16);
  const g: number = parseInt(s.substring(2, 4), 16);
  const b: number = parseInt(s.substring(4, 6), 16);
  if (isNaN(r) || isNaN(g) || isNaN(b)) { return [255, 255, 255]; }
  return [r, g, b];
}

function channelHex(v: number): string {
  const n: number = Math.max(0, Math.min(255, Math.round(v)));
  const h: string = n.toString(16);
  return h.length < 2 ? '0' + h : h;
}

/** 线性插值混色，t=0 取 a、t=1 取 b */
export function mixHex(a: string, b: string, t: number): string {
  const ca: number[] = hexChannels(a);
  const cb: number[] = hexChannels(b);
  const k: number = Math.max(0, Math.min(1, t));
  return '#' + channelHex(ca[0] + (cb[0] - ca[0]) * k) +
    channelHex(ca[1] + (cb[1] - ca[1]) * k) +
    channelHex(ca[2] + (cb[2] - ca[2]) * k);
}

/** WCAG 相对亮度，用于判断明暗与计算对比度 */
export function relativeLuminance(hex: string): number {
  const c: number[] = hexChannels(hex);
  const r: number = c[0] / 255;
  const g: number = c[1] / 255;
  const b: number = c[2] / 255;
  const lr: number = r <= 0.04045 ? r / 12.92 : Math.pow((r + 0.055) / 1.055, 2.4);
  const lg: number = g <= 0.04045 ? g / 12.92 : Math.pow((g + 0.055) / 1.055, 2.4);
  const lb: number = b <= 0.04045 ? b / 12.92 : Math.pow((b + 0.055) / 1.055, 2.4);
  return 0.2126 * lr + 0.7152 * lg + 0.0722 * lb;
}

/** WCAG 对比度 (1.0 ~ 21.0) */
export function contrastRatio(a: string, b: string): number {
  const la: number = relativeLuminance(a);
  const lb: number = relativeLuminance(b);
  const hi: number = Math.max(la, lb);
  const lo: number = Math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/** 对齐 Chromium GetToolbarTopSeparatorColor()：朝对比方向混帧色直到达到 2.0 对比度 */
function frameContrastColor(frame: string, targetRatio: number, startAlpha: number): string {
  const lum: number = relativeLuminance(frame);
  // 帧亮则压暗、帧暗则提亮；极端明暗时反向，保证可达目标对比度。
  let toward: string = lum > 0.5 ? '#000000' : '#FFFFFF';
  let alpha: number = startAlpha;
  let out: string = mixHex(frame, toward, alpha);
  if (contrastRatio(out, frame) < targetRatio) {
    toward = toward === '#000000' ? '#FFFFFF' : '#000000';
    alpha = startAlpha;
    while (alpha <= 0.75 && contrastRatio(mixHex(frame, toward, alpha), frame) < targetRatio) {
      alpha += 0.04;
    }
    out = mixHex(frame, toward, alpha);
  }
  return out;
}

/**
 * Chromium 标签栏配色核心规则（material_tab_strip_color_mixer.cc / tab_strip_color_mixer.cc）：
 *   kColorTabBackgroundActiveFrameActive   = kColorToolbar（活动标签与工具栏同色，连成一体）
 *   kColorTabBackgroundInactiveFrameActive = kColorSysHeader（非活动标签用独立帧色，一眼可辨）
 *   kColorTabBackgroundInactiveHoverFrameActive = 40% blend toward active
 *   kColorTabForegroundActiveFrameActive   = kColorSysOnSurface（高对比）
 *   kColorTabForegroundInactiveFrameActive = BlendForMinContrast(..., >= 4.5)
 */
export function resolveBrowserTheme(frameHex: string, incognito: boolean,
  darkScheme: boolean = false): BrowserTheme {
  if (darkScheme) {
    // Chromium 深色外观：kColorSysHeader=kColorSysSurfaceDim，工具栏/活动标签=kColorSysSurface
    const frame: string = '#202124';
    const toolbar: string = '#35363A';
    return {
      frame: frame,
      toolbar: toolbar,
      activeFg: '#E8EAED',
      inactiveFg: '#BDC1C6',
      inactiveHoverBg: mixHex(frame, toolbar, 0.45),
      buttonBg: mixHex(frame, toolbar, 0.25),
      topSeparator: '#4A4D51',
      tabDivider: '#3C4043',
      dark: true
    };
  }
  const frame: string = incognito ? '#2B2C33' : frameHex;
  // 工具栏保持白色：功能页/地址栏/工具图标均按浅色工具栏设计，切主题色不会导致图标不可读。
  const toolbar: string = '#FFFFFF';
  const dark: boolean = relativeLuminance(frame) < 0.32;
  const activeFg: string = '#1A1A1A';
  const inactiveFg: string = dark ? '#E8EAED' : '#3C4043';
  const inactiveHoverBg: string = mixHex(frame, toolbar, 0.4);
  const buttonBg: string = mixHex(frame, toolbar, dark ? 0.14 : 0.35);
  const topSeparator: string = frameContrastColor(frame, 2.0, 0.14);
  const tabDivider: string = frameContrastColor(frame, 1.45, 0.10);
  return {
    frame: frame,
    toolbar: toolbar,
    activeFg: activeFg,
    inactiveFg: inactiveFg,
    inactiveHoverBg: inactiveHoverBg,
    buttonBg: buttonBg,
    topSeparator: topSeparator,
    tabDivider: tabDivider,
    dark: dark
  };
}
