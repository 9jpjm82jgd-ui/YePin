// iOS only. Loaded in the decoder's JSContext after engine.js.
// All distances are in key pitches. Never persist the composition or touch history.
var touchModel = (() => {
  const limit = (n, bound) => Math.max(-bound, Math.min(bound, n))
  const stats = new Map()
  let pending = [], erased = null, deleting = false

  function clear() {
    pending = []
    erased = null
    deleting = false
  }

  function restore(json) {
    clear()
    stats.clear()
    try {
      const rows = JSON.parse(json)
      if (!Array.isArray(rows)) return
      for (const row of rows.slice(0, 52)) {
        if (!Array.isArray(row) || row.length !== 5) continue
        const [id, n, x, y, spread] = row
        if (typeof id !== 'string' || !/^[01][a-z]$/.test(id)) continue
        if (!Number.isInteger(n) || n < 1 || n > 64) continue
        if (![x, y, spread].every(Number.isFinite)) continue
        if (Math.abs(x) > .16 || Math.abs(y) > .16 || spread < 0 || spread > .25) continue
        stats.set(id, {n, x, y, spread})
      }
    } catch (_) { /* A damaged or missing profile starts cold. */ }
  }

  // Use the longest recent syllable prefix. Preserve initial-only shortcuts
  // and ambiguous combo strokes by treating continuation as a small bonus.
  function continuation(raw) {
    const tail = raw.slice(-5).replace(/[ZCSN]/g, c => groups[c][0])
    for (let i = 0; i < tail.length; i++) {
      const p = tail.slice(i)
      if (prefixes.has(p)) return p
    }
    return ''
  }

  function score(t, prefix, combo) {
    const s = stats.get(t.id)
    const confidence = s ? Math.min(1, s.n / 12) : 0
    const dx = t.x - (s ? confidence * s.x : 0)
    const dy = t.y - (s ? confidence * s.y : 0)
    const widen = s ? confidence * Math.min(.22, s.spread * 2) : 0
    const letters = (combo && groups[t.key.toUpperCase()]) || [t.key]
    const bonus = prefix && letters.some(c => prefixes.has(prefix + c)) ? .095 : 0
    return (dx * dx + dy * dy) / (1 + widen) - bonus
  }

  // Nearby rows are [key, dx, dy]. This runs once at touch-down, never during
  // UIKit hit testing (which may run repeatedly for the same finger).
  function pick(nearby, raw, combo, compact, time) {
    const options = nearby.map(([key, x, y]) => ({
      key, x, y, id: (compact ? '1' : '0') + key, distance: x*x + y*y
    })).sort((a, b) => a.distance - b.distance)
    if (!options.length) return ''
    const closest = options[0]
    let selected = closest
    if (options.length > 1 && closest.distance > .30 ** 2) {
      const prefix = continuation(raw)
      let best = score(closest, prefix, combo)
      for (const option of options.slice(1)) {
        // Limit movement to a narrow band around a shared edge.
        if (option.distance - closest.distance > .24) break
        const value = score(option, prefix, combo)
        if (value < best) { best = value; selected = option }
      }
    }

    pending.length = raw.length
    const previous = erased
    erased = null
    deleting = false
    let correction = null
    if (previous && previous.tap.key !== selected.key &&
        time >= previous.time && time - previous.time <= 1.2) {
      // A single quick delete/retype is weak evidence. Only use the original
      // point when it was near the replacement's edge, and only on commit.
      correction = previous.tap.neighbors.find(t => t.id === selected.id && t.distance <= .54)
    }
    pending.push({key: selected.key, neighbors: options, time, correction,
      sample: selected === closest && closest.distance <= .21 ? closest : null})
    return selected.key
  }

  function erase(length, time) {
    const tap = pending.length === length ? pending.pop() : null
    pending.length = Math.max(0, length - 1)
    erased = !deleting && tap && time >= tap.time && time - tap.time <= 1.5 ? {tap, time} : null
    deleting = true
  }

  function learn(t) {
    const s = stats.get(t.id) || {n: 0, x: 0, y: 0, spread: 0}
    const rate = 1 / Math.min(24, ++s.n)
    s.n = Math.min(64, s.n)
    const dx = t.x - s.x, dy = t.y - s.y
    s.x = limit(s.x + rate * dx, .16)
    s.y = limit(s.y + rate * dy, .16)
    s.spread = Math.min(.25, s.spread + rate * (dx*dx + dy*dy - s.spread))
    stats.set(t.id, s)
  }

  function confirm(raw, count) {
    erased = null
    deleting = false
    if (raw.length !== pending.length) { clear(); return '' }
    let changed = false
    pending.splice(0, count).forEach((tap, i) => {
      if (!tap || tap.key !== raw[i].toLowerCase()) return
      for (const sample of [tap.sample, tap.correction]) {
        if (sample) { learn(sample); changed = true }
      }
    })
    if (!changed) return ''
    return JSON.stringify(Array.from(stats, ([id, s]) => [id, s.n, s.x, s.y, s.spread]))
  }

  return {pick, confirm, erase, clear, restore}
})()
