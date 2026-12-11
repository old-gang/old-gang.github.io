# Implementation Plan — 修复 SpringMVC 文档构建报错并本地化图片

## Pre-flight

1. 备份原文件：`cp docs/java/SpringMVC.md .trellis/tasks/12-11-fix-springmvc-build/research/SpringMVC.md.before`
2. 确认当前 dirty 文件清单（`git status --porcelain`），记录用户自己的改动：
   `docs/.vitepress/config.mjs`、`README.md`、`deploy.sh`（不纳入本次写操作与提交）。

## Ordered checklist

### Step 1 — 删除重复 banner 图（R0，最先执行）
在同一次性 Node 脚本里，先过滤行：凡整行匹配 `<img src="https://cdn.nlark.com/yuque/.../1757681056420-39d1bc52-55fe-4f3b-8183-b4d7ba79b166.jpeg"` 的（38 处，均已确认独占整行、代码块内无此 URL），整行删除（不保留空行）。

验收：脚本输出「banner 删除 38 行」，banner URL 引用数归 0。

### Step 2 — 文本修复（裸标签 + font 换行）
继续在同一脚本里处理已删 banner 的文本：

1. 按 `\n` 分行。
2. `inFence` 状态机：遇到以 ``` 开头的行切换。`inFence` 为 true 时原样输出。
3. `!inFence` 的行：正则替换
   `(<\/?(?:servlet-name|init-param|load-on-startup|mvc:view-controller|mvc:annotation-driven|mvc:resources)\s*\/?>)`
   → `` `$1` ``（反引号包裹）。
4. 全部行 join 后，替换
   `(<font style="color:rgb\(15, 17, 21\);">)  \n(</font>)` → `$1<br/>$2`。
5. 写回 `docs/java/SpringMVC.md`。

验收：脚本输出的统计为「裸标签替换 ~16 处、font 修复 4 处」，`git diff` 只包含 banner 删除 + 这两类变化。

### Step 3 — 图片本地化
```bash
cd /Users/churui/Documents/blog
npm run export:images -- --file docs/java/SpringMVC.md
```
- 预期：`docs/public/images/springmvc/` 新增 157 个文件；文档里 159 处 `src` 改为 `/images/springmvc/...`。
- 若脚本报个别下载失败：记录 URL，重跑一次（`--retries 10`）；仍失败则向用户报告，不静默跳过。

### Step 4 — 校验
```bash
# Vue 编译 0 错误
node --input-type=module - <<'JS'
import fs from 'fs'
import { createMarkdownRenderer } from 'vitepress'
import { compileTemplate } from '@vue/compiler-sfc'
const md = await createMarkdownRenderer(process.cwd(), {})
const html = md.render(fs.readFileSync('docs/java/SpringMVC.md','utf-8'))
const r = compileTemplate({ source: html, filename:'SpringMVC.md', id:'x', compilerOptions:{ isCustomElement:t=>t==='font' } })
console.log('errors:', r.errors.length)
r.errors.forEach(e=>console.log(' -', e.message, '@', e.loc?.start?.line))
JS

# 完整构建
npx vitepress build docs

# 引用与文件数
echo "banner refs: $(grep -o '1757681056420-39d1bc52' docs/java/SpringMVC.md | wc -l | tr -d ' ')"   # 期望 0
echo "remote refs: $(grep -o 'cdn.nlark.com/yuque' docs/java/SpringMVC.md | wc -l | tr -d ' ')"   # 期望 0
echo "local refs:  $(grep -o '/images/springmvc/' docs/java/SpringMVC.md | wc -l | tr -d ' ')"    # 期望 159
echo "local files: $(ls docs/public/images/springmvc | wc -l | tr -d ' ')"                        # 期望 157
```

### Step 5 — 变更范围核对
- `git diff -- docs/java/SpringMVC.md` 抽查：banner 行删除、裸标签、font、图片 src 四类变化，无其他。
- `git status --porcelain`：确认只新增 `docs/public/images/springmvc/` 与修改 `SpringMVC.md`，用户的 dirty 文件未被触碰。

## Rollback points

- 所有文本修复（含 banner 删除）前备份在 `research/SpringMVC.md.before`，可 `cp` 还原。
- 图片本地化若失败，删除 `docs/public/images/springmvc/`（此时该目录为本次新建，安全）并从备份恢复 Markdown。

## Follow-up checks before `task.py start`

- 确认 design.md / implement.md / prd.md 都已写好并经用户批准（R0 已同步入 design/implement）。
- 确认 jsonl 已填入真实 spec/research 条目（sub-agent 平台要求）。
- 确认用户已知晓会改动 SpringMVC.md 并：删除 38 处 banner 图、新增约 157 个图片文件。
