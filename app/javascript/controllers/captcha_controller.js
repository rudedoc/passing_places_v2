import { Controller } from "@hotwired/stimulus"

// "I am not a robot" (Captcha): ticking the box finds the number whose SHA-256, after the
// salt, is the hash the server gave. Send waits until it is found.
export default class extends Controller {
  static targets = ["box", "number", "status", "send"]
  static values = { salt: String, hash: String, numbers: Number }

  async solve() {
    if (!this.boxTarget.checked || this.numberTarget.value) return

    this.sendTarget.disabled = true
    this.statusTarget.textContent = "Checking…"
    const found = await this.find().catch(() => null)
    this.sendTarget.disabled = false
    this.boxTarget.checked = found !== null
    this.numberTarget.value = found ?? ""
    this.statusTarget.textContent = found === null ? "This browser could not do the check. Please try another." : "Thank you."
  }

  async find() {
    const encoder = new TextEncoder()
    for (let number = 0; number < this.numbersValue; number++) {
      const bytes = new Uint8Array(await crypto.subtle.digest("SHA-256", encoder.encode(this.saltValue + number)))
      if (Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("") === this.hashValue) return number
    }
    return null
  }
}
