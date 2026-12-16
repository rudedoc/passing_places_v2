# Passing Places

Books about Irish places, read into stories, each put on the map no more precisely than
the book's own words allow. This is a fresh start after `../dark_drive` (the first app) and
`../passing_places` (an unfinished rewrite of its pipeline). Both grew complicated fast, and
in both it was hard to tell why a story landed in the wrong place. This app is built so
that question can always be answered.

## The eight steps

Each step is one small class in `app/steps`, saves its output in its own table, and has
its own page. Every output row points at the row it was made from.

| # | Class | Reads | Writes | Page |
|---|---|---|---|---|
| 1 | `LoadBook`, or `LoadScan` for a scan | the original text | `books.text`: header and licence cut, lines joined; for a scan, page numbers and running heads dropped, broken paragraphs and words joined (`books.load_report` counts each change) | Text |
| 2 | `MeasureBook` | `books.text` | `measurements`: how clean the text is, how many places it names, and the gate's verdict | Measure |
| 3 | `SplitBook` | `books.text` | `passages`: whole paragraphs, about 4,000 characters, never across a heading | Passages |
| 4 | `ExtractStories` | a passage | `extractions`, `stories`: quote, place name, words for where, kind of place, larger place, each checked against the book | Stories |
| 5 | `LookUpPlace` | a story's place name | `lookups`: every name asked of Logainm (if none is found, the larger place the book gives, marked so) and every place answered | Lookups |
| 6 | `ChoosePlace` | a lookup | `choices`: one place or none, the rule that decided, why each candidate was dropped | Choices |
| 7 | `PinPlace` | a choice | `pins`: a point and its precision, or why there is none | Map |
| 8 | `DescribePlace` | a chosen place | `wikidata_entries`: the Wikidata entry giving its Logainm id (description, kinds, Irish name, picture, Wikipedia article), or why there is none. Context for telling a story, never evidence of where | Wikidata |

## The gate

`MeasureBook` measures each loaded text before money is spent on it. Its **gates** say
whether the text is fit to read: unknown words, garbled OCR, words split at line ends,
page furniture (page numbers, running heads), and broken paragraphs (ones that start in
lowercase). A book over any limit is not read for
stories unless a reason is recorded (below). Its **signals** say whether a book is worth reading: place names
per 1,000 words, how many have namesakes in other counties, and how many are in Dublin or
Meath. They block nothing. `/measurements` sets every book side by side.

The limits sit above every proofread Gutenberg book. They are provisional: once stories
are checked by hand, the findings must show whether the metrics predict wrong pins. Until
then a narrow failure is a judgement, not a no: a book that fails is read only if
`config/books.yml` records why under `read_despite_gate`, and its pages show the reason.

Each story also has a trace page (`/stories/:id`) that shows the steps side by side,
with the passage, the quote and place name highlighted, and every candidate on a map.

## The hand-check

Only a person's answers count when the steps are scored. Each story's page opens with a
form: is it a story, where does it happen (one of Logainm's candidates, another Logainm
place by its id or link, an Irish place Logainm lacks, a place abroad, nowhere in
particular, or unsure), and
how precisely the book places it (a spot, street, townland, town, parish, barony or county). The
answer is kept in `checks` by Logainm id, so it outlasts re-choosing. Saving goes to the
next unchecked story. Claude answers when asked; its answers are marked "by Claude" until
a person saves them, and those it was unsure of begin their note with "Unsure:".
`/checks?show=unsure` lists those; when no story is left unchecked, saving opens the next.

A story is what ExtractStories asks for: something that happened, or is told as having
happened, at a place, where one can say who did what there. A bare record of an event
counts ("Malchus died at Mellifont", decided 14 December, for now); scenery, ownership,
leases, inscriptions and a family's or district's history summed up do not.
`/checks` lists every answer beside the current choice, with a verdict: right, coarse (the
steps chose a larger place that holds the answer), too precise (one inside it), near
(another place within 3 km), wrong, missed (the steps chose nothing), rightly none, unsure,
or not a story. A place Logainm lacks (a hotel, an abbey) is answered with the Logainm
place that holds it, its street or town, and scored against that; so rightly none is left
for stories abroad or set nowhere in particular.

Logainm answers are cached in `places` and `place_searches`, so a name is asked once.
Every model call is kept in `llm_calls` with its prompt, answer and cost (`/llm_calls/:id`).

## Where a wrong pin can come from

Because Lookup and Choose are separate steps, every wrong pin has one cause:

1. **Extraction** took the wrong words for where, or none (Stories page, ✗ marks).
2. **Lookup**: the right place was not among Logainm's candidates (old spellings, names Logainm lacks).
3. **Choice**: the right place was among the candidates and another was chosen (namesakes).
4. **Pin**: the right place was chosen, but its point is coarser than the story (a town's centre).

## Running it

```sh
bin/setup --skip-server
bin/rails books:import              # config/books.yml → books
bin/rails places:import_previous    # once: the Logainm cache from ../passing_places
bin/rails pipeline:load             # step 1, every book (or pipeline:load[killarney])
bin/rails pipeline:measure          # step 2: the gate
bin/rails pipeline:split            # step 3
bin/rails pipeline:price            # what step 4 would cost for cleared books; calls nothing
SPEND=yes bin/rails "pipeline:extract[killarney]"   # step 4: calls the model, costs money
SPEND=yes PASSAGES=20 bin/rails "pipeline:extract[killarney]"   # a sample of 20 passages
PASSAGES=20 bin/rails "pipeline:price[development]"  # the 9 books the steps are developed on
bin/rails pipeline:recheck          # step 4's checks again, on the saved answers; calls nothing
FORCE=1 bin/rails pipeline:clear    # delete step 4's output and all after it, to read afresh
bin/rails pipeline:lookup           # steps 5–7 (pipeline:choose re-runs 6–7, pipeline:pin 7)
bin/rails pipeline:describe         # step 8: Wikidata, for every chosen place; no key needed
bin/dev                             # http://localhost:3000
```

Step 4 needs an OpenRouter key and step 5 a Gaois (Logainm) key, from `OPENROUTER_API_KEY`
and `GAOIS_API_KEY` or from credentials `openrouter.api_key` and `gaois.api_key`
(`bin/rails credentials:edit`). Model calls stop at `LLM_DAILY_BUDGET_USD` (default $10).

Running a step again deletes what the later steps made from its output. Load and split
refuse to delete stories unless given `FORCE=1`. Extraction skips books the gate has not
cleared, and there is no flag to force it: record the reason in `config/books.yml`.

MeasureBook and LoadScan judge words against a dictionary: the system's word list
(`/usr/share/dict/words`) and `config/vocabulary.txt`, every lowercase word that at least
two of the proofread Gutenberg books use, which adds the inflections and British spellings
the system list lacks. `bin/rails books:vocabulary` writes it again; measure again after.
MeasureBook also reads Logainm's Administrative Names (68,362 names,
`storage/logainm/administrative_names.tsv`, not in Git; Digital Repository of Ireland, DOI
10.7486/DRI.j673fb23q, CC BY-SA 4.0: attribute Logainm.ie and DCU Gaois).

## The plan

1. **Pipeline, simply, end to end.** Done 13 December: the steps, their pages, the first
   14 books loaded and split.
2. **Measure the books, and gate extraction on it.** Done 13 December: `MeasureBook`, 31
   books measured. All 23 Gutenberg books pass.
3. **Load scans properly.** Done 13 December: `LoadScan`. Three of the eight scans now
   pass (see FINDINGS.md).
4. **Choose the Dublin and Meath books** from the measurements.
5. **Read a sample** and look at every page before spending more. Done 13 December: 20
   passages from each of three Dublin books, $0.22 (see FINDINGS.md).
6. **Hand-check the stories** at `/checks`: is it a story, which place, if any, is right,
   and how precisely the book places it. The first sample's 114 were answered 13–14
   December, mostly by Claude, and showed extraction and LookUpPlace worst (FINDINGS.md);
   extract-v3 and lookup-v2 followed, and those answers were cleared with the stories.
   The development set's 270 stories (178 passages, 9 books, extract-v3) were answered
   15 December by Claude; lookup-v3 (16 December) fixed two of them, and lookup-v4 and
   choose-v4 placed 15 missed stories at their county or town. On 16 December Claude
   answered the 16 stories of the two passages read again, and decided the 66 it had marked
   unsure against the book's text, so all 286 have an answer and none is unsure. Next: a
   person checks 20 of Claude's answers at random, which measures how far they can be trusted.
7. **Score each step** against those answers, sort every wrong pin into the four causes
   above, check whether the measurements predicted them, and write it in FINDINGS.md.
8. **Improve only the worst step**, under a new version, and score again.
9. **Read the rest** of the chosen books (`pipeline:price` says what it costs).

**Parked, 13 December: places beyond Logainm.** In the first sample, 39 of 114 stories had
no Logainm place (Dublin streets and buildings, places abroad), and all 17 pinned stories
about a castle, church, house or well were pinned at a settlement, townland or parish.
Candidates: Wikidata (links to Logainm and the buildings inventory; CC0), OpenStreetMap
(streets, sites, townland boundaries; ODbL, share-alike), the Sites and Monuments Record
(castles, churches, wells by townland), the National Inventory of Architectural Heritage.
If taken up: Logainm stays the anchor, and each other source is one small step after
ChoosePlace with one job (refine a place within the chosen one, or fill a name Logainm
lacks inside the book's area), with its own page; every pin says which source gave its
point. First compare Wikidata and OpenStreetMap on the 39 missing names and 17 site
stories, judged by hand, and build only the source that wins. Resumes once the earlier
steps' open items are settled.

**Taken up, 16 December: Wikidata, for context.** Measured against the hand-check
(FINDINGS.md), Wikidata is too noisy to check choices but adds context to a chosen place:
`DescribePlace` (step 8) joins it by Logainm id, never by name, and never as evidence of
where. We keep Wikidata's own fields (CC0) and links; Wikipedia's text (CC BY-SA) is linked,
not copied, and Commons pictures are shown linked to their page, which gives author and
licence. Next, if wanted: Wikidata's other names as extra candidates for LookUpPlace
(Kingstown for Dún Laoghaire). OpenStreetMap and the monument inventories stay parked.

Not in scope until the findings ask for it: the encounter engine, narration, mobile.

## Books

`config/books.yml` lists the candidates: 23 proofread Gutenberg texts and 8 Internet Archive
scans. 17 of them are about Dublin and Meath. The 14 others, from the first set, cover kinds
and areas across Ireland and are kept as a baseline of proofread text. Texts are kept in
`storage/books` (not in Git) and checked against the SHA-256 in the list. A book whose
author or editor has no known death year is `internal_research` until checked.
