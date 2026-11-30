import { Controller } from "@hotwired/stimulus"

// Submits a filter form as soon as a menu changes, or a moment after typing stops. Fields left
// on their "any" choice are left out, so the address only says what was picked.
export default class extends Controller {
  disconnect() {
    clearTimeout(this.timer)
  }

  // A menu may name another field that its change makes stale (a new team has no opponent yet):
  // data-auto-submit-clear-param="vs".
  submit(event) {
    clearTimeout(this.timer)
    const stale = event?.params?.clear
    if (stale && this.element.elements[stale]) this.element.elements[stale].value = ""
    const empty = [...this.element.elements].filter((field) => field.name && !field.disabled && field.value === "")
    empty.forEach((field) => { field.disabled = true })
    this.element.requestSubmit()
    empty.forEach((field) => { field.disabled = false })
  }

  later() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.submit(), 350)
  }
}
