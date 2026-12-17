# Passing Places

Books about Irish places, read into stories, each put on the map no more precisely than
the book's own words allow. This is a fresh start after `../dark_drive` (the first app) and
`../passing_places` (an unfinished rewrite of its pipeline). Both grew complicated fast, and
in both it was hard to tell why a story landed in the wrong place. This app is built so
that question can always be answered.

## Two sets of pages

The **public pages** are for reading: a map of every story (`/`), each story with the
book's own words and where it happened, each place with what Wikidata says of it, and each
book. They show only published stories (`Story.published`): on the map, with a quote found
in the book, from a book whose `rights_status` is public release. A story's mark says how
sure its place is, as in dark_drive: a dot where the book names the spot, and a circle as
wide as the townland, town or parish where it names no more. **How it works**
(`/how-it-works`, the `Funnel` model) follows the books down to the map, step by step: what
each step kept, what it let go and why, counted from the tables as they stand. Its last
figure is always `Story.published`.

The **admin pages** (`/admin`) are for checking the work: every step's output, with the
workings. They are not protected: anyone who can reach the server can read them.
**Review** (`/admin/reviews`) shows each placed story in turn, in book order, to mark
thumbs up or down: was it put in the right place? Skip leaves one unmarked for later.
Keys: U right, D wrong, S skip, arrows to move.

## The eight steps

Each step is one small class in `app/steps`, saves its output in its own table, and has
its own admin page. Every output row points at the row it was made from.

| # | Class | Reads | Writes | Page |
|---|---|---|---|---|
| 1 | `LoadBook`, or `LoadScan` for a scan | the original text | `books.text`: header and licence cut, lines joined; for a scan, page numbers and running heads dropped, broken paragraphs and words joined (`books.load_report` counts each change) | Text |
| 2 | `MeasureBook` | `books.text` | `measurements`: how clean the text is, and the gate's verdict | Measure |
| 3 | `SplitBook` | `books.text` | `passages`: whole paragraphs, about 4,000 characters, never across a heading | Passages |
| 4 | `ExtractStories` | a passage | `extractions`, `stories`: quote, place name, words for where, kind of place, larger place, each checked against the book | Stories |
| 5 | `LookUpPlace` | a story's place name | `lookups`: every name asked of Logainm (if none is found, the larger place the book gives, marked so) and every place answered | Lookups |
| 6 | `ChoosePlace` | a lookup | `choices`: one place or none, the rule that decided, why each candidate was dropped | Choices |
| 7 | `PinPlace` | a choice | `pins`: a point and its precision, or why there is none | Map |
| 8 | `DescribePlace` | a chosen place | `wikidata_entries`: the Wikidata entry giving its Logainm id (description, kinds, Irish name, picture, Wikipedia article), or why there is none. Context for telling a story, never evidence of where | Wikidata |

## Finding books (step 0)

`FindBooks` searches for books about a target in `config/targets.yml`: a county, or a
smaller place within one. It asks the Internet Archive's catalogue (English texts dated
1700–1930) and Project Gutenberg's (a copy of `pg_catalog.csv` in `storage/gutenberg`, not
in Git) three ways: the target's name in titles and subjects, guarded so the record must
also say Ireland, Irish or "County of Meath"; its towns in titles, guarded by Ireland; and
distinctive terms (monuments, rivers, old names) in titles, unguarded.

Every hit is scored by its catalogue record alone: +3 when the title names the target, +2
a town or term, +1 when the subjects name it, +1 for a word saying what kind of book it is
(history, antiquities, survey, legends, tour…), −5 for one saying it tells no stories
(report, census, sermon, poems, a tale…). A hit scoring 3 or more is kept, unless it is a
book we have or another copy of one; the rest are turned away with the reason. All are
shown at `/admin/candidates`. The score only filters: it ranked barely better than chance
(FINDINGS.md, 17 December).

`RankBooks` then orders the kept books. It sends their records to the model in batches of
40 and asks, for each: is it about the target, how closely (specific, regional, national),
what kind of book, and how much of it is likely to tell what happened at named places there
(very high to low). Low yield goes last; the rest go specific before regional before
national, then by yield, then by FindBooks' rank. Going down that order it checks each book
until 25 are shortlisted: a text file that can be downloaded (not a lending copy), at least
40 KB of it, not another copy of a book above it, and no more than two volumes of one work
(if they yield, the rest are read). A work is known by the first eight words of its title,
or a longer title that begins with a whole shorter one. Below the shortlist nothing is
checked. Everything is saved, with the model's verdict, and shown at `/admin/rankings`.

A book judged once keeps its verdict: running RankBooks again asks only about books not yet
judged, and `bin/rails books:price` prices only those (`FRESH=1` asks about all of them
again). FindBooks updates its rows in place, so searching again keeps the verdicts too.

The verdict is a guess from a title, so it only orders; how densely a text names places
does not predict its yield either (FINDINGS.md, 17 December). What will decide is a
20-passage sample of each shortlisted book, through steps 1–7: pins per passage read. That
stage is not built yet.

## The gate

`MeasureBook` measures each loaded text before money is spent on it. Its **gates** say
whether the text is fit to read: unknown words, garbled OCR, words split at line ends,
page furniture (page numbers, running heads), and broken paragraphs (ones that start in
lowercase). A book over any limit is not read for stories unless a reason is recorded
(below).

The limits sit above every proofread Gutenberg book, and are provisional: a narrow failure
is a judgement, not a no. A book that fails is read only if `config/books.yml` records why
under `read_despite_gate`, and its pages show the reason.

Each story also has a trace page (`/admin/stories/:id`) that shows the steps side by side,
with the passage, the quote and place name highlighted, and every candidate on a map.

## Only what the steps are sure of

The steps never read a person's answers (the hand-check was removed 16 December). A story
is placed only when the steps are sure: the place name is in the book, Logainm has it, and
ChoosePlace's rules leave exactly one place. Anything less is saved as none, with its
reason, and shown on the step's page; a none is never guessed into a pin.

A person may mark each placed story right or wrong (`reviews`, 17 December). The mark is
kept with the place and precision it judged, so a re-run that moves the story asks for it
again. The marks measure the steps; they never change a pin.

A story is what ExtractStories asks for: something that happened, or is told as having
happened, at a place, where one can say who did what there. A bare record of an event
counts ("Malchus died at Mellifont", decided 14 December, for now); scenery, ownership,
leases, inscriptions and a family's or district's history summed up do not.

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
bin/rails books:find                # step 0: search for books about every target; downloads no text
bin/rails "books:find[meath]"       # … about one target in config/targets.yml
bin/rails books:price               # what ranking the kept books not yet judged would cost; calls nothing
SPEND=yes bin/rails books:rank      # step 0: the model orders the kept books; costs money only for new ones
bin/rails books:import              # config/books.yml → books
bin/rails places:import_previous    # once: the Logainm cache from ../passing_places
bin/rails pipeline:load             # step 1, every book (or pipeline:load[butler-trim])
bin/rails pipeline:measure          # step 2: the gate
bin/rails pipeline:split            # step 3
bin/rails pipeline:price            # what step 4 would cost for cleared books; calls nothing
SPEND=yes bin/rails "pipeline:extract[butler-trim]"   # step 4: calls the model, costs money
SPEND=yes PASSAGES=20 bin/rails "pipeline:extract[butler-trim]"   # a sample of 20 passages
FORCE=1 bin/rails pipeline:clear    # delete step 4's output and all after it, to read afresh
bin/rails pipeline:lookup           # steps 5–7 (pipeline:choose re-runs 6–7)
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
two of the 23 proofread Gutenberg books measured on 13 December use, which adds the
inflections and British spellings the system list lacks. It was built once; those books
were dropped 16 December.

## The plan

1. **Pipeline, simply, end to end.** Done 13 December: the steps, their pages, the first
   14 books loaded and split.
2. **Measure the books, and gate extraction on it.** Done 13 December: `MeasureBook`, 31
   books measured. All 23 Gutenberg books pass.
3. **Load scans properly.** Done 13 December: `LoadScan`. Three of the eight scans now
   pass (see FINDINGS.md).
4. **Choose the Dublin and Meath books** from the measurements. Done 14 December: the nine
   in `config/books.yml`. The other 20 measured books, never read for stories, were
   dropped 16 December.
5. **Read a sample** and look at every page before spending more. Done 13 December: 20
   passages from each of three Dublin books, $0.22 (see FINDINGS.md).
6. **Hand-check the stories.** Done, then dropped, 16 December. 286 stories were answered,
   mostly by Claude, and the steps measured against them (FINDINGS.md: 85 placed right, 6
   wrong, 91 left unplaced). Then the hand-check was removed: the steps keep only what they
   are sure of, and nothing is checked by hand.
7. **Improve only the worst step**, judged by its own outcomes and pages, under a new
   version. The last measure: ChoosePlace's book-area rule left the most stories unplaced
   (34 of 91), dropping places the books name outside their counties.
8. **Read the rest** of the chosen books (`pipeline:price` says what it costs).
9. **Find more books**, for Meath, Dublin, Kildare and Wicklow. Started 17 December:
   `FindBooks` searches and filters, `RankBooks` orders and shortlists (step 0). Next:
   download the shortlist, gate it,
   read a 20-passage sample of each, and keep the books whose samples pin the most.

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
stories, and build only the source that wins. Resumes once the earlier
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

`config/books.yml` lists the nine books: three proofread Gutenberg texts and six Internet
Archive scans, about Dublin and Meath. Texts are kept in `storage/books` (not in Git) and
checked against the SHA-256 in the list. A book whose
author or editor has no known death year is `internal_research` until checked.
