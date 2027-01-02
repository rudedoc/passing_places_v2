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
in the book, from a book whose `rights_status` is public release, and not judged wrong or
doubtful where it stands (`db/verdicts.tsv`, below). A story's mark says how
sure its place is, as in dark_drive: a dot where the book names the spot, and a circle as
wide as the townland, town or parish where it names no more. The front page's map and a
book's have too many circles to draw (`crowd_controller.js`, `groups.js`): there a place is a
mark with its number of stories, solid for a spot and hollow for anything wider, and places
that would touch are one bubble, by county with all Ireland in view. Marks carry their names,
a story's title and its book's year where there is room, from further out where they are few. A panel beside the map (under it on
a phone) lists the places in view and, close in or for a place chosen, tells their stories,
best first by step 10's band, each with its book, author and year and the words that placed
it, which open to every step of the placing (`/told`, `ToldController`). Back from a story, the map is where
it was. The public pages are laid out
after Tailwind Plus's Salient template, in the sign green, with dark_drive's contours of
Connemara in the green bands and Fraunces for the books' own words. The front page opens on
dark_drive's map sheet over the contours, then has the map and its legend, five stories that
show each kind of mark in their books' words (`HomeController::EXAMPLES`, each judged right;
one no longer published is left out), the phone app with a published story on its screen
(`HomeController::ON_THE_ROAD`), and figures on the stories. **How it works**
(`/how-it-works`, the `Funnel` model) follows the books down to the map, step by step: what
each step kept, what it let go and why, counted from the tables as they stand. Its last
figure is always `Story.published`.

The front page is kept rendered until the stories change (`Story.version`), as loading them all
takes seconds. **Contact** (`/contact`) keeps a note in the `messages` table for a year, to be read
at `/admin/messages`; it is not mailed. Its “I am not a robot” is our own (`Captcha`). **Privacy** and **Terms** (`/privacy`, `/terms`) say what the
code does: change them together. Search engines may list the public pages (`public/robots.txt`).

The **admin pages** (`/admin`) are for checking the work: every step's output, with the
workings. On the server they ask for a password (`ADMIN_PASSWORD`, name `admin`); on the
laptop they are open.
**Review** (`/admin/reviews`) shows each placed story in turn, in book order, to mark
thumbs up or down: was it put in the right place? Skip leaves one unmarked for later.
Keys: U right, D wrong, S skip, arrows to move. **Landmarks** (`/admin/landmarks`) shows
the monuments and OpenStreetMap tables, and what lies near any place (linked from each
place's page); each book's Landmarks tab shows what FindLandmark found. **Phone**
(`/admin/encounter`) shows what the phone is told at any point and heading, with every
story in reach and why each may or may not be told, and the journeys it has been on.

## The phone

`mobile/` is the Flutter app for a journey, carried over from `../dark_drive/mobile` (24
December 2026); its own README says how to run it. As the phone moves it asks the API
(`/api/v1/journeys`, `Api::V1::JourneysController`) for a story, and `Encounter`
(`encounter-v12`) chooses one: of the published stories whose marks are within 2 km and not
behind a moving traveller, the most worth telling by step 10's band (a good story or set
piece, then worth a mention); of those the longest, in steps of 50 words, then the tightest
mark (a site before a street, a townland, a town, a parish), then the nearest. Never one of
fewer than 55 words in all, about twenty seconds; nor one the journey has told, nor one of a place it has
told of, nor of a place of the same name within 10 km of one; with quiet for as long as a
story takes to say and 45 seconds more. The phone speaks where it is, no closer than its
mark; the summary, unless the story is told whole or the book's words already say it, and they do
not leave out who it is of ("He died at Oldbridge"); then the book's title, cut short, its author and the year it was published;
then the book's own sentences (`Telling`): those step 12 chose to tell the story whole, up to 350
words, or the whole sentences around the quote, up to 150; mended of
the scan's stray marks, footnote marks and quotation marks that do not pair (`Punctuation`)
and, by step 11, of the scanner's misreadings, never
reworded. It says the same wherever the traveller is, so that a story can be recorded once:
which way the place lies is on the screen, and no longer spoken ("Ahead,"; kept for later in
FINDINGS, 2 January 2027). Where step 13 has recorded those very words, the phone is sent the
recording's address and plays it; otherwise, or when it does not come within 8 seconds, it says
them in its own voice. The story's page quotes the same words. With them, to show and not to say, the phone
is sent the book's fuller title, the place's Irish name, and the public pages of
the story and the place, with how many more stories are told there. A story whose sentences run past that or hold a
word nobody vouched for (not in the dictionary, nor kept by step 11 as the author's), or
letters or signs no voice can say, is not said, only shown on the map. It draws the story's own mark. Each story's admin page shows what the
phone would say of it. Nobody signs in: what it tells is what the public pages
show. The `journeys` table keeps which stories each journey told and when it may speak
again, and nothing of where the phone has been; its position is filtered from the logs.

## The thirteen steps

Each step is one small class in `app/steps`, saves its output in its own table, and has
its own admin page. Every output row points at the row it was made from.

| # | Class | Reads | Writes | Page |
|---|---|---|---|---|
| 1 | `LoadBook`, or `LoadScan` for a scan | the original text | `books.text`: header and licence cut, lines joined; for a scan, page numbers and running heads dropped, broken paragraphs and words joined (`books.load_report` counts each change) | Text |
| 2 | `MeasureBook` | `books.text` | `measurements`: how clean the text is, and the gate's verdict | Measure |
| 3 | `SplitBook` | `books.text` | `passages`: whole paragraphs, about 4,000 characters, never across a heading | Passages |
| 4 | `ExtractStories` | a passage | `extractions`, `stories`: quote, place name, words for where, kind of place, larger place, each checked against the book | Stories |
| 5 | `LookUpPlace` | a story's place name | `lookups`: every name asked of Logainm and every place answered (the place name, and other names the book gives it with a capital letter). If none is found: the names respelt (a doubled letter single, "-agh" as "-a"), then the larger place the book gives, then the book's county where OpenStreetMap holds a building or street of the name in it, each marked so. If one is found and the book gives a larger place, that too, kept apart, to measure by ("the parish of Lucan" asked as Lucan). Whatever is found, a town by today's name if OpenStreetMap gives the book's name as its old name (Kingstown, Dún Laoghaire). A story read from an index, or from a chapter's contents, is not looked up, nor one whose quote is a line of a register ("13. Skreen, none.") | Lookups |
| 6 | `ChoosePlace` | a lookup | `choices`: one place or none, the rule that decided, why each candidate was dropped (a namesake far from the larger place the book gives is dropped, and the larger place chosen if none is left, a town only if the book's words for where or the quote name it; a larger place that holds the candidates decides over the book's counties; a town elsewhere only when it is the one town of the name, and never where the book's words make the name a river, lake, hill or island; a street's name in a city the book names, whose only street of the name lies outside it, is the city; in a book about all of Ireland, with no larger place, a townland, street, bridge, church site or saint's parish alone is no place, and a townland gives way to a city or town of the name unless it is the town's own) | Choices |
| 7 | `PinPlace` | a choice | `pins`: a point and its precision, or why there is none (a street 300 m, a townland 1,000 m; an approximate point, mostly the nearest kilometre, 700 m more; a street, townland or site whose point Logainm extrapolated, a stand-in shared with others, gets its city's circle, else a parish's; a street whose name is no street's, named after a place, a feature's 1,500 m) | Map |
| 8 | `FindLandmark` | a pin, and the landmark tables | `landmarks`: the building or street the book names (by name, old name or initials), else the castle, church, bridge or other landmark its words name, inside the pinned place or its county, at its SMR or OpenStreetMap point, or why there is none. The only one of its kind is not taken at the larger place, from OpenStreetMap alone, or "near" it | Landmarks |
| 9 | `DescribePlace` | a chosen place | `wikidata_entries`: the Wikidata entry giving its Logainm id (description, kinds, Irish name, picture, Wikipedia article), or why there is none. Context for telling a story, never evidence of where | Wikidata |
| 10 | `RateStories` | a story that may go on the map and the phone can say (`Telling`) | `ratings`: how worth telling the model judges it to someone driving past, by what they would hear (title, summary, the book's sentences; not where): 5 a set piece, 4 a good story, 3 worth a mention, 2 a dry record, 1 not a story, with its reason. Asked three times, among other stories each time (a call that runs out of tokens asked again at once, in halves), the middle band is kept, with all three; a band counts while the phone says the words it was given on; or skipped, with why the phone cannot say it, or failed. Orders what the phone tells, never evidence. A story under 3, or not rated yet, is kept off the map and the phone (`Rating.on_the_map`, decided 1 January 2027); nothing is deleted | Ratings |
| 11 | `MendStories` | a story that may go on the map, short enough to say (`Telling`) | `mendings`: the book's sentences with what the scanner misread corrected ("tlie" → "the"), never the author's words. The model names each misreading and vouches for each word the dictionary does not know, 20 passages a call (one listing ten such words or more alone; a call that runs out of tokens is asked again at once, in halves); Ruby makes a correction only if the misread text is in the sentences, at most two letters or a third of them change (half, when the misread text is no word), and its words are vouched for: by the book, or the dictionary for a word that is no name, where the misread text is the author's spelling (a word, or one the book has three times or more); by the dictionary or any book, where it is a one-off garble ("lona" → "Iona"). Each correction made or refused, with why; the words kept as the author's; those still unknown; or skipped (too long) or failed | Proofread |
| 12 | `ChooseStretch` (run before 10 and 11) | a passage, and its stories that may go on the map | `stretches`: the run of the passage's sentences that tells each story whole, from the one that says what stands there or names whom it is of, to what came of it, at most 350 words. It is told which other stories share the place, since the phone tells only one of them: it reads on into those that go on about the same thing. The model is shown the sentences numbered and answers only with numbers, so the phone says nothing but the book's words. A choice that leaves out the quote's own sentences or is too long is refused; one that opens on "This news", a note or a heading, or ends on "is thus described by Archdall:", is asked again once. Where the next story of the passage opens on what came of this one ("Their leader was taken"), it is read on into. Or failed, or skipped, with why: the phone then keeps to the sentences around the quote | Stretches |
| 13 | `RecordStories` | a published story the phone can say (`Telling`) | `recordings`, and a sound file each in `public/recordings` (not in Git): a voice's reading of the phone's words, made once. The file is named by a fingerprint of the voice, the model and the words read, so words read once are not paid for again, and a reading whose words have changed since is not played. Names the voice says wrongly are respelt for it by `config/pronunciations.yml`; square brackets, which it takes for directions, are sent round. It stops at the first reading refused, or dearer than expected. Or failed, or skipped, with why | Recordings |

## Finding books (step 0)

`FindBooks` searches for books about a target in `config/targets.yml`: a county, or a
smaller place within one. It asks the Internet Archive's catalogue (English texts dated
1700–1930) and Project Gutenberg's (a copy of `pg_catalog.csv` in `storage/gutenberg`, not
in Git) three ways: the target's name in titles and subjects, guarded so the record must
also say Ireland, Irish or "County of Meath"; its towns in titles, guarded by Ireland; and
distinctive terms (monuments, rivers, old names) in titles, unguarded. The guard hides books
whose record never says Ireland, as many scans' records do not, so for Kildare and Wicklow
the terms also take the county's own name, the towns no other country has, and people and
places only they have (Ballitore, Joseph Holt).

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
20-passage sample of each shortlisted book, through steps 1–8: stories placed per passage
read. `PASSAGES=20` on `pipeline:price` and `pipeline:extract` reads such a sample, spread
through the book, and `/admin/books` shows each book's passages read and stories pinned.
On 19 December the sample of 32 books placed from 0.10 to 2.00 stories a passage
(FINDINGS.md).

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
with the passage, the quote and place name highlighted, and every candidate on a map. Its
public page (`/stories/:id`) shows the paragraph it was read from, the whole passage, and
how it was placed, in plain words.

## Only what the steps are sure of

The steps never read a person's answers (the hand-check was removed 16 December). A story
is placed only when the steps are sure: the place name is in the book, Logainm has it, and
ChoosePlace's rules leave exactly one place. Anything less is saved as none, with its
reason, and shown on the step's page; a none is never guessed into a pin.

A person may mark each placed story right or wrong (`reviews`, 17 December). The mark is
kept with the place and precision it judged, so a re-run that moves the story asks for it
again. The marks measure the steps; they never change a pin.

`db/verdicts.tsv` keeps the checks of every published story (FINDINGS.md, "Every published
story checked"): right, wrong, doubtful, index or unknown, a cause and a note, who judged and
when, and the mark judged. `bin/rails verdicts:report` counts them, by story and by name, and
writes the stories whose mark has moved since, or never judged, with the judge's brief, to
`tmp/verdicts/to_judge.txt`; `bin/rails "verdicts:record[file,judge]"` keeps a judge's
answers. A right verdict holds when only its circle grows. The steps never read it, but the
public pages leave out a story judged wrong while it stands where it was judged (27 December),
and one judged doubtful (28 December): when a step moves it the verdict is stale, and it comes
back to be judged again.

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
bin/rails pipeline:lookup           # steps 5–8 (pipeline:choose re-runs 6–8)
bin/rails pipeline:landmarks        # step 8 alone, from the local landmark tables (a second)
bin/rails pipeline:describe         # step 9: Wikidata, for every chosen place; no key needed
COUNTY=Meath bin/rails pipeline:stretch_price   # what step 12 would cost; calls nothing. It goes before steps 10 and 11, which read what it chose
RAILS_MAX_THREADS=13 SPEND=yes COUNTY=Meath bin/rails pipeline:stretch   # step 12: 12 passages at once (COUNTY also works on steps 10, 11 and 13)
bin/rails pipeline:rate_price       # what step 10 would cost (SAMPLE=200 for a sample); calls nothing
SPEND=yes SAMPLE=200 bin/rails pipeline:rate   # step 10 for 200 stories the phone can say, drawn at random (SEED=1); a story is on the map once rated 3 or more
bin/rails pipeline:mend_price       # what step 11 would cost (SAMPLE=200 for a sample); calls nothing
SPEND=yes SAMPLE=200 bin/rails pipeline:mend   # step 11 for 200 stories short enough to say, drawn at random (SEED=1)
bin/rails pipeline:mend_recheck     # step 11's checks again, at its version, on the model's kept answers; no call
COUNTY=Meath bin/rails pipeline:record_price   # what step 13 would cost (FIRST=100 for the 100 most worth telling); calls nothing
SPEND=yes COUNTY=Meath bin/rails pipeline:record   # step 13: the voice reads what the phone says of each story, once
bin/rails verdicts:report           # the checks of published stories (db/verdicts.tsv), and those left to judge
bin/rails "verdicts:record[tmp/verdicts/judged.tsv,reviewer]"   # keep a judge's verdicts with each story's mark
bin/rails sources:monuments         # the National Monuments Service's records → monuments (40 s)
bin/rails sources:osm               # OpenStreetMap's landmarks, buildings, renamed streets → osm_features (30 s; osm2pgsql, PostGIS)
bin/dev                             # http://localhost:3000
```

Steps 4, 10, 11 and 12 need an OpenRouter key and step 5 a Gaois (Logainm) key, from `OPENROUTER_API_KEY`
and `GAOIS_API_KEY` or from credentials `openrouter.api_key` and `gaois.api_key`
(`bin/rails credentials:edit`). Step 13 needs an ElevenLabs key, from `ELEVENLABS_API_KEY`. Model calls stop at `LLM_DAILY_BUDGET_USD` (default $10).

Running a step again deletes what the later steps made from its output. Load and split
refuse to delete stories unless given `FORCE=1`. Extraction skips books the gate has not
cleared, and there is no flag to force it: record the reason in `config/books.yml`.

MeasureBook, LoadScan and the phone's `Telling` judge words against a dictionary: Webster's
Second (`vendor/words.txt`, macOS's `/usr/share/dict/words`, which the server lacks) and
`config/vocabulary.txt`, every lowercase word that at least two of the 23 proofread Gutenberg books measured on 13 December use, which adds the
inflections and British spellings the system list lacks. It was built once; those books
were dropped 16 December.

## On the server

https://passingplaces.app is this app, on the Hetzner host dark_drive used, put there by
Kamal (`config/deploy.yml`): one web container and its own PostgreSQL. No step runs there and
it has no key to the model or Logainm. The steps run on the laptop, and their output is sent up.

```sh
source ~/.config/passingplaces/deploy.env    # the registry's password
source ~/.config/passingplaces/v2.env        # the database's and the admin pages' passwords
bin/kamal deploy                             # the code and db/verdicts.tsv, as last committed
bin/push-data                                # the books, stories, places, recordings and all the steps made
bin/kamal app logs                           # or app details, accessory logs db, rollback <version>
```

What is published depends on both `db/verdicts.tsv` (deployed) and the tables (pushed): after a
step moves stories or stories are judged, do both, one after the other. `bin/push-data`
replaces every table but `journeys` and `messages`, so mark reviews on the laptop, not on the server.

The recordings are kept on the host, in `/srv/passing_places/recordings`, which the container reads
and `bin/push-data` adds to: only files not there yet are sent, and none is deleted.

**dark_drive**, the first app, was at this address until 1 January 2027. Its containers are
stopped on the same host, not deleted, and its database and files are as they were, in
`/srv/dark_drive`; do not delete them. A last copy is in `~/Backups/dark_drive`, with a note
on restoring it (`production_final_*.md`).

## Landmarks

Two tables hold what a story may name inside the place chosen for it: the castle, church,
graveyard or bridge, and the building or street. `FindLandmark` (step 8) reads them. `Monument.near` and
`OsmFeature.near` find those within so many metres of a point, with PostGIS: the database
has the extension, the positions are plain latitude and longitude columns (which
`schema.rb` can describe, as it cannot PostGIS's own column types), and each table has a
spatial index on their point.

**`monuments`**: the National Monuments Service's open data, the datasets archaeology.ie
links to (CC BY 4.0: credit the National Monuments Service), in one table. `LoadMonuments`
fills it.

| Dataset | From | Rows | With a position |
|---|---|---|---|
| Sites and Monuments Record (SMR) | national CSV, `storage/sources/smr.csv` | 151,309 | 140,428 |
| … of it, holy wells, rock art, sweathouses, stone circles | feature services | 3,025, 950, 258, 255 | |
| … of it, Monuments to Visit, which names its records | feature service | 100 | |
| Wreck Inventory of Ireland | CSV, `storage/sources/wrecks.csv` | 17,981 | 3,564 |
| World Heritage properties: Brú na Bóinne, Sceilg Mhichíl | feature service | 2 | 2 |

The columns are what the datasets share: `source` (smr, wreck, world_heritage), `ref` (the
SMR number, wreck number or UNESCO id), `name`, `kind` (the monument class, or the wreck's
classification), `county`, `townland`, `locality`, `latitude`, `longitude`, `year` (a
wreck's loss), `notes`, `citations`, `url` and `lists` (the smaller datasets a record is
in). `raw` keeps every source row whole, under its dataset's name. The smaller datasets are
lists of SMR records, so they add to a record's `lists` rather than adding rows; two listed
holy wells missing from the CSV have rows of their own. The SMR names nothing: only Monuments
to Visit gives names. An SMR record at ITM 0, 0 is unlocated (10,879), whatever its
latitude says. Left out: the SMR's zones of notification, 81,409 outlines drawn round the
same records, which add no name or kind.

**`osm_features`**: OpenStreetMap's landmarks for Ireland and Northern Ireland (© OpenStreetMap
contributors, ODbL), 166,377 of them, each at its point or the centre of its shape with all
its tags and its county. `LoadOsm` runs osm2pgsql with `config/osm_features.lua` over
Geofabrik's extract (`storage/sources/ireland-and-northern-ireland.osm.pbf`) into a schema
of its own, `osm_import`, gives each feature the county whose boundary holds it (the 32
counties' boundaries, which carry their Logainm ids), copies the rows into `osm_features`
and drops the schema. Kept: historic features of every kind, places of worship,
monasteries, graveyards, castles, churches, ruins, town gates, named bridges, crosses,
towers, wells and springs, heritage-listed features, named attractions and museums; and,
found only by name (kind `named:`), buildings, amenities, offices, hotels and parks with a
name or an old name (70,545), and streets with an old name (1,703: O'Connell Street, once
Sackville Street). Places are left out (Logainm says where places are), but for the towns,
villages and suburbs with an old name (kind `place:`, 43), kept only for that name:
"Kingstown" is Dún Laoghaire. Left out too: shops, pubs and cafes (those in a named building get in, and count only if
old: below), and old ward boundaries. Under ODbL, a point taken from it onto the
public map must be credited, and a database made from it shared alike. The public story
page names whose point a landmark is: the National Monuments Service's SMR record, or the
OpenStreetMap object.

**FindLandmark** looks first for a building or street whose name is the book's place name
(found in the book), in either table: by its name, an old name OpenStreetMap records, or
its initials (the G.P.O.). Every word of the record's name must be in the book's, and every
word of the book's that says which must be in the record's ("The Hibernian" is not the Royal
Hibernian Hotel); words of the place it lies in, of rank and of side are passed over
("Dublin City Hall" is the City Hall, "Upper Sackville Street" Sackville Street). It looks
in the pin's circle, or where Logainm gives only a county, in the county, where a name of
one word counts only for a record that is heritage-listed, historic or under an old name (a
viewpoint called Boyne is not the river; a ruined house called Delville in Lucan is not
Delany's in Glasnevin). A shop, pub or café found by its name counts only if it is old too
(a barber's called Crows Nest is not the Dublin Society's house), and a record named only by
what it is ("Hospital 1") names nothing. An old record is preferred, then the most fully
named. A street's stretches are one site, and the story is put in a circle holding the whole
street; a post box, car park or bike stand named for its street is a stretch of it, never a
building. A street's name counts only by all its words ("Abbey-street" is not a mural called
"On the Street"). By kind, words after "from" say where a story is not ("from church to the
Cornmarket"), and a kind in a street's name names no landmark ("in Abbey-street").

Else it reads the book's words for where (its place name and the words around it, only
where found in the book; the kind of place the model gave is not evidence) for a castle,
abbey, church, churchyard, bridge, well, cross, round tower or town gate. It looks
for one within the pin's circle, and for a townland among the SMR's records in that
townland, in both tables. Records within 150 m of each other are one site. A site is found
when the book's words name it, every word of its name (Trim Castle for "his own Castle of
Trim"; a word may be spelt a letter apart, two in words of eight letters or more, the first
five alike: Dunsoughly for Dunsoghly, not Peterson for Peter's), or when it is the
only site of that kind there; a modern church counts only where no old one is found.
Several, or none, leave the story at its pin. The point is the SMR's where the site has an
SMR record, else OpenStreetMap's. A found landmark moves the story's mark from its circle
to a dot (`Story#spot`), and the review page asks again about a story that moved.

The files are dark_drive's downloads (16 and 22 August 2026; the SMR file is the size of
the one served today). To refresh, download again: the SMR CSV from
`https://heritagedata.maps.arcgis.com/sharing/rest/content/items/63841b2807504a24942e44955119c339/data`,
the wrecks CSV from
`https://www.arcgis.com/sharing/rest/content/items/d4b084c880b546fabe38345461b563d2/data`, and
`https://download.geofabrik.de/europe/ireland-and-northern-ireland-latest.osm.pbf`. Each load
replaces its table.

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
   (34 of 91), dropping places the books name outside their counties. choose-v7 (17
   December) keeps a city, town or county elsewhere and reads old county names; the 20 it
   still drops are mostly namesakes (the Pigeonhouse in Offaly) or abroad.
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
`DescribePlace` (step 9) joins it by Logainm id, never by name, and never as evidence of
where. We keep Wikidata's own fields (CC0) and links; Wikipedia's text (CC BY-SA) is linked,
not copied, and Commons pictures are shown linked to their page, which gives author and
licence. Next, if wanted: Wikidata's other names as extra candidates for LookUpPlace
(Kingstown for Dún Laoghaire).

**Taken up, 17 December: the monuments and OpenStreetMap, for landmarks.** 33 placed stories
name a castle, church, graveyard, bridge or house, and a dry run found one such landmark in
the chosen place for 19 of them (FINDINGS.md). Both are loaded into tables of their own,
and `FindLandmark` (step 8) puts 13 stories at the landmark their book names (Landmarks,
above). CLAUDE.md's rule now says what a landmark may decide: the point of a landmark the
book names, inside the place Logainm gave, never the place. The same day, for stories
Logainm did not place: Logainm first, then OpenStreetMap's buildings and renamed streets by
name, inside the book's county where Logainm has nothing finer, and respellings of the
book's names. 26 more stories placed, 21 of them published (FINDINGS.md). Then ChoosePlace
kept a city, town or county outside the book's counties (a parliament in Dublin, in a book
about Meath) and read old county names ("King's County"): 14 more placed and published.
On 18 December, old town names: "Kingstown" is Dún Laoghaire, by OpenStreetMap's old name
and Logainm's town (lookup-v6, choose-v8): 5 more placed and published (170 and 151).
On 18 and 19 December, 50 more books lined up from the shortlist: 32 cleared, a 20-passage
sample of each read for $2.82, 483 more stories placed. Reading the results, shops, names
that are only a kind ("Hospital 1") and kinds after "from" were taken out of FindLandmark
(lookup-v7, landmark-v5): 650 placed, 385 published. The 12 public books that placed 0.6
or more a passage were read in full ($8.20): 2,042 placed, 1,738 published; reading their results, a stricter spelling rule
and street names were taken out of FindLandmark too (lookup-v8, landmark-v6), and other
names with no capital letter ("the island") out of LookUpPlace (lookup-v9). A spot check of
150 published stories found 91% in the right place; from what was wrong, index entries are
no longer looked up, and county names, "the parish of", "-agh" spellings and namesakes far
from the book's larger place are read better (lookup-v10, choose-v9). Every one of the
1,738 published stories was then checked (FINDINGS.md: 89% right, 6.6% wrong); from what was
wrong, a town elsewhere is not chosen when towns of the name lie in two counties or for a
river, nor a townland in the book's counties over a town of the name outside them, and a
street Logainm gives only its city's point is pinned in the city's circle (choose-v10,
pin-v4): 1,703 published, 91% right, 4.8% wrong. Four reviews of the code by a stronger
model led to six changes, each scored by a rolled-back run against the verdicts, now kept in
`db/verdicts.tsv`: a larger place is the story's town only when the book's words name it;
the larger place is read better; "the only church here" is guarded; circles are as wide as
the places they stand for; the story page says what is true of its mark; and the river guard
reads the book's words, not the model's kind of place (lookup-v11, choose-v13, pin-v5,
landmark-v7). With the 101 stories that moved or arrived judged again, blind: 1,632
published, 94.7% right, 2.6% wrong, 2.6% doubtful (FINDINGS.md). The rest of the cleared
books and 21 more for Meath were then read with the rules frozen: 4,984 published, 1,507 of
them in County Meath. A held-out test of 200 new stories, judged blind, found 91% right, 4%
wrong and 5% doubtful (FINDINGS.md). Three fixes it found followed, each scored rolled back:
old spellings looked up as Logainm writes them (Temair, Teamhair; Skryne, Skreen), "Meath"
read as the diocese in books about it, and a town's own chapel not put at its medieval church
(lookup-v12, choose-v14, landmark-v9): 5,127 published, 1,615 in County Meath, and of the 197
stories they placed or moved, judged blind, 94% right. 2,000 of the 5,127 drawn at random and
judged blind found 92.6% right (91.4% to 93.7%), 3.0% wrong and 4.2% doubtful: towns and
cities 96 to 97% right, streets 79%, parishes 85.5%, landmarks 87% (FINDINGS.md). From a review
of the street rules by a stronger model: a street's name in the city the book names is the city
when Logainm's only street of the name lies in another town (Abbey Street in Howth), and a
street whose name is no street's (Santry Court) is pinned as the place it is named after
(choose-v15, pin-v6, landmark-v10): of the 42 stories moved, judged blind, 33 right, from 8;
of the 139 judged that are still pinned as streets, 90.6% right. A wider search for Kildare
and Wicklow, the county's own name and its towns unguarded, found books the guard had hidden:
10 lined up, and a 20-passage sample of each placed 130 stories, 81 published ($0.92). The
four public books that placed 0.6 or more a passage were read in full ($3.35): 5,695
published, Kildare 268 and Wicklow 206. The 568 new, judged blind, were 86.8% right, below the
map's 92.6%: chapter contents read as stories, and namesakes in Holt's two counties. A
chapter's contents now count as an index (lookup-v13): 19 stories left the map, 17 of them
judged index, and the ten books are 89.5% right of 551. Of four rules measured for Holt's
namesakes one held (choose-v16): a parish alone in the book's counties is not a town of the
name outside them (Hacketstown). A line of a bishop's visitation book is not a story
(lookup-v14): 281 of Cogan's left the map ("13. Skreen, none."). The three public books left
at their sample were read in full ($1.32): 75 more, judged blind 85.3% right, Holt's New South
Wales at namesakes in Wicklow and Wexford, so that volume was dropped. Five works about all of
Ireland cited in *Irish Historical Studies* (Gilbert, Carte, Hogan, Pückler-Muskau,
Fitzpatrick) were sampled, 20 passages of each of 13 texts: 58 published, 72.4% right, places
abroad at Irish townlands (Oxford in Mayo). In a book with no counties a townland alone is now
no place, and gives way to a city or town of the name unless it is the town's own (choose-v17):
the 13 texts 83.3% right, *Boyne and Aghrim* 92 of 98. 5,563 published, 92.8% right of 3,855
judged (FINDINGS.md).

The phone came on 24 December (The phone, above). Four simulated drives on 25 December changed
how it chooses and what it says (encounter-v2), step 10's bands what it chooses first
(encounter-v3), and step 11's proofreading the words it says (encounter-v4; FINDINGS.md).

## Books

`config/books.yml` lists 103 books: the first nine, three proofread Gutenberg texts and six
Internet Archive scans about Dublin and Meath, and 50 more lined up on 18 December from the
shortlist (49 scans and a Gutenberg text, across the four counties; FINDINGS.md), 22 for
Meath on 19 December, and 10 for Kildare and Wicklow on 20 December from a wider search, less
Holt's second volume, dropped on 21 December (set abroad); and 13 texts of five works about all
of Ireland cited in *Irish Historical Studies*, sampled on 21 December. Texts are kept in
`storage/books` (not in Git) and checked against the SHA-256 in the list. A book whose
author or editor has no known death year is `internal_research` until checked.
A second copy of a book we have is `blocked`: kept, off the map. RankBooks says on the shortlist
when the library has the same work and one of the two gives no volume, to be checked before fetching.
