# 修复 SpringMVC 文档构建报错并本地化图片

## Goal

让用户把从语雀复制的 `docs/java/SpringMVC.md` 放进博客后，`npm run dev` / `npm run build` 能正常启动和构建；同时把该文档引用的语雀 CDN 图片保存到仓库本地，避免语雀 Referer 防盗链导致线上图片 403 不展示。

## Background

- 用户从语雀复制 `docs/java/SpringMVC.md`（约 6381 行 / 272 KB）到项目，启动报错。
- 复现：`npx vitepress build docs` 在约 10 秒后失败：
  `[vite:vue] [plugin vite:vue] docs/java/SpringMVC.md (177:37): Element is missing end tag.`
- VitePress 把 Markdown 编译成 Vue 模板；语雀导出内容里有两类 Vue 无法解析的裸标签，共 10 个编译错误：
  1. **正文（非代码块）里的裸 XML 标签**（Vue 当作未闭合组件）：
     - 211: `<servlet-name>-servlet.xml`
     - 439: `<init-param>`
     - 441: `<load-on-startup>1</load-on-startup>`
     - 3026 / 3030 / 3032 / 3034 / 3057: `<mvc:view-controller>`
     - 3053 / 3057 / 3109: `<mvc:annotation-driven>`（含 `<mvc:annotation-driven/>`）
     - 3109: `<mvc:resources>`
  2. **跨行的 `<font>` 标签**：5682–5698 四个 Q&A 块里，`<font ...>` 后面跟两个空格的硬换行，下一行才是 `</font>`，markdown-it 在此断开段落，Vue 报 `Element is missing end tag` + `Invalid end tag`（共 8 个错误）。
- 已验证：仅改 VitePress 配置（扩展 `isCustomElement`）无效（仍有 10 个错误）；必须改文档内容。
- 图片现状：`SpringMVC.md` 有 198 个 `<img>` 标签，其中 197 个指向 `cdn.nlark.com/yuque/`，去重后 158 个唯一 URL；语雀 CDN 带博客 Referer 返回 403。`docs/public/images/spring/` 下已有 `Spring.md` 本地化图片，本项目已有 `scripts/export-images.mjs` 可复用。
- 重复 banner：URL `https://cdn.nlark.com/yuque/0/2025/jpeg/21376908/1757681056420-39d1bc52-55fe-4f3b-8183-b4d7ba79b166.jpeg`（尺寸 4308×288，章节装饰图）在文中出现 **38 次**，几乎每个章节标题下都有一张。用户 2026-12-11 确认：全部删除、不保留、不本地化。

## Requirements

### R0 — 删除重复章节 banner 图（用户 2026-12-11 新增，确认：全部 38 处删除）
- 删除 `docs/java/SpringMVC.md` 中所有引用 `https://cdn.nlark.com/yuque/0/2025/jpeg/21376908/1757681056420-39d1bc52-55fe-4f3b-8183-b4d7ba79b166.jpeg` 的整行 `<img>` 标签（共 38 处），保留其余文档内容不变。
- 该 URL 不本地化、不下载：`docs/public/images/springmvc/` 中不应产生这张图。
- 与 R2 的衔接：删除后再执行本地化，故 R2 的图片引用数与唯一文件数需相应减去该 URL 的 38 处引用（1 个唯一 URL）。
- 执行顺序：R0 删除在 R2 本地化之前完成，避免把将被删除的图片下载下来。

### R1 — 修复构建报错（用户确认：只修构建报错，不做无关内容改写）
- 将正文（代码块之外）的裸 XML 标签转义为行内代码，使 Vue 编译器不再将其当作元素：
  `<servlet-name>`、`<init-param>`、`<load-on-startup>`、`<mvc:view-controller>`、`<mvc:annotation-driven>`、`<mvc:resources>`。
- 修复 5682–5698 四个 Q&A 块中跨行的 `<font>` 标签：把硬换行改成 `<br/>` 保留视觉换行，同时让 `</font>` 与开标签处于同一段落。
- 代码块（``` 围栏内）内容一律不动；其余文档内容不动。

### R2 — 本地化语雀图片（用户确认：顺带做；数量以 R0 删除后为准）
- 把 `SpringMVC.md` 中剩余的 159 个语雀 CDN 图片下载到 `docs/public/images/springmvc/`，按 URL 文件名保存，相同 URL 只保留一份（157 个唯一文件；复用 `scripts/export-images.mjs` 的现有约定）。
- 仅把 `SpringMVC.md` 中这些图片的 `src` 改为 `/images/springmvc/<filename>`，保留标签其他属性。
- 不修改其他文档的图片引用；不改变图片内容或尺寸属性。
- R0 中被删除的 banner URL 不参与本地化。

## Acceptance Criteria

- [ ] `npx vitepress build docs` 成功，无 `Element is missing end tag` / `Invalid end tag` 报错。
  - **实际（2026-12-11）**：原编译报错已消除、compileTemplate 错误数 0；但构建在 dead-link 阶段因 22 个原文自带的 `http://localhost:8080/springmvc/...` 示例死链失败。用户决策：不处理（属 Out of Scope），详见 `research/decision-dead-links.md`。此条为唯一未达成项，用户已知悉并接受。
- [x] Vue 模板编译对 `SpringMVC.md` 的编译错误数为 0（用 compileTemplate 校验）。
- [x] `SpringMVC.md` 中 R0 指定的 banner URL 引用数为 0（38 处 `<img>` 标签全部删除）。
- [x] `SpringMVC.md` 不再有指向 `cdn.nlark.com/yuque/` 的图片引用；剩余的 159 个引用均指向 `/images/springmvc/` 本地路径。
- [x] 本地图片文件与引用一一对应：157 个唯一文件（不含被删的 banner 图），重复 URL 不产生重复文件，均为有效图片。
- [x] 文档中除 banner 图删除、裸标签转义、font 换行修复、图片 `src` 外无无关改动（`git diff --stat` 核对）。
- [x] `docs/.vitepress/config.mjs` 里之前已有的 SpringMVC 侧边栏条目未被破坏。

## Out of Scope

- 修改 VitePress 全局配置来规避文档里的非法标签（已验证无效，且会影响其他文档）。
- 本地化其他文档的外链图片。
- 调整全站图片样式、尺寸或图片处理配置。
- 改写语雀复制内容的表述、排版或结构。

## Notes

- R0（删除 38 处 banner 图）是用户 2026-12-11 明确新增的需求，属于对 Out of Scope 中"不改写文档结构"的唯二例外之一（另一为例外是 R1 的 font 换行修复）：只允许删除这 38 个整行 `<img>` 标签，不做其他结构改动。
- 用户已在 `config.mjs` 中手动加入 SpringMVC 侧边栏项（未提交），属于用户自己的改动，不要覆盖或回退。
- `README.md`、`deploy.sh` 也有用户未提交的改动，不要碰。
- 两个既有 in_progress 任务（`00-bootstrap-guidelines`、`11-24-localize-spring-images`）与本次修复无关，保持原样。
