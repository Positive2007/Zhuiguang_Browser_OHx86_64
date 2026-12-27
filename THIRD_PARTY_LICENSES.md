# 第三方许可与参考声明

本项目自身代码以 **Apache-2.0** 发布（见 `LICENSE`）。下列第三方组件、资源与设计参考保留各自原有许可，不因本项目许可而改变。

## 1. Chromium（设计/算法参考，BSD-3-Clause）

本项目在 Omnibox 候选打分、内联补全、书签拖拽落点、图标缓存策略、打印预设等方面参考了 Chromium 开源实现的公开源码与算法。Chromium 主要源码以 BSD-3-Clause 发布：

```
Copyright (c) 2011-2026 The Chromium Authors. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

   * Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.
   * Redistributions in binary form must reproduce the above
copyright notice, this list of conditions and the following disclaimer
in the documentation and/or other materials provided with the
distribution.
   * Neither the name of Google Inc. nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## 2. uBlock Origin 过滤规则（`entry/src/main/resources/rawfile/ublock/`）

规则数据来自 uBlock Origin 官方 CRX 自带的 EasyList、EasyPrivacy、uBO filters、UrlHaus 等列表，经 `tools/build_ublock_assets.py` 预编译为纯文本规则文件（`net.txt`、`cosmetic.txt`、`psl.txt`、`hosts.txt`、`stats.json`）。

- 项目主页：https://github.com/gorhill/uBlock
- 各上游列表的版权与许可分别归 EasyList、EasyPrivacy、uBlock Origin 与 UrlHaus 维护者所有；其中过滤规则列表多以 GPL-3.0 / CC-BY-SA 或各自声明发布，作为数据资源随本项目分发时请遵循上游列表的署名与许可要求。
- 本项目未使用 uBlock Origin 的 JavaScript 引擎源码，仅使用其公开规则数据并以自研 ArkTS 规则引擎解析。

## 3. Bergamot Translator 离线翻译（`entry/src/main/resources/rawfile/mt/`）

- 项目主页：https://github.com/mozilla/bergamot-translator
- 包含 WASM/JS 运行时与 en→zh int8 模型，版权归 Mozilla 及 Bergamot 贡献者。
- 运行时主要依 MPL-2.0 发布，模型权重依其各自许可（如 CC0 / Apache-2.0）发布；分发时请保留相应版权与许可声明。

## 4. 系统组件

本项目依赖 KaihongOS / OpenHarmony 系统提供的 ArkWeb（Chromium 内核）、ArkUI、CoreFileKit、Print 等 API，这些组件依系统厂商许可提供，不属于本仓库源码。

---

如你对某一具体文件/资源的许可归属有疑问，请通过仓库 Issue 提出，我们会补充对应声明。
