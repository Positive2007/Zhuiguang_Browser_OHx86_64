/**
 * CRX3 清单读取器。
 *
 * 观星的「确认扩展权限」弹窗内容来自浏览器读到的扩展 manifest。
 * 本项目下载的是官方 CRX 直链，CRX3 头里的 signed_header_data → CrxManifest →
 * manifest_json 就是原始 manifest.json。这里只做只读解析，不执行 CRX 内任何代码。
 *
 * 边界：官方直链当前返回 CRX3；CRX2 老包无法稳定解出时返回空清单，UI 会明确显示
 * "按内核状态确认"，不会编造权限项。
 */
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

export interface CrxManifestInfo {
  name: string;
  version: string;
  description: string;
  permissions: string[];
  hostPermissions: string[];
}

interface ManifestJson {
  name?: string;
  version?: string;
  description?: string;
  permissions?: string[];
  host_permissions?: string[];
}

interface VarintResult {
  value: number;
  next: number;
}

function emptyInfo(): CrxManifestInfo {
  return { name: '', version: '', description: '', permissions: [], hostPermissions: [] };
}

function strOrEmpty(v: string | undefined): string {
  if (v === undefined || v === null) { return ''; }
  return v;
}

function readVarint(bytes: Uint8Array, pos: number): VarintResult {
  let result: number = 0;
  let shift: number = 0;
  let cursor: number = pos;
  while (cursor < bytes.length && shift < 35) {
    const b: number = bytes[cursor];
    cursor++;
    result += (b & 0x7f) * Math.pow(2, shift);
    if ((b & 0x80) === 0) {
      return { value: result, next: cursor };
    }
    shift += 7;
  }
  return { value: -1, next: cursor };
}

/** 在 protobuf 字节流里找指定字段号的 length-delimited 字段。 */
function findBytesField(bytes: Uint8Array, wantedField: number): Uint8Array | null {
  let pos: number = 0;
  while (pos < bytes.length) {
    const tagRes: VarintResult = readVarint(bytes, pos);
    if (tagRes.value < 0) { return null; }
    pos = tagRes.next;
    const field: number = Math.floor(tagRes.value / 8);
    const wire: number = tagRes.value % 8;

    if (wire === 0) {
      const skip: VarintResult = readVarint(bytes, pos);
      if (skip.value < 0) { return null; }
      pos = skip.next;
      continue;
    }
    if (wire === 1) {
      pos += 8;
      if (pos > bytes.length) { return null; }
      continue;
    }
    if (wire === 5) {
      pos += 4;
      if (pos > bytes.length) { return null; }
      continue;
    }
    if (wire !== 2) { return null; }

    const lenRes: VarintResult = readVarint(bytes, pos);
    if (lenRes.value < 0) { return null; }
    const start: number = lenRes.next;
    const end: number = start + lenRes.value;
    if (end > bytes.length) { return null; }
    if (field === wantedField) {
      return bytes.slice(start, end);
    }
    pos = end;
  }
  return null;
}

function readU32(bytes: Uint8Array, pos: number): number {
  if (pos + 4 > bytes.length) { return 0; }
  return bytes[pos] + bytes[pos + 1] * 256 + bytes[pos + 2] * 65536 + bytes[pos + 3] * 16777216;
}

/** 解析 CRX3 头里的 manifest_json，失败返回空清单（绝不编造权限）。 */
export function parseCrxManifestBuffer(buf: ArrayBuffer): CrxManifestInfo {
  const bytes: Uint8Array = new Uint8Array(buf);
  if (bytes.length < 16) { return emptyInfo(); }
  if (bytes[0] !== 0x43 || bytes[1] !== 0x72 || bytes[2] !== 0x32 || bytes[3] !== 0x34) {
    return emptyInfo();
  }
  const version: number = readU32(bytes, 4);
  const headerSize: number = readU32(bytes, 8);
  if (version !== 3 || headerSize <= 0 || 16 + headerSize > bytes.length) {
    return emptyInfo();
  }

  // CrxFileHeader.signed_header_data = field 10000
  const header: Uint8Array = bytes.slice(16, 16 + headerSize);
  const signedData: Uint8Array | null = findBytesField(header, 10000);
  if (signedData === null) { return emptyInfo(); }
  // SignedData.manifest = field 2
  const manifestProto: Uint8Array | null = findBytesField(signedData, 2);
  if (manifestProto === null) { return emptyInfo(); }
  // CrxManifest.manifest_json = field 2
  const manifestJsonBytes: Uint8Array | null = findBytesField(manifestProto, 2);
  if (manifestJsonBytes === null) { return emptyInfo(); }

  try {
    const decoder: util.TextDecoder = new util.TextDecoder('utf-8');
    const jsonText: string = decoder.decodeToString(manifestJsonBytes);
    const m: ManifestJson = JSON.parse(jsonText) as ManifestJson;
    const permissions: string[] = [];
    const hostPermissions: string[] = [];
    const perms: string[] | undefined = m.permissions;
    if (perms !== undefined) {
      for (const p of perms) {
        if (p.length > 0) { permissions.push(p); }
      }
    }
    const hosts: string[] | undefined = m.host_permissions;
    if (hosts !== undefined) {
      for (const h of hosts) {
        if (h.length > 0) { hostPermissions.push(h); }
      }
    }
    return {
      name: strOrEmpty(m.name),
      version: strOrEmpty(m.version),
      description: strOrEmpty(m.description),
      permissions: permissions,
      hostPermissions: hostPermissions
    };
  } catch (_e) {
    return emptyInfo();
  }
}

/** 从已落盘的 CRX 读取 manifest。沙箱文件 stat 正常；异常时返回空清单。 */
export function parseCrxManifestFile(path: string): CrxManifestInfo {
  if (path.length === 0) { return emptyInfo(); }
  try {
    const f: fileIo.File = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
    try {
      const size: number = fileIo.statSync(path).size;
      if (size <= 16 || size > 40 * 1024 * 1024) { return emptyInfo(); }
      const buf: ArrayBuffer = new ArrayBuffer(size);
      const n: number = fileIo.readSync(f.fd, buf, { offset: 0 });
      if (n <= 0) { return emptyInfo(); }
      return parseCrxManifestBuffer(buf.slice(0, n));
    } finally {
      fileIo.closeSync(f);
    }
  } catch (_e) {
    return emptyInfo();
  }
}
