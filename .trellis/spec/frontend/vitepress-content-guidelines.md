# VitePress Content Guidelines

Conventions for importing external rich-text content (e.g. Yuque / 语雀) into `docs/**/*.md`.

---

## Why this exists

Copying rendered HTML from a WYSIWYG editor into VitePress Markdown can break the build even though the Markdown looks fine. The pipeline is `markdown-it → HTML → Vue SFC template → @vue/compiler-sfc`; raw HTML that markdown-it passes through can fail only at the Vue compile stage.

Two recurring failures, both reproduced in task `12-11-fix-springmvc-build`:

1. **Bare XML tags in body text** — e.g. `<servlet-name>`, `<mvc:annotation-driven/>`. Vue treats them as component start tags with no matching close tag → `Element is missing end tag`.
2. **Cross-line `<font>` tags** — an opening tag followed by a hard break (`two spaces + newline`) and a closing tag on the next line. markdown-it splits these into separate paragraphs, pushing `</font>` after `</p>` → `Invalid end tag`.

`isCustomElement` in the VitePress config does **not** fix these: it only stops unknown tags being treated as components; it cannot fix unclosed tags or cross-paragraph closers. Do not reach for a global config workaround — fix the source text.

---

## Required patterns

### Fence-aware text transforms

Any bulk rewrite of markup MUST preserve fenced code blocks. Fenced code legitimately contains XML/Java examples that must stay byte-for-byte unchanged. Use an `inFence` state machine that toggles on lines matching `/^\s*```/` and skips all lines while inside a fence.

### Escape bare XML tags as inline code

Outside fences, wrap bare tags in backticks (Markdown-native, renders the tag name as literal text without adding HTML):

```js
const tags = ['servlet-name', 'init-param', 'load-on-startup',
  'mvc:view-controller', 'mvc:annotation-driven', 'mvc:resources']
const re = new RegExp('(<\\/?(?:' + tags.map(t => t.replace(':', '\\:')).join('|') + ')\\s*\\/?>)', 'g')
line.replace(re, (_m, tag) => '`' + tag + '`') // matches open / close / self-closing
```

### Fix cross-line `<font>` hard breaks

Replace `two spaces + newline` between the specific opening tag and `</font>` with `<br/>`, keeping the visual line break while pulling the closing tag into the same paragraph:

```js
text.replace(/(<font style="color:rgb\(15, 17, 21\);">)  \n(<\/font>)/g, '$1<br/>$2')
```

Narrow the pattern to the exact tag style actually present; do not blanket-rewrite every `<font>` in the document.

### Verify bulk `<font>` removal (default-color cleanup)

When deleting default-color `<font>` wrappers in bulk (Yuque leftovers), prove that **only the tags** were removed — task `12-11-cleanup-default-font-styles` deleted 366 pairs and hit two false alarms that these checks prevent:

1. **Paired removal, not cross-line**: `re.sub(re.escape(open_tag) + r'(.*?)</font>', r'\1', text)` — `.` must NOT match newline so cross-line tags are never silently swallowed. First assert every target open tag has exactly one `</font>` ahead with no nested `<font>` in between.
2. **Gold test — strip then compare**: remove ALL font opens (`<font style="[^"]*">`) **and closers** from both before/after; the strings must be byte-identical. Gotcha: `</font>` has no `style` attribute — a strip regex covering only styled opens reports a false failure. Use `<font style="[^"]*">|</font>`.
3. **Byte-exact scope proof**: do NOT zip `git diff` `-`/`+` lines — Git realigns multi-line changes so rows stop corresponding 1:1 and you get phantom mismatches. Instead `git show HEAD:<file>`, re-apply the identical transform, and assert equality with the working file.
4. **Invariants to assert**: closing-tag count drops by N, emphasis-color open counts unchanged, fenced blocks byte-identical, line count unchanged, `<br/>` count unchanged (preserves earlier cross-line fixes).

---

## Localizing remote images

Use the repo script rather than ad-hoc downloads:

```bash
npm run export:images -- --file docs/java/<Doc>.md
```

- Derives output dir `docs/public/images/<docname>/` and site prefix `/images/<docname>/` from the Markdown filename (e.g. `Spring.md → spring/`).
- Deliberately sends **no Referer** header — Yuque CDN returns 200 without Referer but 403 with a blog-page Referer.
- Deduplicates by URL filename, validates image signatures, retries on failure, and rewrites `src` in the Markdown.
- Preview with `--dry-run` before writing. Use `--force --retries 10` to re-download.

**Order matters:** remove unwanted images and fix markup FIRST, then run the exporter. Otherwise you download images you are about to delete and rewrite `src` on stale text.

---

## Validation before declaring a content task done

1. `compileTemplate` on the rendered Markdown must report 0 errors (use `compilerOptions: { isCustomElement: t => t === 'font' }`).
2. `npx vitepress build docs` — note that a clean compile can still fail at the dead-link stage.
3. Reconcile reference counts with `research/<Doc>.md.before` backup: remote refs 0, local refs == unique local files, no orphan files.
4. Diff by change category (deleted image rows / escaped tags / font fixes / rewritten `src`) to prove no unrelated edits.

---

## Known limitation: localhost dead links

Imported tutorial content often contains example URLs like `http://localhost:8080/app/path`. VitePress treats bare and Markdown-formatted URLs as links and reports them as dead links, failing the build even when Vue compilation is clean. These are usually pre-existing in the source, not introduced by a fix — confirm against the backup before attributing blame.

To ignore them, VitePress 1.6+ supports `ignoreDeadLinks: 'localhostLinks'` in `defineConfig({...})` (matches URLs whose host is `localhost`). Current project state (2026-12-11): this option is enabled in `docs/.vitepress/config.mjs` and `npx vitepress build docs` passes. Keep this narrow option rather than `ignoreDeadLinks: true` so real internal dead links still fail the build. For a content-only task whose PRD marks config edits out of scope, document the known failure instead of silently widening scope. See `.trellis/tasks/archive/2026-12/12-11-fix-springmvc-build/research/decision-dead-links.md` for the earlier "do not handle" decision.

---

**Language**: This file follows the English convention in `index.md`. Task-specific decisions and user-facing reports are written in Chinese.
