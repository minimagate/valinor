import { Controller } from "@hotwired/stimulus"

// Keeps the newest text in view while an answer streams, unless the reader
// has scrolled up to re-read something.
export default class extends Controller {
  static values = { initial: Boolean }

  connect() {
    this.following = true
    this.onScroll = () => { this.following = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 80 }
    window.addEventListener("scroll", this.onScroll, { passive: true })
    this.observer = new MutationObserver(() => { if (this.following) window.scrollTo({ top: document.documentElement.scrollHeight }) })
    this.observer.observe(this.element, { childList: true, subtree: true, characterData: true })
    if (this.initialValue && this.element.querySelector(".message")) window.scrollTo({ top: document.documentElement.scrollHeight })
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    this.observer.disconnect()
  }
}
