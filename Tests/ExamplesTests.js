'use strict'
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {fileURLToPath} = require('node:url')
const {spawnSync} = require('node:child_process')
const {arrangeCards} = require('../Resources/layout.js')
const {report, markdown} = require('../docs/examples/workbench.js')
const data = require('../docs/examples/samples.js')
const view = (hash, budget) => report('#' + hash, data, budget)

assert.deepEqual(view('eval').metrics.map(m => m[1]), ['80.0%', '85.0%', 2, 3])
assert.deepEqual(view('eval/regressed').rows.map(r => r[0]), ['C-103', 'C-114'])
assert.equal(view('eval/failed').rows.length, 1)
assert.equal(view('eval/fixed').rows.length, 3)
assert.deepEqual(view('api').metrics.map(m => m[1]), ['241 ms', '1330 ms', '800 ms', 3])
assert.deepEqual(view('api/slow').rows.map(r => r[0]), ['R-116','R-105','R-114'])
assert.equal(view('api/slow', 1420).rows.length, 0)
assert.equal(view('api/db').rows.some(row => row[0] === 'R-114'), false)
assert.equal(view('ab').metrics[2][1], '+1.0 pp')
assert.equal(view('ab/mobile').metrics[2][1], '-1.0 pp')
assert.equal(view('ab/desktop').metrics[2][1], '+4.0 pp')
assert.equal(view('constructor/missing').name,'eval')
const exported = markdown(view('eval/regressed'))
assert.match(exported, /C-103/)
assert.doesNotMatch(exported, /C-102/)

// Never generate test boards in the user's real dist folder.
const temp = fs.mkdtempSync(path.resolve('.build/示例 test '))
try {
  fs.mkdirSync(path.join(temp, 'docs'))
  fs.cpSync('docs/examples', path.join(temp,'docs/examples'), {recursive:true})
  const generate = () => {
    const run = spawnSync(path.resolve('.build/test-examples'),[],{cwd:temp,encoding:'utf8'})
    assert.equal(run.status, 0, run.stderr)
  }
  generate()
  const folder = path.join(temp,'dist/Examples')
  const names = fs.readdirSync(folder).filter(name => name.endsWith('.json'))
  assert.equal(names.length, 3)
  const targets = new Set()
  for (const name of names) {
    const tree = JSON.parse(fs.readFileSync(path.join(folder,name)))
    assert.equal(tree.nodes.length, arrangeCards(tree.nodes).length)
    assert.ok(tree.nodes.some(n => n.id === tree.history[tree.cursor]))
    for (const card of tree.nodes) {
      assert.ok(!card.session && !card.agent && !card.pane && !card.tab)
      if (card.kind === 'notion') assert.equal(card.link,'')
      if (card.kind === 'chrome') assert.equal(new URL(card.link).protocol,'https:')
      if (card.kind === 'vscode') assert.equal(card.path,path.join(temp,'docs/examples/samples.js'))
      if (card.kind !== 'file') continue
      const html = fs.readFileSync(fileURLToPath(card.link),'utf8')
      const link = new URL(html.match(/href="([^"]+)"/)[1],card.link)
      assert.equal(fileURLToPath(link),path.join(temp,'docs/examples/index.html'))
      assert.ok(html.includes('content="0;url=' + html.match(/href="([^"]+)"/)[1] + '"'))
      const result = report(link.hash,data)
      assert.equal(link.hash, '#' + result.name + (result.view === 'all' ? '' : '/' + result.view))
      targets.add(link.hash)
    }
  }
  assert.equal(targets.size,9)
  const existing = path.join(folder, names[0])
  fs.writeFileSync(existing,'existing board')
  generate()
  assert.equal(fs.readFileSync(existing,'utf8'),'existing board')
} finally {
  fs.rmSync(temp, {recursive:true,force:true})
}
console.log('Workflow examples, local views and report tests passed')
