import { Controller } from "@hotwired/stimulus"

// The minute map's bars: press one to pick its minute (press it again to let it go), or drag
// across bars to pick a stretch. The pick lights up while the pointer moves; when it comes up, the
// form gets the first and last minute and the list follows. The bar under the pointer is read on
// every move, so a quick drag skips no bar.
export default class extends Controller {
  static targets = ["plot", "bar", "from", "to"]

  press(event) {
    const bar = this.barAt(event)
    if (!bar || event.button > 0) return
    event.preventDefault()
    this.anchor = Number(bar.dataset.index)
    this.current = this.anchor
    if (this.plotTarget.setPointerCapture) this.plotTarget.setPointerCapture(event.pointerId)
    this.paint()
  }

  drag(event) {
    if (this.anchor === undefined) return
    const bar = this.barAt(event)
    if (!bar) return
    const index = Number(bar.dataset.index)
    if (index === this.current) return
    this.current = index
    this.paint()
  }

  release() {
    if (this.anchor === undefined) return
    const [first, last] = [this.anchor, this.current].sort((a, b) => a - b)
    this.anchor = undefined
    const from = this.barTargets[first].dataset.key
    const to = this.barTargets[last].dataset.key
    const again = first === last && this.fromTarget.value === from && this.toTarget.value === to
    this.fromTarget.value = again ? "" : from
    this.toTarget.value = again ? "" : to
    // A pick on the map replaces any stretch the Minutes menu held.
    const menu = this.element.querySelector("select[name='minutes']")
    if (menu) menu.value = ""
    this.dispatch("picked")
  }

  cancel() {
    this.anchor = undefined
    this.paint()
  }

  // The Minutes menu replaces any pick made on the map.
  choose() {
    this.fromTarget.value = ""
    this.toTarget.value = ""
  }

  barAt(event) {
    const hit = document.elementFromPoint(event.clientX, event.clientY)
    return hit && hit.closest ? hit.closest(".wc-mm-col") : null
  }

  paint() {
    const picking = this.anchor !== undefined
    const [first, last] = [this.anchor, this.current].sort((a, b) => a - b)
    this.barTargets.forEach((bar, index) => {
      const inside = picking && index >= first && index <= last
      bar.classList.toggle("is-in", inside)
      bar.classList.toggle("is-dim", picking && !inside)
    })
  }
}
