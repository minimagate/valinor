import { Controller } from "@hotwired/stimulus"

// Typesets the .math spans the server leaves in rendered Markdown, including
// ones that arrive later through Turbo Streams while an answer is written.
export default class extends Controller {
  connect() {
    this.pending = false
    this.observer = new MutationObserver(() => this.schedule())
    this.observer.observe(this.element, { childList: true, subtree: true })
    window.addEventListener("load", this.schedule)
    this.schedule()
  }

  disconnect() {
    this.observer.disconnect()
    window.removeEventListener("load", this.schedule)
  }

  schedule = () => {
    if (this.pending) return
    this.pending = true
    requestAnimationFrame(() => { this.pending = false; this.render() })
  }

  render() {
    if (!window.katex) return
    this.element.querySelectorAll(".math:not([data-typeset])").forEach((node) => {
      node.dataset.typeset = "true"
      try {
        window.katex.render(node.dataset.tex, node, {
          displayMode: node.classList.contains("math-display"), throwOnError: false, trust: false, strict: "ignore"
        })
      } catch (_error) { /* leave the TeX source visible */ }
    })
  }
}
