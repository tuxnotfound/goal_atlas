import { Controller } from "@hotwired/stimulus"

// The landing page's wall of faces. A spotlight follows the pointer, and the
// search box lights up every face that matches as you type. Enter still
// submits the form to the real search page, which covers the whole archive;
// the wall only knows the players who are on it.
export default class extends Controller {
  static targets = ["input", "face", "ideas", "results", "count", "list", "more", "template"]
  static values = { searchUrl: String, limit: { type: Number, default: 4 } }

  connect() {
    // The browser may have restored a query on the way back to this page.
    this.filter()
  }

  // The veil is twice the wall's size with the hole at its centre. Sliding it
  // by half the pointer's distance from the wall's centre, measured in the
  // veil's own size, puts the hole under the pointer.
  spot(event) {
    const box = this.element.getBoundingClientRect()
    const across = (event.clientX - box.left) / box.width
    const down = (event.clientY - box.top) / box.height
    this.element.style.setProperty("--wall-x", `${(across - 0.5) * 50}%`)
    this.element.style.setProperty("--wall-y", `${(down - 0.5) * 50}%`)
    this.element.classList.add("wall--live")
  }

  filter() {
    if (!this.hasFaceTarget) return

    const words = this.fold(this.inputTarget.value).split(/\s+/).filter(Boolean)
    const hits = this.faceTargets.filter((face) => {
      const hit = words.length > 0 && words.every((word) => face.dataset.hay.includes(word))
      face.classList.toggle("wall-face--hit", hit)
      return hit
    })
    this.show(words.length > 0, hits)
  }

  // An idea is a plain link to the search page. Here it fills the box instead.
  suggest(event) {
    if (!this.hasFaceTarget) return

    event.preventDefault()
    this.inputTarget.value = event.params.q
    this.inputTarget.focus()
    this.filter()
  }

  show(searching, hits) {
    this.ideasTarget.classList.toggle("hidden", searching)
    this.resultsTarget.classList.toggle("hidden", !searching)
    if (!searching) return

    const query = encodeURIComponent(this.inputTarget.value.trim())
    this.moreTarget.href = `${this.searchUrlValue}?q=${query}`
    this.countTarget.textContent = this.summary(hits.length)
    const top = hits.sort((a, b) => b.dataset.goals - a.dataset.goals).slice(0, this.limitValue)
    this.listTarget.replaceChildren(...top.map((face) => this.chip(face)))
  }

  summary(count) {
    if (count === 0) return "No one on the wall matches."
    return count === 1 ? "1 player on the wall" : `${count} players on the wall`
  }

  chip(face) {
    const chip = this.templateTarget.content.firstElementChild.cloneNode(true)
    chip.href = face.href
    chip.querySelector("[data-face]").style.cssText = face.style.cssText
    chip.querySelector("[data-name]").textContent = face.getAttribute("aria-label")
    chip.querySelector("[data-meta]").textContent = `${face.dataset.team} · ${face.dataset.record}`
    return chip
  }

  // Lower case, accents off: "Šuker" and "suker" are the same word to the wall.
  fold(text) {
    return text.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
  }
}
