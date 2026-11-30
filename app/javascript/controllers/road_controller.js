import { Controller } from "@hotwired/stimulus"

// The road from the groups to the final, on a World Cup's page. One arena holds every stage's
// group cards and match tiles; picking a stage shows its own and hides the rest. Between
// neighbouring stages each team that goes through travels to where it plays next: from a group
// it flies; between knockout rounds it follows an elbow line, as on a bracket, meets its next
// opponent face to face and steps into place, while the losers drop out. Going back reverses it.
// Positions are read from the page at the moment of the change, so every format and window works.
// On a phone, and for anyone who asks for less motion, the stages simply swap.
export default class extends Controller {
  static targets = ["stage", "link", "unit", "arena", "layer", "line", "note", "prev", "next", "play", "playLabel"]
  static values = { fates: Object, names: Object, played: Object, notes: Object }

  connect() {
    this.order = this.stageTargets.map((button) => button.dataset.key)
    this.current = this.order[0]
    this.followed = null
    this.still = window.matchMedia("(prefers-reduced-motion: reduce), (max-width: 1139px)")
    this.listed = window.matchMedia("(max-width: 1139px)")
    this.sideBySide = window.matchMedia("(min-width: 761px)")
    // Tiles rewrap when the arena's width changes; its height follows the tiles, so it is ignored.
    this.resizer = new ResizeObserver(([entry]) => {
      if (entry.contentRect.width === this.arenaWidth) return
      this.arenaWidth = entry.contentRect.width
      this.queueAlign()
    })
    this.resizer.observe(this.arenaTarget)
    document.fonts?.ready.then(() => this.queueAlign())
  }

  disconnect() {
    clearTimeout(this.timer)
    cancelAnimationFrame(this.alignFrame)
    this.resizer.disconnect()
  }

  pick(event) {
    this.stop()
    this.go(event.currentTarget.dataset.key)
  }

  prev() {
    this.stop()
    this.step(-1)
  }

  next() {
    this.stop()
    this.step(1)
  }

  // Play walks the stages one by one up to the final. From the final it starts again.
  togglePlay() {
    if (this.timer) return this.stop()

    const tick = () => {
      const index = this.order.indexOf(this.current)
      const next = index >= this.order.length - 1 ? this.order[0] : this.order[index + 1]
      const more = next !== this.order[this.order.length - 1]
      this.timer = more ? setTimeout(tick, next === this.order[0] ? 1800 : 2800) : null
      this.go(next)
    }
    tick()
  }

  follow(event) {
    const team = event.currentTarget.dataset.team
    this.followed = this.followed === team ? null : team
    this.paintFollow()
  }

  flip(event) {
    event.currentTarget.closest(".wc-gc").classList.toggle("is-flipped")
  }

  // private

  stop() {
    clearTimeout(this.timer)
    this.timer = null
    this.paintPlay()
  }

  step(by) {
    const key = this.order[this.order.indexOf(this.current) + by]
    if (key) this.go(key)
  }

  go(key) {
    if (key === this.current) return this.paintPlay()

    const plan = this.plan(this.current, key)
    this.current = key
    this.show(plan)
  }

  show(plan) {
    const index = this.order.indexOf(this.current)
    this.unitTargets.forEach((unit) => {
      unit.classList.toggle("is-off", unit.dataset.stage !== this.current)
      unit.style.setProperty("--td", `${plan?.delays.get(unit) || 0}ms`)
    })
    this.arenaTarget.classList.toggle("is-fly", plan?.fly === true)
    this.arenaTarget.classList.toggle("is-trip", plan?.fly === false)
    this.arenaTarget.setAttribute("aria-label", this.labelOf(this.current))
    this.layerTarget.innerHTML = plan ? plan.parts.join("") : ""
    this.stageTargets.forEach((button, i) => {
      button.classList.toggle("is-on", i === index)
      button.classList.toggle("is-done", i < index)
      button.setAttribute("aria-pressed", String(i === index))
    })
    this.linkTargets.forEach((link, i) => link.classList.toggle("is-done", i > 0 && i <= index))
    this.labelStep(this.prevTarget, this.order[index - 1], (label) => `← ${label}`)
    this.labelStep(this.nextTarget, this.order[index + 1], (label) => `${label} →`)
    this.noteTarget.textContent = this.notesValue[this.current] || ""
    this.paintFollow()
    this.paintPlay()
    // A listed stage was hidden, so it had no size to align by until now.
    if (this.listed.matches) this.queueAlign()
  }

  queueAlign() {
    cancelAnimationFrame(this.alignFrame)
    this.alignFrame = requestAnimationFrame(() => this.alignTiles())
  }

  // Every tile of a stage gives each scorer row, its note and its teams the room the fullest tile
  // of that stage needs, so team names, scores and notes sit at the same height across the stage,
  // whoever scored and whatever the note says. Rows are matched by role, as a walkover has one side.
  // When that room no longer fits a stage's tiles, the stage is drawn a little smaller, step by
  // step, until it does.
  alignTiles() {
    const stages = new Map()
    this.unitTargets.filter((unit) => unit.classList.contains("wc-mt")).forEach((unit) => {
      unit.dataset.zoom ||= unit.style.getPropertyValue("--z")
      unit.style.setProperty("--z", unit.dataset.zoom)
      const [first, second] = unit.querySelectorAll(".wc-mt-side .wc-mt-goals")
      const tile = { unit, first, second, note: unit.querySelector(".wc-mt-note"), teams: unit.querySelector(".wc-mt-teams") }
      this.release(tile)
      const key = `${unit.dataset.stage} ${unit.dataset.third}`
      stages.set(key, [...(stages.get(key) || []), tile])
    })
    if (!this.sideBySide.matches) return

    stages.forEach((group) => {
      // Only part of a tile scales with its zoom, so each step asks a little more than the ratio.
      for (let step = 0; step < 6; step++) {
        this.equalize(group)
        const over = Math.max(...group.map(({ unit }) => this.overflow(unit)))
        if (over <= 1) break
        group.forEach((tile) => {
          this.release(tile)
          tile.unit.style.setProperty("--z", (parseFloat(tile.unit.style.getPropertyValue("--z")) / (over * 1.01)).toFixed(3))
        })
      }
    })
  }

  release(tile) {
    for (const role of ["first", "second", "note", "teams"]) if (tile[role]) tile[role].style.minHeight = ""
  }

  // Layout heights, not drawn ones: a hidden stage's tiles are scaled down. The teams go last,
  // once their rows have grown, so a walkover's lone side lines up with the others' first.
  equalize(group) {
    const height = (slot) => parseFloat(getComputedStyle(slot).height) || 0
    const passes = [["first", "second", "note"], ["teams"]]
    passes.forEach((roles) => {
      const most = roles.map((role) => Math.max(0, ...group.map((tile) => (tile[role] ? height(tile[role]) : 0))))
      group.forEach((tile) => roles.forEach((role, i) => tile[role] && (tile[role].style.minHeight = `${most[i]}px`)))
    })
  }

  overflow(unit) {
    const inner = unit.querySelector(".wc-mt-in")
    return inner.clientHeight ? inner.scrollHeight / inner.clientHeight : 1
  }

  labelStep(button, key, words) {
    button.classList.toggle("is-gone", !key)
    if (key) button.textContent = words(this.labelOf(key))
  }

  labelOf(key) {
    return this.stageTargets.find((button) => button.dataset.key === key)?.dataset.label || ""
  }

  paintFollow() {
    const team = this.followed
    this.unitTargets.forEach((unit) => unit.classList.toggle("on-path", !!team && !!unit.querySelector(`[data-team="${team}"]`)))
    this.element.querySelectorAll("button[data-team]").forEach((label) => {
      const on = label.dataset.team === team
      label.setAttribute("aria-pressed", String(on))
      label.title = `${on ? "Stop following" : "Follow"} ${label.dataset.name}`
      label.closest("tr")?.classList.toggle("is-follow", on)
      label.closest(".wc-mt-side")?.classList.toggle("is-follow", on)
    })
    this.stageTargets.forEach((button) => {
      const played = (this.playedValue[button.dataset.key] || []).map(String)
      button.classList.toggle("has-follow", !!team && played.includes(team))
    })
    const fate = team && this.fatesValue[team] ? `: ${this.fatesValue[team]}` : ""
    this.lineTarget.textContent = team
      ? `Following ${this.namesValue[team]}${fate}. Click it again to stop.`
      : "Click a team to follow its road. A dot marks each stage it reached."
  }

  paintPlay() {
    if (!this.hasPlayTarget) return

    const playing = !!this.timer
    const last = this.current === this.order[this.order.length - 1]
    this.playTarget.classList.toggle("is-playing", playing)
    this.playTarget.setAttribute("aria-pressed", String(playing))
    this.playLabelTarget.textContent = playing ? "Pause" : last ? "Play again" : "Play it through"
  }

  // The moves between two neighbouring stages: every team found in both travels, and in the
  // knockouts every team found only in the earlier stage drops out.
  plan(from, to) {
    const i = this.order.indexOf(from)
    const j = this.order.indexOf(to)
    if (this.still.matches || Math.abs(i - j) !== 1) return null

    const forward = j > i
    const [early, late] = forward ? [from, to] : [to, from]
    const fly = this.isGroupStage(early) || this.isGroupStage(late)
    const before = this.measure(early)
    const after = this.measure(late)
    const meetings = fly ? null : this.meetings(after)
    const plan = { fly, forward, meetings, delays: new Map(), parts: [] }
    before.forEach((src, team) => {
      const dst = after.get(team)
      const delay = fly ? src.pos * 300 + src.order * 28 : src.order * 45
      if (dst) this.travel(plan, src, dst, delay)
      else if (!fly) this.fall(plan, src, delay)
    })
    return plan
  }

  isGroupStage(key) {
    return this.unitTargets.some((unit) => unit.dataset.stage === key && unit.classList.contains("wc-gc"))
  }

  // Where each team's name sits in a stage's cards or tiles, in the arena's own pixels. A hidden
  // unit keeps its layout, only shrunk to 96%, and a flipped card mirrors its front.
  measure(stage) {
    const arena = this.arenaTarget.getBoundingClientRect()
    const scale = arena.width / this.arenaTarget.offsetWidth || 1
    const found = new Map()
    this.unitTargets.filter((unit) => unit.dataset.stage === stage).forEach((unit, order) => {
      const box = unit.getBoundingClientRect()
      const shrink = unit.classList.contains("is-off") ? 0.96 : 1
      const cx = box.left + box.width / 2
      const cy = box.top + box.height / 2
      unit.querySelectorAll("button[data-team]").forEach((label) => {
        const text = this.textBox(label)
        let x = cx + ((text.left + text.right) / 2 - cx) / shrink
        if (unit.classList.contains("is-flipped")) x = 2 * cx - x
        const y = cy + ((text.top + text.bottom) / 2 - cy) / shrink
        const style = getComputedStyle(label)
        found.set(label.dataset.team, {
          team: label.dataset.team, unit, order: Number(unit.dataset.index ?? order), ux: (cx - arena.left) / scale,
          x: (x - arena.left) / scale, y: (y - arena.top) / scale, f: parseFloat(style.fontSize),
          rev: style.flexDirection === "row-reverse", side: label.dataset.side, pos: Number(label.dataset.pos || 0),
          third: unit.dataset.third === "true", final: stage === "final" && unit.dataset.third !== "true",
          flag: label.dataset.flag || "", name: label.dataset.name || ""
        })
      })
    })
    return found
  }

  textBox(label) {
    const boxes = Array.from(label.children).map((child) => child.getBoundingClientRect())
    return {
      left: Math.min(...boxes.map((b) => b.left)), right: Math.max(...boxes.map((b) => b.right)),
      top: Math.min(...boxes.map((b) => b.top)), bottom: Math.max(...boxes.map((b) => b.bottom))
    }
  }

  // The meeting point of each match: its middle, halfway between its two names.
  meetings(after) {
    const byUnit = new Map()
    after.forEach((info) => byUnit.set(info.unit, [...(byUnit.get(info.unit) || []), info]))
    const points = new Map()
    byUnit.forEach((list, unit) => {
      const ys = list.map((info) => info.y)
      points.set(unit, { x: list[0].ux, y: (Math.min(...ys) + Math.max(...ys)) / 2 })
    })
    return points
  }

  travel(plan, src, dst, delay) {
    const [a, b] = plan.forward ? [src, dst] : [dst, src]
    this.mark(plan, b.unit, delay, Math.max)
    this.mark(plan, a.unit, delay, Math.min)
    const follow = src.team === this.followed ? " is-follow" : ""
    const dir = (info) => (info.rev ? "row-reverse" : "row")
    if (plan.fly) {
      const curve = { fx: a.x + (b.x - a.x) * 0.35, fy: a.y + (b.y - a.y) * 0.75 }
      return plan.parts.push(this.token(src, `is-fly${follow}`, {
        x0: a.x, y0: a.y, x1: b.x, y1: b.y, ...curve, f0: a.f, f1: b.f, dir0: dir(a), dir1: dir(b), d: delay
      }))
    }
    const meet = plan.meetings.get(dst.unit)
    const jx = dst.side === "home" ? "calc(-100% - 8px)" : "8px"
    plan.parts.push(this.token(src, `is-w ${plan.forward ? "fwd" : "back"}${dst.third ? " is-3rd" : ""}${b.rev ? " is-rev" : ""}${follow}`, {
      x0: a.x, y0: a.y, mx: meet.x, my: meet.y, x1: b.x, y1: b.y, f0: a.f, f1: b.f, jx, d: delay
    }))
    const kind = `${dst.third ? "is-dash" : dst.final ? "is-gold" : ""}${follow}`
    if (plan.forward) {
      this.segment(plan, a.x, meet.x, a.y, true, kind, delay + 100)
      this.segment(plan, a.y, meet.y, meet.x, false, kind, delay + 230)
    } else {
      this.segment(plan, meet.y, b.y, meet.x, false, kind, delay + 330)
      this.segment(plan, meet.x, b.x, b.y, true, kind, delay + 460)
    }
  }

  fall(plan, src, delay) {
    this.mark(plan, src.unit, delay, plan.forward ? Math.min : Math.max)
    const follow = src.team === this.followed ? " is-follow" : ""
    plan.parts.push(this.token(src, `is-l ${plan.forward ? "drop" : "rise"}${src.rev ? " is-rev" : ""}${follow}`, {
      x0: src.x, y0: src.y, x1: src.x, y1: src.y, f0: src.f, f1: src.f, d: delay
    }))
  }

  // A card or tile shows or hides on the beat of the tokens that reach or leave it.
  mark(plan, unit, delay, pick) {
    const had = plan.delays.get(unit)
    plan.delays.set(unit, had === undefined ? delay : pick(had, delay))
  }

  segment(plan, from, to, at, across, kind, delay) {
    const length = Math.abs(to - from)
    if (length < 0.5) return

    const start = Math.min(from, to).toFixed(1)
    const origin = across ? (to >= from ? "o-l" : "o-r") : (to >= from ? "o-t" : "o-b")
    const box = across ? `left:${start}px;top:${at.toFixed(1)}px;width:${length.toFixed(1)}px`
                       : `left:${at.toFixed(1)}px;top:${start}px;height:${length.toFixed(1)}px`
    plan.parts.push(`<span class="wc-kseg ${across ? "is-h" : "is-v"} ${origin} ${kind}" style="${box};--d:${delay}ms"></span>`)
  }

  token(info, classes, vars) {
    const style = Object.entries(vars).map(([name, value]) => {
      if (typeof value !== "number") return `--${name}:${value}`
      return `--${name}:${name === "d" ? `${value}ms` : `${value.toFixed(1)}px`}`
    }).join(";")
    return `<span class="wc-kt ${classes}" style="${style}"><span>${info.flag}</span><span>${this.escape(info.name)}</span></span>`
  }

  escape(text) {
    return text.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c])
  }
}
