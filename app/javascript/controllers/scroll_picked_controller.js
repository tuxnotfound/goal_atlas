import { Controller } from "@hotwired/stimulus"

// A row that scrolls sideways on a narrow window opens with the picked item in its middle, so the
// team page's ladder shows the World Cup picked rather than 1930.
export default class extends Controller {
  connect() {
    const picked = this.element.querySelector(".is-on")
    if (!picked || this.element.scrollWidth <= this.element.clientWidth) return

    this.element.scrollLeft = picked.offsetLeft - (this.element.clientWidth - picked.offsetWidth) / 2
  }
}
