import { Controller } from "@hotwired/stimulus"
import * as L from "leaflet"
import { counties, groups, sideFor, spaces, sparse } from "groups"
import { openMap } from "public_map"

// A map of many places, [{ key, lat, lng, metres, stories, name, county, doubt, title, year }], with a
// panel of their stories beside it. Any point of inner Dublin is in some 26 places' circles
// at every zoom, so none is drawn here (a story's own map has its circle): a place is
// solid where the book names the spot and hollow for anything vaguer, and the panel says
// how vague; places that would touch are one bubble, and with all Ireland in view those of
// a county are. Choosing a place tells its stories in the panel; choosing a bubble zooms in
// on it, and tells them too when its places are few. Each mark has its name and best story
// where there is room: close in, and from further out where marks are few.
const FEW = 6 // places: a bubble of no more is told
const CLOSE = 13 // zoom: marks are labelled however crowded, and the panel tells stories
const FAR = 8 // zoom: further out, with all Ireland in view, a bubble is a county's and has no label
const FARTHEST = 6 // zoom: further out again, counties are too close for a bubble each
const CLOSEST = 16 // zoom: no bubble zooms in further
const TOLD = 8 // places in view whose stories are told at once
const LISTED = 60 // places in view listed by name
const LABEL = [176, 38] // pixels, as .pp-label
const DATED = [176, 52] // with the year its book was published

const count = (number, one, many) => `${number.toLocaleString("en-IE")} ${number === 1 ? one : many}`
const stories = points => points.reduce((sum, point) => sum + point.stories, 0)
const element = (name, className, ...content) => {
  const made = Object.assign(document.createElement(name), { className })
  made.append(...content)
  return made
}

export default class extends Controller {
  static targets = ["map", "panel"]
  static values = { points: Array, url: String, book: String }

  connect() {
    this.points = this.pointsValue.sort((a, b) => b.stories - a.stories)
    this.texts = new Map()
    this.chosen = []
    this.map = openMap(this.mapTarget, this.points)
    this.layer = L.layerGroup().addTo(this.map)
    this.map.on("zoomend", () => this.group()).on("moveend", () => this.moved()).on("click", () => this.clear())
    this.group()
    const last = history.state?.crowd // gone back to: where it was
    if (last) {
      this.chosen = this.points.filter(({ key }) => last.chosen.includes(key))
      this.map.setView(last.at, last.zoom, { animate: false })
      if (this.chosen.length) this.tellChosen()
    } else this.moved()
  }

  disconnect() {
    clearTimeout(this.soon)
    this.map?.remove()
  }

  group() {
    this.layer.clearLayers()
    const zoom = this.map.getZoom(), project = point => this.map.project(point)
    this.all = zoom >= FARTHEST && zoom < FAR ? counties(this.points, project, zoom < 7 ? 1 : 1.25) : groups(this.points, project)
    for (const group of this.all) group.place = this.map.unproject(group.at)
    this.waiting = this.all
    this.taken = spaces(this.all)
    this.drawn = []
  }

  moved() {
    // Only the marks in view or near it: a phone is slow to draw a thousand.
    const near = this.map.getBounds().pad(0.5)
    this.waiting = this.waiting.filter(group => !near.contains(group.place) || void this.draw(group))
    this.remember()
    clearTimeout(this.soon)
    if (!this.chosen.length) this.soon = setTimeout(() => this.tellInView(), 150)
  }

  draw(group) {
    const { marks, size, county } = group
    const [point] = marks
    const kind = marks.length > 1 ? county ? "county" : "several" : point.metres > 0 ? "hollow" : "dot"
    const face = element("span", `pp-mark pp-mark--${kind}`, group.stories > 1 ? group.stories : "")
    if (group.stories > 1) face.style.width = face.style.height = `${size - ({ several: 8, county: 4 }[kind] || 0)}px`
    const name = marks.length === 1 ? point.name : county || `${point.name} and ${marks.length - 1} more`
    const told = `${name}: ${count(group.stories, "story", "stories")}`
    const html = element("span", "contents", face)
    const zoom = this.map.getZoom()
    const roomy = zoom >= CLOSE || (zoom >= FAR && marks.length <= FEW && sparse(group, this.all))
    const dated = roomy && point.year && sideFor(group, DATED, this.taken)
    const side = dated || (roomy && sideFor(group, LABEL, this.taken))
    if (side) {
      const year = dated ? [element("small", "", `Published ${point.year}`)] : []
      html.append(element("span", `pp-label pp-label--${side}`, element("b", "", name), element("span", "", point.title), ...year))
    }

    const mark = L.marker(group.place, { riseOnHover: true, icon: L.divIcon({ className: "pp-target", iconSize: [size, size], html }) }).addTo(this.layer)
    mark.getElement().setAttribute("aria-label", told)
    if (!side) mark.getElement().title = told
    mark.on("click keypress", ({ type, originalEvent }) => {
      if (type === "click" || originalEvent.key === "Enter") this.open(marks)
    })
    this.drawn.push([mark.getElement(), marks])
    this.light()
  }

  // A place is told where it is. A bubble zooms in, by steps, and one of a few places is told
  // as well; close in those only are told, for street by street a reader is lost.
  open(marks) {
    const zoom = this.map.getZoom()
    const few = marks.length <= FEW || zoom >= CLOSEST
    few ? this.choose(marks) : this.clear()
    if (marks.length === 1 || zoom >= (few ? CLOSE : CLOSEST)) return
    const bounds = L.latLngBounds(marks)
    const fit = this.map.getBoundsZoom(bounds, false, L.point(60, 60))
    this.map.setView(bounds.getCenter(), Math.min(Math.max(fit, zoom + 1), zoom + 2.5, few ? CLOSE + 1 : CLOSEST))
  }

  choose(points) {
    this.chosen = [...points].sort((a, b) => b.stories - a.stories)
    this.light()
    this.remember()
    this.tellChosen()
    this.panelTarget.scrollIntoView({ block: "nearest", behavior: "smooth" })
  }

  clear() {
    if (!this.chosen.length) return
    this.chosen = []
    this.light()
    this.remember()
    this.tellInView()
  }

  // From the panel: one place, by its key (which Stimulus reads as a number when it is one).
  pick({ params }) {
    this.choose(this.points.filter(({ key }) => key === String(params.key)))
  }

  // A place pointed at in the panel is lit on the map, with any chosen.
  point({ params }) {
    this.light([...this.chosen, ...this.points.filter(({ key }) => key === String(params.key))])
  }

  unpoint() {
    this.light()
  }

  zoomTo() {
    const bounds = L.latLngBounds([])
    for (const { lat, lng, metres } of this.chosen) bounds.extend(L.latLng(lat, lng).toBounds(Math.max(metres * 2, 300)))
    this.map.fitBounds(bounds, { maxZoom: CLOSEST })
  }

  light(points = this.chosen) {
    for (const [mark, marks] of this.drawn) mark.classList.toggle("is-chosen", marks.some(point => points.includes(point)))
  }

  remember() {
    const crowd = { at: this.map.getCenter(), zoom: this.map.getZoom(), chosen: this.chosen.map(({ key }) => key) }
    history.replaceState({ ...history.state, crowd: { ...crowd, at: [crowd.at.lat, crowd.at.lng] } }, "")
  }

  tellChosen() {
    const back = this.button("← All in view", "clear")
    const zoom = this.button("Zoom to it", "zoomTo")
    this.tell(element("div", "flex justify-between gap-4", back, zoom), this.chosen, this.chosen.length === 1)
  }

  tellInView() {
    const view = this.map.getBounds()
    const inside = this.points.filter(point => view.contains(point))
    const close = this.map.getZoom() >= CLOSE || inside.length <= TOLD
    const head = inside.length
      ? `${count(stories(inside), "story", "stories")} in view, at ${count(inside.length, "place", "places")}`
      : "No stories in view. Zoom out, or move the map."
    this.tell(element("p", "font-medium", head), inside, false, close ? TOLD : 0)
  }

  // The head and the places by name at once, then, for the first of them, their stories when
  // the server has sent them (all, or each one's best); still their names if it cannot.
  async tell(head, places, whole, told = places.length) {
    const turn = this.turn = Symbol()
    const url = told && places.length && this.addressOf(places.slice(0, told), whole)
    if (!this.texts.has(url)) this.fill(head, "", places)
    this.panelTarget.scrollTop = 0
    if (!url) return
    const text = await this.ask(url)
    if (text && turn === this.turn) this.fill(head, text, places.slice(told))
  }

  fill(head, text, places) {
    const focused = this.panelTarget.contains(document.activeElement)
    const told = element("div", "")
    told.innerHTML = text
    const list = element("ul", "divide-y divide-hairline", ...places.slice(0, LISTED).map(place => element("li", "", this.row(place))))
    const more = places.length > LISTED ? [element("p", "px-5 py-4 text-sm text-ink-3", `and ${count(places.length - LISTED, "more place", "more places")}: zoom in for them`)] : []
    this.panelTarget.replaceChildren(element("div", "sticky top-0 z-10 border-b border-hairline bg-card px-5 py-3 text-sm", head), told, list, ...more)
    if (focused) this.panelTarget.focus({ preventScroll: true }) // the button pressed is gone
  }

  addressOf(places, whole) {
    const query = new URLSearchParams(places.map(({ key }) => ["at[]", key]))
    if (whole) query.set("whole", "1")
    if (this.bookValue) query.set("book", this.bookValue)
    return `${this.urlValue}?${query}`
  }

  async ask(url) {
    if (!this.texts.has(url)) {
      const answer = await fetch(url).catch(() => null)
      if (!answer?.ok) return
      this.texts.set(url, await answer.text())
    }
    return this.texts.get(url)
  }

  row(place) {
    const button = this.button("", "pick", "group block w-full px-5 py-3 text-left")
    button.dataset.action += " mouseenter->crowd#point mouseleave->crowd#unpoint"
    button.dataset.crowdKeyParam = place.key
    button.append(element("span", "block font-display font-medium text-ink group-hover:text-sign", place.name),
                  element("span", "block text-xs text-ink-3", [count(place.stories, "story", "stories"), place.doubt].filter(Boolean).join(", ")),
                  element("span", "mt-1 block truncate text-sm text-ink-2", place.title))
    return button
  }

  button(text, action, className = "cursor-pointer text-sign") {
    const made = element("button", className, text)
    made.type = "button"
    made.dataset.action = `click->crowd#${action}`
    return made
  }
}
