import { Controller } from "@hotwired/stimulus"

// The match page's line. The page draws the end of the match; this moves the clock: a moment on
// the rail jumps to it, Play runs the match from kick-off (a beat on each goal, then the shootout
// a round at a time), and pointing at the line reads the score at that minute. Goals still to
// come fade, and the band of the lead stops at the clock.
export default class extends Controller {
  static targets = ["moment", "link", "play", "playLabel", "liveLine", "liveMin", "liveScore", "line", "plot", "mark", "hair", "hairLabel", "shootout", "kick", "run"]
  static values = { span: Number, rounds: Number, home: String, away: String }

  connect() {
    this.clock = this.spanValue
    this.kicks = this.roundsValue
    this.still = window.matchMedia("(prefers-reduced-motion: reduce)")
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  pick(event) {
    this.stop()
    this.clock = Number(event.currentTarget.dataset.at)
    this.kicks = Number(event.currentTarget.dataset.kicks)
    this.hover = null
    this.render()
  }

  toggle() {
    if (this.timer) {
      this.stop()
      this.render()
      return
    }
    // From the end it starts again at kick-off; from anywhere else it plays on.
    if (this.atEnd()) {
      this.clock = 0
      this.kicks = 0
    }
    this.playing = true
    this.hover = null
    this.render()
    this.timer = setTimeout(() => this.tick(), this.still.matches ? 0 : 600)
  }

  tick() {
    let wait = 45
    if (this.clock < this.spanValue) {
      const before = this.clock
      this.clock = Math.min(this.spanValue, Math.floor(this.clock) + 1)
      if (this.goalPlaces().some((place) => place > before && place <= this.clock)) wait = 650
      else if ([46, 91, 121].includes(this.clock)) wait = 500
    } else {
      this.kicks += 1
      wait = 800
    }
    if (this.still.matches) wait = 0
    if (this.atEnd()) this.stop()
    else this.timer = setTimeout(() => this.tick(), wait)
    this.render()
  }

  stop() {
    clearTimeout(this.timer)
    this.timer = null
    this.playing = false
  }

  scrub(event) {
    if (this.playing) return
    const box = this.plotTarget.getBoundingClientRect()
    const minute = Math.max(0, Math.min(this.spanValue, Math.round((event.clientX - box.left) / box.width * this.spanValue)))
    if (this.hover === minute) return
    this.hover = minute
    this.render()
  }

  unscrub() {
    if (this.hover == null) return
    this.hover = null
    this.render()
  }

  atEnd() {
    return this.clock >= this.spanValue && this.kicks >= this.roundsValue
  }

  goalPlaces() {
    return this.markTargets.map((mark) => Number(mark.dataset.place))
  }

  scoreAt(minute) {
    const done = this.markTargets.filter((mark) => Number(mark.dataset.place) <= minute)
    const last = done[done.length - 1]
    return last ? [last.dataset.home, last.dataset.away] : [0, 0]
  }

  render() {
    const shown = this.hover == null ? this.clock : this.hover
    const pct = (minute) => `${(minute / this.spanValue * 100).toFixed(3)}%`
    this.lineTarget.style.setProperty("--t", pct(this.clock))
    this.lineTarget.style.setProperty("--shown", pct(shown))
    this.lineTarget.classList.toggle("is-live", !this.atEnd())
    this.lineTarget.classList.toggle("is-playing", !!this.playing)
    this.markTargets.forEach((mark) => mark.classList.toggle("is-later", Number(mark.dataset.place) > shown))
    if (this.hasShootoutTarget) this.shootoutTarget.classList.toggle("is-later", this.clock < this.spanValue)
    this.kickTargets.forEach((kick) => kick.classList.toggle("is-later", Number(kick.dataset.round) > this.kicks))
    this.runTargets.forEach((run) => run.classList.toggle("is-later", Number(run.dataset.round) > this.kicks))
    this.renderRail()
    this.renderWords(shown)
    this.playTarget.classList.toggle("is-playing", !!this.playing)
    this.playTarget.setAttribute("aria-pressed", this.playing ? "true" : "false")
    this.playLabelTarget.textContent = this.playing ? "Pause" : (this.atEnd() ? "Play the match" : "Play on")
    this.hairTarget.hidden = this.hover == null
    if (this.hover != null) {
      this.hairTarget.style.left = pct(this.hover)
      this.hairLabelTarget.textContent = `${this.hover}′ · ${this.scoreAt(this.hover).join("–")}`
    }
  }

  renderRail() {
    this.momentTargets.forEach((button, index) => {
      const at = Number(button.dataset.at)
      const kicks = Number(button.dataset.kicks)
      const on = this.clock === at && this.kicks === kicks
      const reached = this.clock > at || (this.clock === at && this.kicks >= kicks)
      button.classList.toggle("is-on", on)
      button.classList.toggle("is-done", !on && reached)
      button.setAttribute("aria-pressed", on ? "true" : "false")
      if (this.linkTargets[index]) this.linkTargets[index].classList.toggle("is-done", reached)
    })
  }

  renderWords(shown) {
    if (this.hover == null && this.atEnd()) {
      this.liveLineTarget.textContent = "Pick a moment, or play the match from kick-off. Point at the line to read the score at any minute."
      this.liveMinTarget.textContent = ""
      this.liveScoreTarget.textContent = ""
      return
    }
    const [home, away] = this.scoreAt(shown)
    const moment = this.momentTargets.find((button) => Number(button.dataset.at) === shown && Number(button.dataset.kicks) === 0)
    let line = moment ? `${moment.dataset.label}.` : ""
    if (this.hover == null && this.kicks > 0) line = `Penalties, round ${this.kicks}: ${this.runTargets[this.kicks - 1].textContent}.`
    this.liveLineTarget.textContent = line
    this.liveMinTarget.textContent = `${Math.min(Math.floor(shown), this.spanValue > 100 ? 120 : 90)}′`
    this.liveScoreTarget.textContent = `${this.homeValue} ${home}–${away} ${this.awayValue}`
  }
}
