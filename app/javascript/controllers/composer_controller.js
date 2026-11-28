import { Controller } from "@hotwired/stimulus"

// Enter sends, Shift+Enter inserts a line break; the field grows with its text.
export default class extends Controller {
  static targets = ["input"]
  static values = { autofocus: Boolean }

  connect() {
    this.grow()
    if (!this.autofocusValue) return
    const input = this.inputTarget
    input.focus({ preventScroll: true })
    input.setSelectionRange(input.value.length, input.value.length)
  }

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
