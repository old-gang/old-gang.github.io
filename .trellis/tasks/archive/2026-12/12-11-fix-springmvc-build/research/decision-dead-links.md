# 决策记录：22 个 localhost 示例死链不处理

- 日期：2026-12-11
- 触发：文本修复与图片本地化完成后执行 `npx vitepress build docs`，编译错误已归零，但构建在 dead-link 检查阶段失败：`22 dead link(s) found`，全部为 `http://localhost:8080/springmvc/...` 示例接口 URL。
- 归因：这些 URL 是语雀原文自带的示例接口地址（备份 `research/SpringMVC.md.before` 中有 27 处，本次修改后仍为 27 处，未增未减）。原先被 `Element is missing end tag` 编译错误掩盖，编译修复后才暴露。非本次改动引入。

## 用户决策
保持现状，不处理。理由：核心目标（Vue 编译错误 0、图片本地化）已达成；dead link 属原文遗留问题，修复需改 `config.mjs`（用户未提交文件，prd 列为 Out of Scope）或改写语雀示例内容（同为 Out of Scope），不扩大任务范围。

## 验收实际结果
- `npx vitepress build docs`：**因 dead link 失败**（唯一未达成的验收项，用户已知悉并接受）。
- 无 `Element is missing end tag` / `Invalid end tag` 报错：✅
- Vue compileTemplate 错误数 0：✅

## 若将来要处理（备忘，非本次范围）
VitePress 1.6.3 支持 `ignoreDeadLinks: 'localhostLinks'`，源码判断为 `url.replace(EXTERNAL_URL_RE, "").startsWith("//localhost")`，可精准忽略 localhost 死链；在 `docs/.vitepress/config.mjs` 的 `defineConfig({...})` 中加一行即可。但该 config.mjs 含用户未提交改动，本次未触碰。
