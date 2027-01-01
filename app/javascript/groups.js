// Marks on a crowded map too close to tell apart or to choose between become one bubble,
// numbered with the stories at them, where the place with most of them is. Bubbles that
// would touch are joined again until none do.
const SMALL = 28 // pixels: the room one story takes, enough for a finger
const HALO = 8   // round a bubble of several places

// A mark's width in pixels: wider the more stories, and a halo more for several places.
const room = ({ marks, stories }) =>
  stories === 1 ? SMALL : Math.round(Math.min(24 + 5 * Math.log2(stories), 56)) + (marks.length > 1 ? HALO : 0)

// [{ at, marks, stories, size }], most stories first, where project gives a point's pixels.
export function groups(points, project) {
  let all = points.map(point => ({ at: project(point), marks: [point], stories: point.stories }))
  for (const one of all) one.size = room(one)
  const most = (a, b) => b.stories - a.stories
  for (let before = Infinity; all.length < before;) {
    before = all.length
    const kept = []
    for (const one of all.sort(most)) {
      const near = kept.find(({ at, size }) => (at.x - one.at.x) ** 2 + (at.y - one.at.y) ** 2 < ((size + one.size) / 2) ** 2)
      if (near) {
        near.marks.push(...one.marks)
        near.stories += one.stories
        near.size = room(near)
      } else kept.push(one)
    }
    all = kept
  }
  return all.sort(most)
}

// The space each group takes: [left, top, right, bottom].
export const spaces = all => all.map(({ at, size }) => [at.x - size / 2, at.y - size / 2, at.x + size / 2, at.y + size / 2])

// The side of a group where a label this wide and high is clear of all the spaces taken,
// and takes its own; none where there is no room.
export function sideFor({ at, size }, [width, height], taken) {
  for (const [side, left] of [["right", at.x + size / 2], ["left", at.x - size / 2 - width]]) {
    const right = left + width, top = at.y - height / 2, bottom = at.y + height / 2
    if (!taken.every(box => right <= box[0] || left >= box[2] || bottom <= box[1] || top >= box[3])) continue
    taken.push([left, top, right, bottom])
    return side
  }
}
