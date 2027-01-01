import * as L from "leaflet"

// What the public maps share: daylight sign green, whatever the page, because the map tiles
// are daylight, and a map that opens on all its points and the doubt around them.
export const SIGN = "#1f6f4f"

export function openMap(element, points, options = {}) {
  element.replaceChildren() // a page gone back to still has its last map's pieces
  const map = L.map(element, { scrollWheelZoom: false, zoomSnap: 0.5, ...options })
  L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
    maxZoom: 18, attribution: "&copy; OpenStreetMap contributors"
  }).addTo(map)
  const bounds = L.latLngBounds([])
  for (const { lat, lng, metres } of points) bounds.extend(L.latLng(lat, lng).toBounds(Math.max(metres * 2, 600)))
  if (bounds.isValid()) map.fitBounds(bounds, { padding: [16, 16], maxZoom: 15 })
  else map.setView([53.4, -7.9], 7)
  return map
}
