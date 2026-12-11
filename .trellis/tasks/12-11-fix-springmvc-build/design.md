# Technical Design — 修复 SpringMVC 文档构建报错并本地化图片

## Problem decomposition

VitePress 的 Markdown 渲染管线是 `markdown-it → HTML → Vue SFC 模板 → @vue/compiler-sfc`。此外文档还含一个重复章节 banner（同一 URL 出现 38 次）需先删除。语雀导出的内容里有两类标记在 markdown-it 阶段被原样保留为 HTML，到 Vue 编译阶段才失败：

1. 裸 XML 标签（`<servlet-name>` 等）在正文段落里被 Vue 当成组件起始标签，但没有结束标签 → `Element is missing end tag`。
2. `<font ...>text␠␠\n</font>` 这种「开标签 + 硬换行 + 闭标签」被 markdown-it 拆成两个段落，闭标签落到 `</p>` 之后 → `Invalid end tag`。

配置层 `isCustomElement` 只解决「未知标签被当组件」的问题，解决不了「未闭合」和「跨段落闭标签」，所以必须改文档源文本。

## Boundaries

- **只允许改 `docs/java/SpringMVC.md`** 与新增 `docs/public/images/springmvc/*`。
- 不修改 `config.mjs`、`README.md`、`deploy.sh`、`scripts/export-images.mjs`。
- 围栏代码块（以 ``` 开头的行，成对切换）内的任何文本都不动——里面大量 XML/Java 示例是合法内容。

## Fix strategy (validated)

### R0. 删除重复 banner 图（最先执行）
遍历所有行，凡整行是 `<img src="...1757681056420-39d1bc52-55fe-4f3b-8183-b4d7ba79b166.jpeg"...>` 的（38 处）直接删除该整行，不做替换、不保留占位空行。执行在 A/B/C 之前，避免把要删的图下载下来。已确认 38 处均独占整行且均为 `<img ` 开头，删除不影响代码块（代码块内无该 URL）。

### A. 裸 XML 标签转义
遍历文档行，维护 `inFence` 状态；仅在 `!inFence` 的行上，把以下标签用反引号包成行内代码：

```
servlet-name, init-param, load-on-startup,
mvc:view-controller, mvc:annotation-driven, mvc:resources
```

正则需同时匹配开/闭/自闭合形式：`<tag>`、`</tag>`、`<tag/>`。
- 选择内联代码而非 HTML 实体（`&lt;`）：反引号是 Markdown 原生写法，渲染结果与原意（展示标签名）一致，且不引入额外 HTML。
- 已验证：`node` 脚本模拟该替换 + Vue `compileTemplate` → 错误从 10 降到 8（只剩 font 类）。

### B. font 跨行修复
在转义后的文本上，匹配：

```
(<font style="color:rgb\(15, 17, 21\);">)  \n(</font>)
```

替换为 `$1<br/>$2`，即把「两个空格 + 换行」换成 `<br/>`，保留换行视觉效果，同时让闭标签留在同一段落内。
- 仅命中 5682/5687/5692/5697 四处 Q&A 块；其他 `<font>` 用法不动。
- 已验证：A + B 之后 `compileTemplate` 错误数为 0。

### C. 图片本地化
复用 `scripts/export-images.mjs`：

```bash
npm run export:images -- --file docs/java/SpringMVC.md
```

- 脚本按文档文件名推导输出目录 `docs/public/images/springmvc/`，站点路径前缀 `/images/springmvc/`，与 `Spring.md → spring/` 的既有约定一致。
- 脚本下载时不带 Referer 头，规避语雀防盗链；按 URL 文件名去重（R0 删除后 159 个引用 → 157 个文件）；自带图片签名校验与重试。
- 脚本默认会重写 Markdown 中的 `src`，无需手工改 159 处。
- 执行顺序：**先做 R0 删除 + A+B 文本修复，再跑 C**。这样脚本重写 src 时基于已修复的文档，一次落盘。

## Data flow

```
SpringMVC.md (语雀原件)
   │
   ├─ R0 删除 38 行 banner <img>（Node 脚本）
   │
   ├─ A+B 文本修复（Node 脚本，fence-aware）→ 中间态（内存/临时文件）
   │
   ├─ C export-images.mjs → 写 docs/public/images/springmvc/ + 重写 src
   │
   └─ 写回 docs/java/SpringMVC.md
          │
          ├─ compileTemplate 校验（0 错误）
          └─ npx vitepress build docs（成功）
```

## Compatibility / risk

- **风险：脚本替换误伤代码块。** 缓解：A 严格用 fence 状态机跳过代码块；B 的正则只匹配带硬换行的特定 font 开标签；C 只匹配 `<img src=...>`。
- **风险：图片下载失败或部分 403。** 缓解：脚本有重试与签名校验；若个别 URL 失败，报告具体 URL 而不是静默跳过，再决定处理。
- **风险：用户未提交改动被覆盖。** 缓解：只写 `SpringMVC.md` 和新增图片目录；提交时把用户的 dirty 文件单列，不纳入本次提交。
- **回滚点**：修改前把原 `SpringMVC.md` 备份到任务目录 `research/SpringMVC.md.before`，必要时可 `cp` 还原。

## Validation commands

```bash
# 1. Vue 编译错误数（应为 0）
node --input-type=module -e "...compileTemplate..."   # 见 implement.md

# 2. 完整构建
cd /Users/churui/Documents/blog && npx vitepress build docs

# 3. 图片引用核对（R0 删除 38 处 banner 后）
grep -o '1757681056420-39d1bc52' docs/java/SpringMVC.md | wc -l  # 期望 0
grep -o 'cdn.nlark.com/yuque' docs/java/SpringMVC.md | wc -l   # 期望 0
grep -o '/images/springmvc/' docs/java/SpringMVC.md | wc -l    # 期望 159

# 4. 变更范围
git diff --stat && git status --porcelain
```
