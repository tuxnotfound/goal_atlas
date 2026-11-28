import { Controller } from "@hotwired/stimulus"

// Keeps the box someone is typing in when the list around it is redrawn: the new box gets the
// focus back with what was typed meanwhile, and asks again when that differs from the answer.
// Put it on the turbo-frame: data-action="turbo:before-frame-render->frame-focus#keep
// turbo:frame-render->frame-focus#restore".
export default class extends Controller {
  keep() {
    const active = document.activeElement
    const typing = active && this.element.contains(active) && active.matches("input[name]")
    this.kept = typing ? { name: active.name, value: active.value, start: active.selectionStart, end: active.selectionEnd } : null
  }

  restore() {
    if (!this.kept) return
    const field = this.element.querySelector(`input[name="${CSS.escape(this.kept.name)}"]`)
    if (!field) return
    const changed = field.value !== this.kept.value
    field.value = this.kept.value
    field.focus()
    if (field.setSelectionRange) field.setSelectionRange(this.kept.start, this.kept.end)
    if (changed) field.dispatchEvent(new Event("input", { bubbles: true }))
    this.kept = null
  }
}
