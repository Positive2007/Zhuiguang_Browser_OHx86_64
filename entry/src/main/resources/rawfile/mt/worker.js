// 离线翻译引擎 Worker（正式版）
// 引擎只实例化一次；模型加载一次后常驻，后续多次 translate 复用同一个 service。
var seq = 0;
var mod = null;
var service = null;
var savedModel = null;

function say(msg, ok, kind, translation, id) {
  postMessage({
    msg: '[' + (++seq) + '] ' + msg,
    ok: !!ok,
    done: false,
    kind: kind || null,
    translation: translation || null,
    id: typeof id === 'number' ? id : -1
  });
}
say('worker 脚本已加载', true);

self.onmessage = async function (e) {
  var cmd = e.data.cmd;

  if (cmd === 'init') {
    try {
      say('收到 wasm ' + e.data.wasm.byteLength + ' 字节', true);
      var factory;
      try {
        factory = eval(e.data.glue + '\n;createBergamotModule;');
      } catch (err) {
        say('eval 胶水异常: ' + err.message, false);
        return;
      }
      if (typeof factory !== 'function') {
        say('无工厂函数', false);
        return;
      }
      mod = await factory({
        wasmBinary: e.data.wasm,
        printErr: function (s) { say('[wasm-err] ' + s, false); }
      });
      say('WASM 引擎实例化成功', true, 'engineReady');
    } catch (err) {
      say('init 异常: ' + (err && err.message ? err.message : String(err)), false);
    }
    return;
  }

  if (cmd === 'loadModel') {
    try {
      say('loadModel: model=' + e.data.model.byteLength, true);
      function aligned(buf) {
        var mem = new mod.AlignedMemory(buf.byteLength, 256);
        mem.getByteArrayView().set(new Uint8Array(buf));
        return mem;
      }
      var modelMem = aligned(e.data.model);
      var shortlistMem = aligned(e.data.lex);
      var vocabs = new mod.AlignedMemoryList();
      vocabs.push_back(aligned(e.data.srcVocab));
      vocabs.push_back(aligned(e.data.trgVocab));
      say('内存对齐完成(256)', true);
      savedModel = new mod.TranslationModel(e.data.config, modelMem, shortlistMem, vocabs, null);
      say('模型构建成功', true);
      service = new mod.BlockingService({ cacheSize: 0 });
      say('翻译服务就绪', true, 'modelReady');
    } catch (err) {
      say('loadModel 异常: ' + (err && err.message ? err.message : String(err)), false);
    }
    return;
  }

  if (cmd === 'translate') {
    try {
      if (!service) {
        say('模型尚未就绪', false, 'translated', '', e.data.id);
        return;
      }
      var input = new mod.VectorString();
      input.push_back(e.data.text);
      var opts = new mod.VectorResponseOptions();
      opts.push_back({ alignment: false, html: false, qualityScores: false });
      var resp = service.translate(modelRef(), input, opts);
      var result = resp.get(0).getTranslatedText();
      say('翻译完成', true, 'translated', result, e.data.id);
    } catch (err) {
      say('translate 异常: ' + (err && err.message ? err.message : String(err)),
        false, 'translated', '', e.data.id);
    }
    return;
  }
};

function modelRef() { return savedModel; }
