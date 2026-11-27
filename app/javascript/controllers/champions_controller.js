import { Controller } from "@hotwired/stimulus"

// The World Cups index: picking a champion dims every World Cup it did not win and lists the
// years it did. Picking it again shows them all.
export default class extends Controller {
  static targets = ["chip", "row", "line"]

  pick(event) {
    const chip = event.currentTarget
    const on = chip.getAttribute("aria-pressed") !== "true"
    const team = on ? chip.dataset.team : null

    this.chipTargets.forEach((each) => {
      const picked = on && each === chip
      each.setAttribute("aria-pressed", String(picked))
      each.classList.toggle("is-on", picked)
    })
    this.rowTargets.forEach((row) => row.classList.toggle("is-dim", team !== null && row.dataset.team !== team))
    this.lineTarget.textContent = on ? chip.dataset.line : ""
  }
}
