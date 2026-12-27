/**
 * 页内查找：ArkWeb 里 window.find() 在多数页面恒返回 false，
 * 这里改为自己遍历文本节点包 <mark>，返回真实命中数并可逐条定位。
 */
export function findEngineScript(): string {
  return `(function(){
    if (window.__khFind && window.__khFind.ready) { return JSON.stringify({ready:true}); }
    var marks = [];
    var current = -1;
    function unwrap() {
      for (var i = 0; i < marks.length; i++) {
        var m = marks[i];
        if (m.parentNode) {
          var t = document.createTextNode(m.textContent || '');
          m.parentNode.replaceChild(t, m);
        }
      }
      marks = [];
      current = -1;
    }
    function paint() {
      for (var i = 0; i < marks.length; i++) {
        marks[i].style.background = i === current ? '#ffb300' : '#ffe08a';
        marks[i].style.outline = i === current ? '2px solid #e69200' : 'none';
        marks[i].style.borderRadius = '2px';
        marks[i].style.color = 'inherit';
      }
    }
    function mark(q) {
      unwrap();
      if (!q) { return JSON.stringify({count:0, current:-1}); }
      var low = q.toLowerCase();
      var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
        acceptNode: function (n) {
          var p = n.parentElement;
          if (!p) { return NodeFilter.FILTER_REJECT; }
          var tag = p.tagName;
          if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'NOSCRIPT' || tag === 'TEXTAREA' ||
              p.isContentEditable || p.getAttribute('data-kh-find')) { return NodeFilter.FILTER_REJECT; }
          var v = n.nodeValue || '';
          return v.toLowerCase().indexOf(low) >= 0 ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT;
        }
      });
      var nodes = [];
      while (walker.nextNode() && nodes.length < 400) { nodes.push(walker.currentNode); }
      for (var i = 0; i < nodes.length && marks.length < 600; i++) {
        var node = nodes[i];
        var text = node.nodeValue || '';
        var lower = text.toLowerCase();
        var frag = document.createDocumentFragment();
        var pos = 0;
        var idx = -1;
        while ((idx = lower.indexOf(low, pos)) >= 0) {
          if (idx > pos) { frag.appendChild(document.createTextNode(text.substring(pos, idx))); }
          var m = document.createElement('mark');
          m.setAttribute('data-kh-find', '1');
          m.textContent = text.substring(idx, idx + q.length);
          frag.appendChild(m);
          marks.push(m);
          pos = idx + q.length;
          if (marks.length >= 600) { break; }
        }
        if (pos === 0) { continue; }
        if (pos < text.length) { frag.appendChild(document.createTextNode(text.substring(pos))); }
        if (node.parentNode) { node.parentNode.replaceChild(frag, node); }
      }
      current = marks.length > 0 ? 0 : -1;
      paint();
      if (current >= 0 && marks[current].scrollIntoView) {
        marks[current].scrollIntoView({ block: 'center', behavior: 'smooth' });
      }
      return JSON.stringify({ count: marks.length, current: current });
    }
    function next(delta) {
      if (marks.length === 0) { return JSON.stringify({count:0, current:-1}); }
      current = (current + delta + marks.length) % marks.length;
      paint();
      if (marks[current].scrollIntoView) {
        marks[current].scrollIntoView({ block: 'center', behavior: 'smooth' });
      }
      return JSON.stringify({ count: marks.length, current: current });
    }
    function clear() { unwrap(); return JSON.stringify({count:0, current:-1}); }
    window.__khFind = { ready: true, mark: mark, next: next, clear: clear };
    return JSON.stringify({ready:true});
  })();`;
}

/** 输入变化后重新标记；q 为已 JSON 字符串化的关键词 */
export function findMarkScript(qJson: string): string {
  return 'window.__khFind && window.__khFind.mark(' + qJson + ')';
}

export function findNextScript(delta: number): string {
  return 'window.__khFind && window.__khFind.next(' + delta.toString() + ')';
}

export function findClearScript(): string {
  return 'window.__khFind && window.__khFind.clear()';
}
