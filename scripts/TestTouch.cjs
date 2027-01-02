const fs = require('node:fs')
const vm = require('node:vm')
const assert = require('node:assert/strict')
const ctx = vm.createContext({})
const load = name => vm.runInContext(fs.readFileSync(name + '.js', 'utf8'), ctx)
if (process.argv.includes('--fixture')) {
  ctx.lex = ['ni','hao','ha','qi','qin','qu','shi','shang','zhong','guo'].map(p => [p, '', 1, p])
} else {
  load('lex')
}
load('engine')
load('touch')
const model = ctx.touchModel
const border = x => [['k', x, 0], ['i', x - 1, 0]]
const pick = (x, raw = '', time = 0, compact = false) => model.pick(border(x), raw, false, compact, time)
const commit = raw => JSON.parse(model.confirm(raw, raw.length))
const reset = () => model.restore('[]')

// At the K/I border, Q can continue with I. An intentional K stays K.
assert.equal(pick(.47), 'k')
assert.equal(pick(.47, 'q'), 'i')
assert.equal(pick(.28, 'q'), 'k')
assert.equal(model.pick([], '', false, false, 0), '')
assert.equal(model.pick([['n',.48,0],['h',-.52,0]], 's', false, false, 0), 'h')
assert.equal(model.pick([['k',.48,0],['i',-.52,0]], 'q', true, false, 0), 'i')
reset()

// Consistent rightward taps gradually move K's edge to the right.
assert.equal(pick(.54), 'i')
let profile
for (let i = 0; i < 100; i++) {
  assert.equal(pick(.21), 'k')
  profile = commit('k')
}
assert.deepEqual(profile.map(row => row.slice(0,4)), [['0k',64,.16,0]])
assert.equal(pick(.54), 'k')
assert.equal(pick(.54, '', 0, true), 'i')
assert.equal(pick(.72), 'i')
reset()
assert.equal(pick(.54), 'i')
model.restore(JSON.stringify(profile))
assert.equal(pick(.54), 'k')
model.restore('bad json')
assert.equal(pick(.54), 'i')
model.restore('[["0k",64,999,0,0],["0k",64,0,0,null]]')
assert.equal(pick(.54), 'i')

// Correct a near miss, but ignore distant keys, delayed edits and cancelled text.
for (const [x, delay, expected] of [[.48,.3,2],[.05,.3,1],[.48,3,1]]) {
  reset()
  assert.equal(pick(x, '', 1), 'k')
  model.erase(1, 1.2)
  assert.equal(pick(1, '', 1.2 + delay), 'i')
  const rows = commit('i')
  assert.equal(rows.length, 1)
  assert.deepEqual(rows[0].slice(0,2), ['0i',expected])
  if (expected === 2) assert(rows[0][2] < 0)
}
reset()
for (const raw of ['', 'k', 'kk']) pick(.48, raw, 1)
for (const length of [3, 2, 1]) model.erase(length, 1.1)
pick(1, '', 1.3)
assert.equal(commit('i')[0][1], 1, 'bulk deletion is not a correction')
reset()
pick(.12)
model.clear()
assert.equal(model.confirm('k', 1), '')
pick(.1)
pick(.92, 'k')
assert.deepEqual(JSON.parse(model.confirm('ki', 1)).map(r => r[0]), ['0k'])
assert.deepEqual(commit('i').map(r => r[0]), ['0k','0i'])
reset()
model.pick([['a',.1,.2]],'nih',true,false,1)
assert.deepEqual(commit('nihA')[0].slice(0,4),['0a',1,.1,.16])

// The language prior and even maximal stored biases cannot steal a key center.
const alphabet = 'qwrxymteuofshnglkiaczjdbpv'
model.restore(JSON.stringify([...alphabet].map(c => ['0'+c,64,.16,-.16,.25])))
for (const key of alphabet) {
  for (const prefix of ['', 'q', 'nih', 'Z', 'pofa', 'SAh']) {
    for (const combo of [false, true]) {
      const near = [[key,.15,.15],['s',-.6,-.6]]
      assert.equal(model.pick(near, prefix, combo, false, 0), key)
    }
  }
}
console.log('Adaptive letter boundaries, learning, profile, corrections and protected centers passed')
