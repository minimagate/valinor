import { Controller } from "@hotwired/stimulus"

// Enter sends, Shift+Enter inserts a line break; the field grows with its text.
export default class extends Controller {
  static targets = ["input"]

  connect() { this.grow() }

  key(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing) return
    event.preventDefault()
    if (this.inputTarget.value.trim() === "") return
    this.element.requestSubmit()
  }

  grow() {
    const input = this.inputTarget
    input.style.height = "auto"
    input.style.height = `${Math.min(input.scrollHeight, 240)}px`
  }

  reset() {
    this.inputTarget.value = ""
    this.grow()
  }
}
