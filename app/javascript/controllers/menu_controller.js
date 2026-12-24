import { Controller } from "@hotwired/stimulus"

// The header's menu on a phone, as Salient's: the button opens a panel under the header,
// and a tap outside it, a link in it or Escape closes it.
export default class extends Controller {
  static targets = ["button", "panel", "backdrop", "open", "closed"]

  toggle() { this.set(this.panelTarget.hidden) }

  close() { this.set(false) }

  closeOnEscape(event) { if (event.key === "Escape") this.close() }

  set(open) {
    this.panelTarget.hidden = !open
    this.backdropTarget.hidden = !open
    this.openTarget.classList.toggle("opacity-0", !open)
    this.closedTarget.classList.toggle("opacity-0", open)
    this.buttonTarget.setAttribute("aria-expanded", String(open))
  }
}
