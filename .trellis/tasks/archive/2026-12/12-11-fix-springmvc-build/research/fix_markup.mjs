// One-shot markup fix for SpringMVC.md (task 12-11-fix-springmvc-build).
// R0: delete 38 duplicate banner <img> rows.
// A:  wrap bare XML tags in inline code (fence-aware).
// B:  fix cross-line <font> hard-break (keeps closing tag in same paragraph).
// Usage: node fix_markup.mjs [--dry-run]
import fs from 'fs'
import path from 'path'

const DRY = process.argv.includes('--dry-run')
const ROOT = path.resolve(process.cwd())
const FILE = path.join(ROOT, 'docs/java/SpringMVC.md')

const BANNER = '1757681056420-39d1bc52-55fe-4f3b-8183-b4d7ba79b166.jpeg'
const TAGS = ['servlet-name', 'init-param', 'load-on-startup',
  'mvc:view-controller', 'mvc:annotation-driven', 'mvc:resources']
const bareRe = new RegExp('(<\\/?(?:' + TAGS.map(t => t.replace(':', '\\:')).join('|') + ')\\s*\\/?>)', 'g')
const fontRe = /(<font style="color:rgb\(15, 17, 21\);">)  \n(<\/font>)/g

const src = fs.readFileSync(FILE, 'utf-8')

// --- R0: remove banner rows -------------------------------------------------
const lines = src.split('\n')
const kept = []
let bannerRemoved = 0
for (const line of lines) {
  if (line.includes(BANNER) && /^\s*<img\s/.test(line)) {
    bannerRemoved++
    continue
  }
  kept.push(line)
}

// --- A: escape bare XML tags, fence-aware -----------------------------------
let bareReplaced = 0
let inFence = false
const escaped = kept.map(line => {
  if (/^\s*```/.test(line)) {
    inFence = !inFence
    return line
  }
  if (inFence) return line
  return line.replace(bareRe, (_m, tag) => { bareReplaced++; return '`' + tag + '`' })
})

// --- B: fix cross-line <font> hard-break ------------------------------------
let fontFixed = 0
const joined = escaped.join('\n')
const final = joined.replace(fontRe, (_m, a, b) => { fontFixed++; return a + '<br/>' + b })

console.log(JSON.stringify({ bannerRemoved, bareReplaced, fontFixed }, null, 2))
console.log('banner refs remaining:', (final.match(new RegExp(BANNER.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'g')) || []).length)
console.log('yuque refs remaining:', (final.match(/cdn\.nlark\.com\/yuque/g) || []).length)

if (!DRY) {
  fs.writeFileSync(FILE, final, 'utf-8')
  console.log('written:', FILE)
} else {
  console.log('DRY RUN - no write')
}
