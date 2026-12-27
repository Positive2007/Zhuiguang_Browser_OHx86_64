/**
 * PDF 页码筛选（打印预览「页面范围」真实落实）。
 * ArkWeb createPdf() 只输出整页 PDF，无页面范围参数；本工具直接对 Skia 生成的
 * 传统 xref 表 PDF 做对象级子集：保留选中页及其递归引用的资源对象，重建 /Pages、
 * /Catalog 与 xref，二进制流字节原样拷贝，不重新编码。
 * 若内核改用对象流（/ObjStm）等不支持的结构，返回 ok=false 由调用方降级为全页。
 */

export interface PdfSubsetResult {
  ok: boolean;
  data: Uint8Array;
  pages: number;
  selected: number;
  error: string;
}

interface PdfObj {
  num: number;
  start: number;
  end: number;
}

function latin1Of(bytes: Uint8Array): string {
  const parts: string[] = [];
  for (let i: number = 0; i < bytes.length; i++) {
    parts.push(String.fromCharCode(bytes[i]));
  }
  return parts.join('');
}

function bytesOf(text: string): Uint8Array {
  const out: Uint8Array = new Uint8Array(text.length);
  for (let i: number = 0; i < text.length; i++) {
    out[i] = text.charCodeAt(i) & 0xFF;
  }
  return out;
}

/** 收集字典片段中形如 "12 0 R" 的对象引用（不含 stream 二进制区） */
function collectRefs(dict: string): number[] {
  const out: number[] = [];
  const re: RegExp = /(\d+)\s+\d+\s+R/g;
  let m: RegExpExecArray | null = re.exec(dict);
  while (m !== null) {
    const n: number = parseInt(m[1], 10);
    if (out.indexOf(n) < 0) { out.push(n); }
    m = re.exec(dict);
  }
  return out;
}

/** 取对象字典部分（不含 stream 二进制数据） */
function dictPart(body: string): string {
  const s: number = body.indexOf('stream');
  return s >= 0 ? body.substring(0, s) : body;
}

/** 解析 start..end 区间内的间接对象，跳过 stream 二进制以准确定位 endobj */
function parseObjects(raw: string): Map<number, PdfObj> {
  const objs: Map<number, PdfObj> = new Map<number, PdfObj>();
  const re: RegExp = /(\d+)\s+\d+\s+obj\b/g;
  let m: RegExpExecArray | null = re.exec(raw);
  while (m !== null) {
    const num: number = parseInt(m[1], 10);
    const start: number = m.index;
    const bodyStart: number = m.index + m[0].length;
    const nextObj: RegExpExecArray | null = re.exec(raw);
    const limit: number = nextObj !== null ? nextObj.index : raw.length;
    const slice: string = raw.substring(bodyStart, limit);
    const endobjIdx: number = slice.indexOf('endobj');
    if (endobjIdx < 0) {
      m = nextObj;
      continue;
    }
    let end: number = bodyStart + endobjIdx + 6;
    const streamIdx: number = slice.indexOf('stream');
    // 仅有真正的数据流关键字（stream\r\n / stream\n）才需要跳过二进制
    if (streamIdx >= 0 && endobjIdx > streamIdx && /stream\r?\n/.test(slice.substring(streamIdx, streamIdx + 10))) {
      const eol: RegExpExecArray | null = /stream\r?\n/.exec(slice.substring(streamIdx, streamIdx + 10));
      const dataStart: number = bodyStart + streamIdx + (eol ? eol[0].length : 6);
      const lenMatch: RegExpExecArray | null = /\/Length\s+(\d+)\b/.exec(slice.substring(0, streamIdx));
      let dataEnd: number = -1;
      if (lenMatch !== null) {
        dataEnd = dataStart + parseInt(lenMatch[1], 10);
        const tail: number = raw.indexOf('endobj', dataEnd);
        if (tail >= 0 && tail < limit) { end = tail + 6; }
      } else {
        const es: number = raw.indexOf('endstream', dataStart);
        const tail: number = es >= 0 ? raw.indexOf('endobj', es + 9) : -1;
        if (tail >= 0 && tail < limit) { end = tail + 6; }
      }
    }
    objs.set(num, { num: num, start: start, end: end });
    m = nextObj;
  }
  return objs;
}

/** 解析 "1-3,5,8-" 返回升序去重的 1-based 页码 */
function parsePageRanges(spec: string, total: number): number[] {
  const out: number[] = [];
  const parts: string[] = spec.split(',');
  for (const p of parts) {
    const t: string = p.trim();
    if (t.length === 0) { continue; }
    const dash: number = t.indexOf('-');
    if (dash < 0) {
      const n: number = parseInt(t, 10);
      if (!isNaN(n) && n >= 1 && n <= total && out.indexOf(n) < 0) { out.push(n); }
    } else {
      const a: number = parseInt(t.substring(0, dash), 10);
      const right: string = t.substring(dash + 1).trim();
      const b: number = right.length > 0 ? parseInt(right, 10) : total;
      if (!isNaN(a) && !isNaN(b) && a >= 1 && b >= a) {
        const hi: number = Math.min(b, total);
        for (let n: number = a; n <= hi; n++) {
          if (out.indexOf(n) < 0) { out.push(n); }
        }
      }
    }
  }
  out.sort((x: number, y: number) => x - y);
  return out;
}

/** 深度优先遍历 /Pages 树，按阅读顺序收集 /Type /Page 叶子对象号 */
function collectLeafPages(
  objNum: number,
  objs: Map<number, PdfObj>,
  raw: string,
  visited: Set<number>,
  depth: number
): number[] {
  if (depth > 16 || visited.has(objNum)) { return []; }
  visited.add(objNum);
  const obj: PdfObj | undefined = objs.get(objNum);
  if (!obj) { return []; }
  const dict: string = dictPart(raw.substring(obj.start, obj.end));
  if (/\/Type\s*\/Page\b/.test(dict)) { return [objNum]; }
  const kids: RegExpExecArray | null = /\/Kids\s*\[([^\]]*)\]/.exec(dict);
  if (!kids) { return []; }
  const refs: number[] = collectRefs(kids[1]);
  const out: number[] = [];
  for (const ref of refs) {
    const sub: number[] = collectLeafPages(ref, objs, raw, visited, depth + 1);
    for (const n of sub) { out.push(n); }
  }
  return out;
}

export function subsetPdfPages(bytes: Uint8Array, ranges: string): PdfSubsetResult {
  const fail: PdfSubsetResult = { ok: false, data: bytes, pages: 0, selected: 0, error: '' };
  if (bytes.length === 0 || ranges.trim().length === 0) { return fail; }
  const raw: string = latin1Of(bytes);
  if (raw.indexOf('/ObjStm') >= 0 || raw.indexOf('/Type /XRef') >= 0) {
    fail.error = 'PDF 使用压缩对象流，无法筛选页码';
    return fail;
  }
  const objs: Map<number, PdfObj> = parseObjects(raw);
  if (objs.size === 0) { fail.error = '无法解析 PDF 对象表'; return fail; }
  let catalogNum: number = -1;
  objs.forEach((obj: PdfObj) => {
    if (catalogNum >= 0) { return; }
    const dict: string = dictPart(raw.substring(obj.start, obj.end));
    if (/\/Type\s*\/Catalog\b/.test(dict)) { catalogNum = obj.num; }
  });
  if (catalogNum < 0) { fail.error = '未找到 PDF 目录对象'; return fail; }
  const catDict: string = dictPart(raw.substring(objs.get(catalogNum)!.start, objs.get(catalogNum)!.end));
  const pagesMatch: RegExpExecArray | null = /\/Pages\s+(\d+)\s+\d+\s+R/.exec(catDict);
  if (!pagesMatch) { fail.error = '未找到 PDF 页面树'; return fail; }
  const allPages: number[] = collectLeafPages(parseInt(pagesMatch[1], 10), objs, raw, new Set<number>(), 0);
  if (allPages.length === 0) { fail.error = '未找到 PDF 页面'; return fail; }
  const want: number[] = parsePageRanges(ranges, allPages.length);
  if (want.length === 0) { fail.error = '页码范围无效'; return fail; }
  const chosen: number[] = [];
  for (const p of want) { chosen.push(allPages[p - 1]); }
  if (chosen.length === allPages.length) {
    return { ok: true, data: bytes, pages: allPages.length, selected: chosen.length, error: '' };
  }
  // 递归收集选中页的资源；剔除 /Parent 以免把整棵旧页面树拉回来
  const chosenSet: Set<number> = new Set<number>(chosen);
  const keep: Set<number> = new Set<number>();
  const queue: number[] = chosen.slice();
  while (queue.length > 0) {
    const n: number = queue.pop()!;
    if (keep.has(n)) { continue; }
    const obj: PdfObj | undefined = objs.get(n);
    if (!obj) { continue; }
    keep.add(n);
    const body: string = raw.substring(obj.start, obj.end);
    const refs: number[] = collectRefs(dictPart(body));
    for (const r of refs) {
      if (!keep.has(r) && !chosenSet.has(r)) { queue.push(r); }
    }
  }
  let maxNum: number = catalogNum;
  objs.forEach((_v: PdfObj, k: number) => { if (k > maxNum) { maxNum = k; } });
  const newPagesNum: number = maxNum + 1;
  const newCatNum: number = maxNum + 2;
  const kidsStr: string = chosen.map((n: number) => n.toString() + ' 0 R').join(' ');
  const newPages: string = newPagesNum.toString() + ' 0 obj\n<< /Type /Pages /Kids [' +
    kidsStr + '] /Count ' + chosen.length.toString() + ' >>\nendobj\n';
  const newCatalog: string = newCatNum.toString() + ' 0 obj\n' +
    catDict.replace(/\/Pages\s+\d+\s+\d+\s+R/, '/Pages ' + newPagesNum.toString() + ' 0 R') +
    '\nendobj\n';
  const headerEnd: number = raw.indexOf('\n');
  const header: string = headerEnd > 0 ? raw.substring(0, headerEnd + 1) : '%PDF-1.4\n';
  const chunks: string[] = [header];
  const offsets: Map<number, number> = new Map<number, number>();
  let pos: number = bytesOf(header).length;
  const nums: number[] = Array.from(keep);
  nums.sort((a: number, b: number) => a - b);
  for (const n of nums) {
    const obj: PdfObj | undefined = objs.get(n);
    if (!obj) { continue; }
    offsets.set(n, pos);
    let body: string = raw.substring(obj.start, obj.end);
    if (chosenSet.has(n)) {
      // 只清掉字典中的 /Parent，不动 stream 内字节
      const cut: number = body.indexOf('stream');
      if (cut >= 0) {
        body = body.substring(0, cut).replace(/\/Parent\s+\d+\s+\d+\s+R/g, '') + body.substring(cut);
      } else {
        body = body.replace(/\/Parent\s+\d+\s+\d+\s+R/g, '');
      }
    }
    chunks.push(body, '\n');
    pos += bytesOf(body).length + 1;
  }
  offsets.set(newPagesNum, pos);
  chunks.push(newPages);
  pos += bytesOf(newPages).length;
  offsets.set(newCatNum, pos);
  chunks.push(newCatalog);
  pos += bytesOf(newCatalog).length;
  const size: number = newCatNum + 1;
  let xref: string = 'xref\n0 ' + size.toString() + '\n0000000000 65535 f \n';
  for (let n: number = 1; n < size; n++) {
    const off: number | undefined = offsets.get(n);
    if (off === undefined) {
      xref += '0000000000 65535 f \n';
    } else {
      const s: string = off.toString();
      xref += '0'.repeat(10 - s.length) + s + ' 00000 n \n';
    }
  }
  xref += 'trailer\n<< /Size ' + size.toString() + ' /Root ' + newCatNum.toString() +
    ' 0 R >>\nstartxref\n' + pos.toString() + '\n%%EOF\n';
  chunks.push(xref);
  return {
    ok: true,
    data: bytesOf(chunks.join('')),
    pages: allPages.length,
    selected: chosen.length,
    error: ''
  };
}
