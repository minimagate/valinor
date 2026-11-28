import { Controller } from "@hotwired/stimulus"

// Measures how much of a one-line title is cut off, so the stylesheet can fade
// its end and slide the rest into view on hover. Re-measures when the maths in
// the title is typeset or the column changes width.
export default class extends Controller {
  connect() {
    this.text = this.element.firstElementChild
    this.observer = new ResizeObserver(() => this.measure())
    this.observer.observe(this.element)
    this.observer.observe(this.text)
    this.measure()
  }

  disconnect() {
    this.observer.disconnect()
  }

  measure() {
    const hidden = Math.ceil(this.text.offsetWidth - this.element.clientWidth)
    this.element.classList.toggle("clipped", hidden > 1)
    this.element.style.setProperty("--shift", `${Math.max(hidden, 0)}px`)
    this.element.style.setProperty("--dur", `${Math.min(Math.max(hidden / 110, 0.6), 4).toFixed(2)}s`)
  }
}
