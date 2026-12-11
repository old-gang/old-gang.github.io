# 清理 SpringMVC.md 无意义默认色 font 标签

## Goal

清理 `docs/java/SpringMVC.md` 中语雀导出遗留的无意义默认色 `<font style="...">` 标签，让文档源码更干净，同时不丢失红/紫强调色所表达的语义。

本次（2026-12-11）只按要求创建任务并写清范围，**不修改 `docs/java/SpringMVC.md`**；后续执行以本 PRD 为准。

## Background

用户 2026-12-11 提出：`docs/java/SpringMVC.md` 里有大量类似 `<font style="color:rgb(15, 17, 21);">` 的不必要样式，希望删除。经确认：

- 任务只加到 Trellis 任务目录，当前不落地修改文件。
- 清理范围仅限“无意义默认色”，红色 / 紫色的强调标签保留。
- 强调色标签保留原样，不转成 Markdown 加粗。
- 近似纯黑的 `color:#080808;background-color:#ffffff;` 也纳入清理（用户确认）。

文件现状（2026-12-11 统计，6381 行）：

- `<font style="...">` 开标签共 471 个，`</font>` 共 471 个，全部成对、无嵌套。
- 其中本次要清理的 4 类默认色共 **366 对**；其余 105 对为强调色，保持不动。
- 目标样式中有 55 对是空标签（如 `<font style="color:rgb(15, 17, 21);"></font>`），4 对内容跨行（形如 `  \n`，位于 Q&A 块）。
- 代码块（``` 围栏内）没有 `<font>` 标签。

## Requirements

### R1 — 删除四类无意义默认色 font 标签

在 `docs/java/SpringMVC.md` 中，仅删除以下 4 类开标签及其对应的 `</font>` 闭标签，**保留标签内的全部文字和 Markdown 标记**：

| 待删样式 | 当前数量 |
| --- | --- |
| `<font style="color:rgb(15, 17, 21);">` | 279 |
| `<font style="color:#000000;background-color:#ffffff;">` | 46 |
| `<font style="color:rgb(15, 17, 21);background-color:rgb(235, 238, 242);">` | 35 |
| `<font style="color:#080808;background-color:#ffffff;">` | 6 |

- 空标签对只去掉标签本身，标签之间的空格 / 换行原样保留，避免改变段落与硬换行结构。
- 4 处跨行的目标标签对要按“配对”处理：开标签和闭标签都删除，中间内容与换行保留；不得破坏任务 `12-11-fix-springmvc-build` 中已做的 `<br/>` 换行修复。
- 删除后不要把目标样式替换成其他标签、属性或 Markdown 语法，也不要重排文字。

### R2 — 保留强调色与图片等其他内容

以下样式标签原样保留，共 105 对：

- `<font style="color:#DF2A3F;">`（86，红色强调）
- `<font style="color:#601BDE;">`（9，紫色强调）
- `<font style="color:#DF2A3F;background-color:#ffffff;">`（6）
- `<font style="color:#601BDE;background-color:rgb(235, 238, 242);">`（4）

`<img ... style="font-size: 16px">` 等图片属性、图片路径、正文文字、代码块内容和文档结构均不在本次清理范围内。

## Acceptance Criteria

- [ ] `docs/java/SpringMVC.md` 中 R1 列出的 4 类样式开标签数量为 0，`</font>` 总数减少 366 个（471 → 105）。
- [ ] R2 列出的 4 类强调色开标签数量与执行前一致（86 / 9 / 6 / 4），标签内容未被改写。
- [ ] 除目标标签对外，文档无其他内容变化：`git diff` 只体现这 366 对标签的删除（空白 / 换行结构保持）。
- [ ] 4 处跨行标签对删除后，段落和 `<br/>` 硬换行仍正常；`npx vitepress build docs` 不出现新的编译错误。
- [ ] 代码块内容未被触碰。

## Out of Scope

- 本次执行阶段之前，不修改 `docs/java/SpringMVC.md`（创建任务本身不产生文档 diff）。
- 不删除红色 / 紫色强调色标签，也不把它们转换成 `**加粗**`。
- 不删除 `<img>` 上的 `style="font-size: 16px"` 等属性。
- 不改写语雀复制内容的措辞、排版、标题层级或图片本地化状态。
- 不处理其他文档中的 `<font>` 标签。

## Notes

- 相关任务 `12-11-fix-springmvc-build` 也在修改同一份 `docs/java/SpringMVC.md`（构建报错修复、banner 删除、图片本地化）；执行本任务前先确认该任务的状态，避免覆盖彼此的改动。
- 本任务为轻量级任务，PRD-only 即可；执行时若发现统计数量与当前文件不一致，以当前文件为准并记录差异。
