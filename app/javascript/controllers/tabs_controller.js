import { Controller } from "@hotwired/stimulus"

// One selected tab among tab targets, one visible panel among panel targets
// Tabs carry data-state="active|inactive" for styling.
export default class extends Controller {
  static targets = ["tab", "panel"]
  static values = { index: { type: Number, default: 0 } }

  connect() { this.show() }

  select(event) { this.indexValue = Number(event.currentTarget.dataset.index) }

  indexValueChanged() { this.show() }

  navigate(event) {
    const keys = ["ArrowRight", "ArrowDown", "ArrowLeft", "ArrowUp", "Home", "End"]
    if (!keys.includes(event.key)) return
    event.preventDefault()
    const count = this.tabTargets.length
    if (event.key === "Home") this.indexValue = 0
    else if (event.key === "End") this.indexValue = count - 1
    else this.indexValue = (this.indexValue + (["ArrowRight", "ArrowDown"].includes(event.key) ? 1 : -1) + count) % count
    this.show()
    this.tabTargets[this.indexValue].querySelector("[role=tab]")?.focus()
  }

  show() {
    this.tabTargets.forEach((tab, i) => {
      const active = i === this.indexValue
      tab.dataset.state = active ? "active" : "inactive"
      const button = tab.querySelector("[role=tab]")
      if (button) {
        button.setAttribute("aria-selected", String(active))
        button.tabIndex = active ? 0 : -1
      }
    })
    this.panelTargets.forEach((panel, i) => { panel.hidden = i !== this.indexValue })
  }
}
