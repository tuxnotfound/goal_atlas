import { Controller } from "@hotwired/stimulus"

// Copies a piece of text, for people whose browser has no mail program set up, where an email
// link does nothing. Tries the clipboard, then the older copy command, and says which way it went.
export default class extends Controller {
  static targets = ["button", "status"]
  static values = { text: String }

  connect() {
    this.label = this.buttonTarget.textContent
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  copy() {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(this.textValue).then(() => this.done(true), () => this.oldWay())
    } else {
      this.oldWay()
    }
  }

  oldWay() {
    const field = document.createElement("textarea")
    field.value = this.textValue
    field.setAttribute("readonly", "")
    field.style.position = "fixed"
    field.style.opacity = "0"
    document.body.appendChild(field)
    field.select()
    let copied = false
    try {
      copied = document.execCommand("copy")
    } catch {
      copied = false
    }
    field.remove()
    this.done(copied)
  }

  done(copied) {
    this.buttonTarget.textContent = copied ? "Copied" : "Could not copy"
    this.statusTarget.textContent = copied ? "Address copied." : "Could not copy. Select the address to copy it."
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      this.buttonTarget.textContent = this.label
      this.statusTarget.textContent = ""
    }, 2400)
  }
}
