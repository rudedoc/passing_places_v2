import { Controller } from "@hotwired/stimulus"
import * as L from "leaflet"

// A Leaflet map of points: [{ lat, lng, colour, radius, html }].
export default class extends Controller {
  static values = { points: Array }

  connect() {
    this.map = L.map(this.element, { scrollWheelZoom: false }).setView([53.4, -7.9], 7)
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 18, attribution: "&copy; OpenStreetMap contributors"
    }).addTo(this.map)

    const markers = this.pointsValue.map((point) =>
      L.circleMarker([point.lat, point.lng], {
        radius: point.radius || 7, color: point.colour, fillColor: point.colour, fillOpacity: 0.6, weight: 2
      }).bindPopup(point.html, { maxHeight: 300 }).addTo(this.map)
    )
    if (markers.length) this.map.fitBounds(L.featureGroup(markers).getBounds().pad(0.2), { maxZoom: 12 })
  }

  disconnect() {
    this.map?.remove()
  }
}
