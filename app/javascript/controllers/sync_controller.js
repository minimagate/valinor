import { Controller } from "@hotwired/stimulus"

// Live answers arrive over a websocket, which can drop (a sleeping laptop, a
// flaky tab) and never replays what it missed. While an answer is streaming and
// nothing has arrived for a few seconds, ask the server for the current state.
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.touched = Date.now()
    this.observer = new MutationObserver(() => { this.touched = Date.now() })
    this.observer.observe(this.element, { childList: true, subtree: true, characterData: true })
    this.onVisible = () => { if (!document.hidden && this.streaming) this.sync() }
    document.addEventListener("visibilitychange", this.onVisible)
    this.timer = setInterval(() => { if (this.streaming && Date.now() - this.touched > 5000) this.sync() }, 2000)
  }

  disconnect() {
    clearInterval(this.timer)
    this.observer.disconnect()
    document.removeEventListener("visibilitychange", this.onVisible)
  }

  get streaming() {
    return this.element.querySelector('.message[data-status="streaming"]') !== null
  }

  async sync() {
    if (this.syncing) return
    this.syncing = true
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "text/vnd.turbo-stream.html" } })
      if (response.ok) window.Turbo.renderStreamMessage(await response.text())
    } catch {
      // offline or server stopped: try again on the next tick
    } finally {
      this.touched = Date.now()
      this.syncing = false
    }
  }
}
