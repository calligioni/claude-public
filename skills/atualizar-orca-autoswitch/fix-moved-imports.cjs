// Rewrites TS2307 import specifiers to the module's new location when its basename is unique.
const fs = require('fs')
const path = require('path')
const root = 'F:/DEV/adriano.calligioni/Orca'
const log = fs.readFileSync(process.argv[2], 'utf8')
const all = []
;(function walk(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name)
    if (e.isDirectory()) {
      if (e.name !== 'node_modules') walk(p)
    } else if (/\.(ts|tsx)$/.test(e.name) && !/\.d\.ts$/.test(e.name)) all.push(p)
  }
})(path.join(root, 'src'))
const byBase = new Map()
for (const p of all) {
  const base = path.basename(p).replace(/\.(ts|tsx)$/, '')
  if (!byBase.has(base)) byBase.set(base, [])
  byBase.get(base).push(p)
}
const rendererSrc = path.join(root, 'src/renderer/src')
const seen = new Set()
const unresolved = []
for (const m of log.matchAll(/^(\S+?\.tsx?)\(\d+,\d+\): error TS2307: Cannot find module '([^']+)'/gm)) {
  const [, file, spec] = m
  const key = file + '|' + spec
  if (seen.has(key)) continue
  seen.add(key)
  const base = spec.split('/').pop()
  const hits = (byBase.get(base) || []).filter((p) => !/\.test\.tsx?$/.test(p) || /\.test$/.test(base))
  if (hits.length !== 1) {
    unresolved.push(`${file}: ${spec} -> ${hits.length} hits ${hits.map((h) => path.relative(root, h)).join(', ')}`)
    continue
  }
  const target = hits[0].replace(/\.(ts|tsx)$/, '')
  const abs = path.join(root, file)
  let next
  if (spec.startsWith('@/')) {
    next = '@/' + path.relative(rendererSrc, target).split(path.sep).join('/')
  } else {
    next = path.relative(path.dirname(abs), target).split(path.sep).join('/')
    if (!next.startsWith('.')) next = './' + next
  }
  let s = fs.readFileSync(abs, 'utf8')
  const before = s
  s = s.split(`'${spec}'`).join(`'${next}'`)
  if (s === before) {
    unresolved.push(`${file}: ${spec} not found literally`)
    continue
  }
  fs.writeFileSync(abs, s)
  console.log(`${file}: ${spec} -> ${next}`)
}
console.log('--- unresolved')
console.log(unresolved.join('\n'))
