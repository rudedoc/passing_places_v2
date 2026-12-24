import { Controller } from "@hotwired/stimulus"
import * as L from "leaflet"

// The public map: one mark per place, [{ lat, lng, metres, html }], and the
// mark is the precision. A spot the book names is a solid dot; anything vaguer
// is a translucent circle as wide as the doubt, never smaller than a dot, so it
// still shows with all Ireland in view. Daylight sign green, whatever the page,
// because the map tiles are daylight. A still map (a picture of one story's
// mark, on the front page) cannot be dragged or zoomed, so it never catches a
// finger scrolling the page.
const SIGN = "#1f6f4f"
const SMALLEST = 6 // pixels

export default class extends Controller {
  static values = { points: Array, still: Boolean }

  connect() {
    const still = this.stillValue
      ? { dragging: false, touchZoom: false, doubleClickZoom: false, boxZoom: false, keyboard: false, zoomControl: false }
      : {}
    this.map = L.map(this.element, { scrollWheelZoom: false, zoomSnap: 0.5, ...still })
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 18, attribution: "&copy; OpenStreetMap contributors"
    }).addTo(this.map)

    this.circles = []
    const bounds = L.latLngBounds([])
    // The widest first, so a dot is never under a circle.
    const points = [...this.pointsValue].sort((a, b) => b.metres - a.metres)
    for (const point of points) {
      const at = L.latLng(point.lat, point.lng)
      const mark = point.metres > 0
        ? L.circleMarker(at, { radius: SMALLEST, color: SIGN, weight: 1.5, fillColor: SIGN, fillOpacity: 0.18 })
        : L.circleMarker(at, { radius: SMALLEST, color: "#ffffff", weight: 2, fillColor: SIGN, fillOpacity: 1 })
      mark.bindPopup(point.html, { maxWidth: 260, maxHeight: 280 }).addTo(this.map)
      if (point.metres > 0) this.circles.push({ mark, metres: point.metres, lat: point.lat })
      bounds.extend(at.toBounds(Math.max(point.metres * 2, 600)))
    }

    if (bounds.isValid()) this.map.fitBounds(bounds, { padding: [16, 16], maxZoom: 15 })
    else this.map.setView([53.4, -7.9], 7)
    this.map.on("zoomend", () => this.resize())
    this.resize()
  }

  // Each circle's radius in pixels at this zoom.
  resize() {
    const zoom = this.map.getZoom()
    for (const { mark, metres, lat } of this.circles) {
      const metresPerPixel = 40075016.686 * Math.cos(lat * Math.PI / 180) / Math.pow(2, zoom + 8)
      mark.setRadius(Math.max(SMALLEST, metres / metresPerPixel))
    }
  }

  disconnect() {
    this.map?.remove()
  }
}
