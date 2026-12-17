import { Controller } from "@hotwired/stimulus"

// Keys for the review page: U or 1 marks it right, D or 2 wrong, S skips to
// the next unmarked, and the arrow keys move to the story before or after.
const KEYS = { u: "up", 1: "up", d: "down", 2: "down", s: "skip", ArrowLeft: "previous", ArrowRight: "next" }

export default class extends Controller {
  static targets = [ "up", "down", "skip", "previous", "next" ]

  key(event) {
    if (event.metaKey || event.ctrlKey || event.altKey || event.target.closest("input, textarea, select")) return
    const name = KEYS[event.key]
    const target = name && this.targets.find(name)
    if (!target) return

    event.preventDefault()
    target.tagName === "FORM" ? target.requestSubmit() : target.click()
  }
}
