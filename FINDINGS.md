# Findings

What the pipeline does to the books, measured. Each finding says which step versions it
measured. Replace a finding when it is measured again; don't append a diary.

## The books' text (measure-v3, load-v1 and scan-v2, 13 December)

31 books measured. Full numbers and evidence: `/measurements`. Each scan's Text page lists
what LoadScan changed.

- **Every proofread Gutenberg book passes, with room to spare.** Highest values among the
  23: unknown words 1.6% (limit 3), garbled 0.5 per 1,000 words (limit 3), split words 0.05
  (limit 1), page furniture 15 per 100,000 characters (limit 30), broken paragraphs 1.7%
  (limit 3).
- **The first dictionary counted correct words as unknown.** Webster's Second lacks
  irregular and inflected forms ("feet", "held", "became", "bodies") and British spellings
  ("colour", "neighbourhood"), which made up most "unknown" words in every book. Adding the
  words that two or more proofread books use (14,736) brought the proofread books from
  2.1–3.6% to 0.1–1.6%, and Joyce from 3.6% to 1.7%. What remains is misreads ("tlie",
  "vears"), Latin, dialect ("thim", "counthry") and old spelling ("surprize", "sworne"). The
  limit went from 5% to 3%; no verdict changed.
- **Repairing scans with the model was ruled out for now.** It would cost about $2–8 for the
  five failing scans, but the repaired text, not the book, would become the evidence every
  `*_found` check runs against, and the gate could not tell a faithful repair from a fluent
  invention. A dictionary-checked fix for the usual confusions (li→h, tb→th, ^ for a letter)
  mended only 4–6% of unknown words.
- **LoadScan clears three of the eight scans:** *Beauties of the Boyne*, *Diocese of Meath*
  vol. 1 and *Dublin in Irish Legend*. Under LoadBook all eight failed, five of them on
  structure alone or mostly so.
- **The first gate was fooled by LoadScan.** Split words and page furniture count what
  LoadScan removes, so once it ran, Ball's *County Dublin* passed while one paragraph in
  seven still began mid-sentence. Broken paragraphs (measure-v2) is the check that does
  not depend on the loader: it fails Ball (4.5%) and Joyce (5.6%).
- **Most broken paragraphs come from what sits between the halves:** footnotes whose
  markers were misread or lost, running heads with a misread page number ("IG SOUTHERN
  FINGAL."), captions, and tables. Joining a lowercase start to the nearest unfinished
  paragraph among the three before mends most of them. Matching running heads with a
  misread number gained only 0.15 points in Ball and dropped repeated footnotes, so it was
  not kept.
- **Joyce's *Neighbourhood of Dublin* is garbled inside words.** Marks standing alone are
  removed, but 4.6 per 1,000 words remain inside words: "b\\- Edward" for "by", "do^ren"
  for "dozen". They are misread letters, and only better OCR would mend them.
- **Butler's *Trim* and Gilbert's *City of Dublin* fail mostly on quoted documents.**
  Butler's 9.0% unknown words are mostly Latin from the charters it quotes ("apud",
  "predictum"), and its garble mostly a stray "^"; it is read by decision. Gilbert's 11.2%
  are Latin and 17th-century English ("deposeth", "sworne", "foote") with real misreads
  among them ("liis", "wliich"); it was dropped on 14 December.
- **The *Statistical Survey of Meath* reads the long s as "f"** ("fome", "moft", "thofe"):
  30% unknown words, 59 garbled per 1,000, and few place names (4.7 per 1,000 words). It
  was dropped on 14 December.
- **The garble metric first counted transcribers' marks.** `=` for bold, and `|` `+` `×` for
  tables, put *Through Connemara* at 11.8 and *South Isles of Aran* at 3.1. They are no
  longer counted, and both pass.
- **Chapters in scans are unreliable.** SplitBook takes any all-capitals line as a heading,
  so scans get chapters such as "H O" and "CHAPEL,". Chapters count as evidence in the
  `*_found` checks, so this matters once scans are read.
- **Local histories name far more places.** Ball, Joyce and Butler hold 27–33 Logainm names
  per 1,000 words; most Gutenberg books 4–22. The place count is rough: some townland names
  are also surnames or words ("Allen", "France", "Castle").

## A first sample: is a damaged scan worth reading? (extract-v2, lookup-v1, choose-v2, pin-v1, 13 December)

20 passages, spread evenly, from each of three Dublin books: *Police Magistrate*
(proofread), Ball's *County Dublin* and Joyce's *Neighbourhood of Dublin* (scans that fail
the gate, forced through it for this test). 60 calls to GLM 5.2, $0.22 in all.

| | Police Magistrate | Ball | Joyce |
|---|---|---|---|
| stories (per passage) | 28 (1.4) | 56 (2.8) | 26 (1.3) |
| quote found in the book | 100% | 96% | 100% |
| place name given / found | 93% / 100% | 100% / 100% | 92% / 100% |
| larger place given / found | 64% / 100% | 88% / 100% | 65% / 100% |
| place found in Logainm | 13 of 26 named | 51 of 56 | 17 of 24 named |
| pinned with choose-v1 | 6 | 13 | 4 |
| pinned with choose-v2 | 8 | 46 | 10 |

- **The scans' damage barely touched extraction.** Of 5 quotes first not found (extract-v1),
  3 differed only in a first capital letter ("he was a street-preacher" for "He was …",
  story 74). extract-v2 lets capitals differ, and the saved answers were checked again
  without the model. The 2 left are both Ball's: the model tidying OCR ("tho owners" →
  "the owners"), and a sentence a misplaced footnote split in two. One place name was a
  misread the book really holds, "Wicklovv^" (Joyce), which Logainm then could not find.
  The gate's failures for Ball and Joyce did not predict worse stories, so both are now
  read by a decision recorded in `config/books.yml`; 40 passages are too few to move the
  limits.
- **Placing is the weak part, in three ways:**
  - *Logainm has no entry* for most of *Police Magistrate*'s places: Dublin streets and
    buildings (Skinner Row, Lower Castle Yard, Baggot Street) and places abroad (Ramillies,
    Abergavenny). 13 of 26 named places were not found.
  - *ChoosePlace took one place's units for rival places* (choose-v1). 35 of Ball's 56
    choices were "ambiguous", yet the candidates were one place: Castleknock is a barony,
    civil parish, townland, population centre and street, all in Dublin. Finglas alone was
    16. Streets mostly bear the name of the place they were named after (Rosbercon's is in
    Kilkenny city, 30 km off). choose-v2 drops streets unless the story is about one, and
    takes the settlement, else parish, else townland of candidates that are one place (one
    county, within 5 km of each other). Ambiguous fell from 48 to 7 across the three books;
    those left are real namesakes (four Jamestowns in Dublin, 7–26 km apart) and a few to
    look at (Kingstown ×3). Whether the settlement is the right reading of a bare name
    ("Finglas": village, not parish) is for the hand-check to say.
  - *Joyce's "outside the book's area" drops were mostly right:* Logainm's only Pigeonhouse
    is in Offaly, and its Poulaphucas are in Clare and Kerry. They avoided wrong pins.
- **Cost:** $0.0035 a passage on average (median $0.0026), 1,666 output tokens with
  reasoning, 16 seconds. The first call, at 6,394 tokens, was an outlier. `pipeline:price`
  now assumes 1,500–2,500 output tokens a passage, down from 2,500–4,500.

## The sample checked by hand (extract-v2, lookup-v1, choose-v2, pin-v1, 14 December)

All 114 stories of the first sample were answered at `/checks`: 108 by Claude at the user's
request, 6 by the user (28 of Claude's, marked unsure, were not yet reviewed). Measured
against the choices then made:

| verdict | stories |
|---|---|
| right | 42 |
| near or coarse (within 3 km, or a larger place holding it) | 5 |
| missed (Logainm has the place; none was chosen) | 22 |
| rightly none (abroad 10, or a place Logainm lacks) | 19 |
| wrong, or too precise | 3 |
| not a story | 21 |
| unsure | 2 |

- **Few pins were wrong; many places were missed.** Of 64 pins, 3 were wrong or too precise:
  Gibraltar pinned at a Dublin townland of that name, Luttrell's burial at the castle he
  lived in, and the pillage "around Finglas" at the village rather than the parish.
- **Of the 25 missed, wrong or too precise, 13 began with the name asked of Logainm:**
  spellings ("Pigeonhouse" for Logainm's "Pigeon House", "Poulaphuca" for "Pollaphuca",
  "Fine-Gall" for "Fingal"), "St." for "Saint", extra words ("Donnybrook Fair",
  "Donnycarney lands", "Portobello barrack", "Monkstown or Carrickbrennan Churchyard") and
  an old name (Kingstown ×3 for Dún Laoghaire). 6 were extraction naming the wrong place
  (where someone lived, not where the event was) or none; 3 were Joyce's and Ball's area set
  to Dublin only (Clongowes, Beaulieu, Wexford); 3 were ChoosePlace.
- **Extraction found 21 non-stories** (11 of Ball's 56): leases, wills, inscriptions, ruins
  described, a family's record in parliament. Its prompt had asked for "a custom kept there"
  and "a piece of local history". Its kind of place was unreliable: "other" 59 times,
  Finglas a "valley or pass" 7 times, Clongowes a "mountain or hill".
- **What changed:** extract-v3 asks what happened (no event, no story), the place of the
  event, the name as a gazetteer would list it and any other names the passage gives, and
  the kind of place only as the passage calls it; lookup-v2 tries "Saint" for "St.", drops
  "lands", "fair", "barrack" and "churchyard", then the other names. The data was cleared
  to read again with them.
- **Caveat:** most answers are Claude's, judged against a pipeline that also uses a model,
  and "is it a story" was judged more strictly than the extract-v2 prompt asked.

## The development set read again (extract-v3, lookup-v2, choose-v2, pin-v1, 14 December)

178 passages of 9 books (20 a book, 18 of *Dublin in Irish Legend*), on GLM 5.2 via
DeepInfra: $0.77. 2 failed, the model's reasoning reaching the 16,000-token limit.

| book | stories | found in Logainm | pinned |
|---|---|---|---|
| Police Magistrate | 29 | 14 | 7 |
| Ball, County Dublin vi | 39 | 35 | 32 |
| Joyce, Neighbourhood of Dublin | 13 | 11 | 5 |
| Mellifont Abbey | 30 | 20 | 14 |
| The Sinn Fein Rebellion | 55 | 17 | 12 |
| Butler, Trim | 20 | 13 | 2 |
| The Beauties of the Boyne | 29 | 16 | 11 |
| Diocese of Meath i | 24 | 17 | 7 |
| Dublin in Irish Legend | 31 | 14 | 11 |
| **all** | **270** | **157** | **101** |

- **Extraction is stricter.** On the 60 passages read before, v2 gave 114 stories and v3
  81 (Police 32 → 29, Ball 56 → 39, Joyce 26 → 13). Joyce's dropped stories are mostly
  those the hand-check called non-stories (the Marches ×4, Woodtown built, Fercualann as
  a fastness), but include events: the 1807 shipwreck burials at Monkstown, Donnybrook
  Fair, the church moved from St. Patrick's Island. A new kind of non-story came in:
  bare annal entries ("Malchus died at Mellifont"), about 11 of Mellifont's 30.
- **The checks hold:** 264 of 270 quotes were found in the book (of the other 6, one is
  empty and one a paraphrase: "Thomas Plunkett is seen completing the purchase"), and 247
  of 252 place names (the other 5 are the book's "the Castle" given as "Dublin Castle", and
  a heading not in the passage).
- **Other names** were given for 43 stories and found 7 places Logainm holds: Cnucha →
  Castleknock, Fearta-fear-Feig → Slane and Howth Park → Howth were pinned. "Saint" for
  "St." found 10 (Saint Stephen's Green ×4). Of v2's misses, Donnycarney ×3, Monkstown,
  Donnybrook and Portobello are now pinned.
- **The kind of place is "other" for 198 of 270** (v2: 59 of 114): asked to take it only
  from the passage, the model mostly declines to give one.
- **Why the other 169 have no pin:** Logainm has no place by the name, 90; every
  candidate outside the book's counties, 30; more than one candidate left, 24; no place
  named, 18; name not in the book, 5.
  - *Not found:* Dublin buildings of 1916 (G.P.O., Liberty Hall, Jacob's, the Royal
    Hibernian Hotel: 23) and Sackville Street ×5, now O'Connell Street; places abroad, 15;
    old and legendary names (Ben Edar, Dubh-Linn, Gavra); spellings Logainm does not share
    ("Glennasmole" ×5 for Glenasmole, "Lower Mount Street" for Mount Street Lower); scan
    damage ("Saint Tateick's").
  - *More than one left:* Trim ×9. Logainm's Trim town, parish and townland lie within
    3 km, but its Trim municipal district's point is 8 km off, so the same-place rule
    fails. Kingstown ×5: three Dublin townlands; the port, Dún Laoghaire, is never named.
  - *Outside the book's counties:* mostly right (Kilkenny, Newry, Dunbrody, Clongowes,
    Dublin in a Meath book), but Pigeonhouse ×3 found only Offaly's Pigeonhouse; Logainm
    calls Dublin's "Pigeon House".
- **Pins on streets said "settlement"** (Grafton Street, Nassau Street).
- **Fixed, choosing and pinning again (no calls):** choose-v3 drops modern administrative
  areas (electoral divisions, municipal districts) before deciding one place's units, and
  pin-v2 pins a street as a street. Trim ×8 are now pinned at the town: 110 of 270 pinned,
  15 ambiguous (was 101 and 24), 15 at a street.

## The development set checked by hand (extract-v3, lookup-v2, choose-v3, pin-v2, 15 December)

All 270 stories answered at `/checks` by Claude at the user's request (five helpers, then
spot-checked; 66 marked unsure, none yet reviewed by a person). Bare records of events
count as stories (decided 14 December).

| verdict | stories |
|---|---|
| right | 53 |
| near (another record within 3 km) or coarse | 25 |
| a site Logainm lacks, pinned at the place holding it (scored "wrong") | 21 |
| wrong | 5 |
| missed (Logainm has the place; none chosen) | 65 |
| rightly none (abroad 20; a site Logainm lacks, 64) | 84 |
| unsure | 7 |
| not a story | 10 |

- **Extraction's judgement of a story is much better:** 10 of 270 are not stories (v2: 21
  of 114).
- **Pins are mostly right; most stories have none.** Of 110 pins, 5 are wrong, and 3 of
  those are the book-area rule choosing a namesake inside the book's counties over the
  real place outside them: Baldoyle (Dublin) pinned at a Meath townland, Knockmaroon
  (Phoenix Park) at a Meath street, Naas at a Dublin street. Dominick Street went to Dún
  Laoghaire's, and Clonmacnoise to the parish, not the monastery.
- **"Near" is mostly a monument Logainm holds apart:** Mellifont Abbey ×11 (the search
  for "Mellifont" returns its townlands, not the abbey), Trim Castle ×3, Tara and Howth
  hills.
- **Missed, 65, by what stopped it:** no Logainm place by the book's name, 28 (Sackville
  Street ×5, Glennasmole ×4, Ben Edar ×3, The Coombe, Tristernagh, Dunmoe, Inny); every
  candidate outside the book's counties, 19 (Dublin ×3 and Dundalk in Meath books,
  Kilkenny ×2, Pigeon House ×3, whose search found only Offaly's); ambiguous, 11
  (Kingstown ×5, Donore ×2); no place named, 7.
- **By step:** LookUpPlace's names and ChoosePlace's book-area rule now cost about the
  same (about 30 stories each); extraction's place-naming about 10.
- **The verdict is unfair to sites Logainm lacks:** a story at Finglas abbey or Dublin
  Castle pinned at Finglas or Dublin scores "wrong". v2's answers gave such stories the
  holding place's id instead, so Ball's v2 and v3 tallies are not comparable.
- **Fixed, looking up again (16 December, lookup-v3, no model calls):** Dominick Street
  went to Dún Laoghaire's because Logainm has no plain Dominick Street in the city, only
  "Dominick Street Lower" and "Upper", and the lookup stopped at the plain name before
  trying the book's "Lower Dominick Street". lookup-v3 tries "Lower X" as "X Lower", and
  tries an other name that is the place name made longer before the place name. Three
  stories changed: Dominick Street and Upper Mount Street now right (were wrong and
  missed); Lower Mount Street, a school Logainm lacks, now pinned at its street (scored
  "wrong", by the unfair verdict above). 112 pinned.
- **Tried and dropped: choosing the city of Dublin over the county.** A rule keeping
  places Logainm puts in Dublin city, over those only in County Dublin, fixed nothing
  lookup-v3 had not, and broke two: Logainm puts only modern units (streets, electoral
  divisions) in the city, not parishes, villages or townlands, so Chapelizod went to its
  electoral division and Lucan Road to a modern street. choose-v3 stays.

## Wikidata as a second source, measured (16 December, no app change)

Every story's names (210, in LookUpPlace's forms) asked of Wikidata: items in Ireland, or
with a Logainm ID (P5097), whose English label or alternative name is the name. Compared
with lookup-v3 and choose-v3 and with the hand-check answers. "Best-known" is the item
with the most Wikipedia links.

- **As a check on choices, it is noisy.** It catches 3 of the 4 wrong choices: Wikidata's
  Baldoyle is 39 km from the pin, and its best-known Naas (Kildare's county town) and
  Clonmacnoise (the monastery, Logainm 1165805) are other records than those chosen. It
  has nothing for Knockmaroon. But "best-known is another record" also flags 15 good pins,
  mostly another unit of the same place (Mulhuddart's suburb against its parish, Ward,
  Newtown, Navan).
- **As a source of candidates, it finds what Logainm's search misses.** Of the 64 missed
  stories, Wikidata holds the right Logainm record for 17, as its best-known for 14:
  Kingstown ×5 (an alternative name of Dún Laoghaire, 1166922, which Logainm's search for
  "Kingstown" does not return), and places outside the book's counties: Dublin ×3,
  Kilkenny ×2, Wexford, Dundalk, East Meath, Greystones. It is silent for 34.
- **Best-known is not evidence.** Filling every story with no pin from Wikidata's
  best-known (10 or more links) would add 21 pins: 15 right, and Durrow ×2 (Laois's town,
  not Offaly's monastery), the Liffey for Dublin, Ireland, and two sites Logainm lacks.
- **No help with monuments:** the exact record for 5 of 25 "near" stories, none of them
  Mellifont Abbey, Trim Castle, Tara or Howth (Wikidata has the abbey and the castle,
  without Logainm IDs).
- **Abroad:** Wikidata offered an Irish record for 1 of 20 (Cornwall, a Wexford townland).

## Wikidata context for chosen places (describe-v1, 16 December)

`pipeline:describe[development]`: 57 chosen places, 2 minutes, one query each.

- **44 have a Wikidata entry, 13 none.** Of the 44: an Irish name 43, a picture 31, an
  English Wikipedia article 30, an inception year 3. No Logainm id was given by two entries.
  98 of 112 pinned stories now carry context, 70 with a Wikipedia article.
- **None, by kind:** 7 streets (Wikidata's streets seldom carry a Logainm id), and
  villages chosen as Logainm's "population centre" where Wikidata gives only another unit
  of the same place an id: Clonsilla (its suburb entry carries the townland's id), Ward
  and Tara (entries for the parish, electoral division or townlands only); Luttrellstown
  has no entry with a Logainm id at all. Joined strictly by id, these get nothing.
- **Context shows up a wrong choice:** Baldoyle's story is pinned at "Baldoyle or
  Curtistown Lower", which Wikidata calls a townland in Kilmessan, County Meath.
- **Wikidata is not always right either:** its inception year for Dundalk is 3499 BC.
  Narration must say where each fact came from.

## A frontier model for extraction, measured (16 December, no app change)

Claude Opus 5.5 (Anthropic API, effort high, adaptive thinking, 16,000-token cap) read 40
passages of the development set with extract-v3's own prompt and schema: the 2 that GLM
5.2 failed on (output reached max_tokens), 26 holding the hand-check's hardest cases, 7
placed cleanly and 5 where GLM found no story. Its answers went through the books' checks,
lookup-v3 and choose-v3 in a transaction that was rolled back, and were scored against the
hand-check answers of the stories GLM found (130). The answers were given by Claude
(15 December), so the judge and one reader are the same family of model.

- **Cost: $1.67 against $0.36**, though it wrote a third of the tokens (58,976 output
  against 185,010, reasoning included). It thinks little: 12 seconds a passage, 10 tokens
  for an empty one. Reading the whole development set would cost about $7.50.
- **It read both passages GLM could not finish**: 14 stories, 8 placed (College Green,
  Grafton Street, St. Stephen's Green, the GPO, Trim ×3, Tara), not yet hand-checked.
- **Elsewhere it changed little.** 107 of GLM's 130 stories have an Opus counterpart: 91
  with the same place name and 99 with the same verdict. Lookup and choose, not the reader,
  decide them: Sackville Street, the G.P.O., Kingstown and Ben Edar are missed whoever
  reads them.
- **Fewer, larger stories: 115 against 130, 47 placed against 55.** It joins events at one
  place: three bribes of Trim's Chief Justice become one story, and two shootings in Dawson
  Street join one in Upper Mount Street (placed there). It drops stories that name no
  place (four in one Sinn Féin passage, all "missed"), two of GLM's five non-stories, and
  one right story (Monkstown's fox).
- **Its names can be harder to look up.** "Ben Edar" with Howth as the larger place (GLM
  gave "Howth"), Newtown's other name "Saint Peter of Newtown" (lookup-v3 tries the longer
  form first, which makes the choice ambiguous), and "Carrick" for Carrick-Oris (wrongly
  chosen). It named Kells where GLM named nothing.
- **Better kinds of place:** "other" for 41 of its stories against 94 of GLM's.

On the hand-check, Opus would not place more stories correctly; GLM stays the reader. Still
to fix: the two passages GLM could not finish. Worth measuring next: lookup trying the
larger place the book gives when the name itself is not found. (Both done below.)

## The two failed passages read again, and the larger place looked up (lookup-v4, choose-v4, 16 December)

**The two passages GLM 5.2 could not finish** were read again with room for 32,000 tokens
of output: $0.05, 16 stories (9 and 7). Neither needed the room (14,268 and 9,990 tokens),
so the failures were partly chance; the higher cap stays. With lookup-v3 they added 9 pins
(112 to 121). Their 16 stories have no hand-check answers yet.

**lookup-v4: if no name is found, look up the larger place the book gives** (`within`, and
only if the book contains it), marked as such. 53 of the 90 not-found stories have one;
"Dublin" for 32. A first try that only skipped the within and type rules for such a lookup
made things worse: "Dublin" became the city (same_place prefers the settlement), so
Glenasmole ×4, Ben Edar and the Malahide estuary went to the city centre and "County
Dublin" became the city, more precise than the book; "Gibraltar" found a Dublin townland.
**choose-v4**, for the larger place:

- keeps only a town, parish, barony or county (what the prompt asks `within` to be), so
  Gibraltar finds nothing;
- chooses a county by that name over its namesakes: the book does not say whether "Dublin"
  is the city or the county, and the county holds both. A county gets no pin.

Two faults turned up on the way, fixed in choose-v4 for every story: a county failed the
book-area rule, because Logainm gives a county no county (a county now lies in itself);
and a county's point is its middle, so it now counts as a unit of its namesake town by
containing it, not by distance (keeping "Dublin" the city for the story set there).

| Verdict on the hand-check (270) | lookup-v3, choose-v3 | lookup-v4, choose-v4 |
|---|---|---|
| right | 55 | 56 |
| near | 23 | 23 |
| coarse | 2 | 16 |
| missed | 64 | 49 |
| rightly none | 83 | 55 |
| wrong | 26 | 54 |
| not a story, unsure | 17 | 17 |

- **No story changed except through the larger place.** 50 lookups used it: a county 42
  (Dublin, Meath, Westmeath), a town 3 (Trim, Slane, Tara), outside the book's counties 3,
  nothing 2: Gibraltar (a Dublin townland) and Dawson Street (a street; the first try had
  rightly put the Royal Hibernian Hotel there).
- **15 missed stories are placed**, 14 coarsely: Sackville Street ×3, the Coombe and Rock
  Road at County Dublin, Glenasmole ×4, Ben Edar and Inver Domnain likewise, Dunmow and
  Scurlaggeston at Meath. East Meath at Meath is scored right.
- **The 28 new "wrong" are all the verdict flaw:** sites Logainm lacks (the G.P.O., City
  Hall, Liberty Hall, Jacob's, the Royal Hibernian Hotel, Delville, Granges), each placed in
  the county or town that holds it. With the 22 found before, 50 "wrong" are correct
  coarse placements that `Check#verdict` cannot see, because a `not_in_logainm` answer
  records no place to compare with.
- **Pins: 121 to 124**, the three sites at their towns. County Dublin, Meath and Westmeath
  are chosen but not pinned, so the map hardly changes; the stories now record their county.

## Scoring a place Logainm lacks against the place that holds it (16 December)

`Check#verdict` scored every choice for a place Logainm lacks as wrong, so a hotel placed
on its street, or an abbey at its town, counted against the steps. Such an answer now
names the Logainm place that holds it (`checks.holder_logainm_id`, required) and is scored
against that like any other. The 85 such answers, all Claude's, already named that place
in their note; it was copied from there (where a note named two, the one holding the site:
Leeson Street Lower for the bridge, Castleknock's settlement for its castle). One answer
was coarser than the book and is corrected: it puts the Quarter Sessions in "the old
Session House in Green Street", not just in Dublin. (Kennedy's Lane was corrected the same
way at first, wrongly: Logainm's lane is another, in South Dublin; see below.)

| Verdict on the hand-check (270), lookup-v4, choose-v4 | old scoring | new |
|---|---|---|
| right | 56 | 79 |
| near | 23 | 25 |
| coarse | 16 | 40 |
| too precise | 0 | 0 |
| missed | 49 | 84 |
| wrong | 54 | 5 |
| rightly none | 55 | 20 |
| not a story, unsure | 17 | 17 |

- **49 "wrong" were the flaw.** 23 are right (among them Finglas's abbey, churchyard and
  cross at Finglas ×7, the church of Trim at Trim ×2, Grafton Street, Dawson Street, Green
  Street, Slane), 24 coarse (Dublin's sites at County Dublin), 2 near (Marino House at
  Donnycarney, the Rath of Laoghaire at Tara's village point).
- **5 are wrong:** the four known (Baldoyle, Knockmaroon, Clonmacnoise, Naas) and Kennedy's
  Lane, where Logainm's only lane of that name is in South Dublin, not the city.
- **35 "rightly none" are missed:** the steps chose nothing where they could have chosen
  what holds the site: the Grey Friary at Trim ×4, the Royal Hibernian Hotel on Dawson
  Street, Clery's and the G.P.O. on Sackville Street, Jacob's on Bishop Street. Rightly
  none is now only for stories abroad or set nowhere (20).

Missed (84) is now the largest loss by far.

## The unsure answers decided, and the new stories answered (16 December)

Claude decided the 66 answers it had marked unsure, reading each passage again (49 kept,
17 changed), and answered the 16 stories of the two passages read again. All 286 stories
now have an answer, none unsure; all are still Claude's, and a person's save overrides any.
The rules it applied, from the README's definition of a story:

- A bare record of an event counts: building work, a founding, a deed perfected, a dispute
  decided, a find (Patrick's church at Duleek is now a story). A habit, a state of affairs,
  or news of events elsewhere does not (the woman "from Dolphin's Barn" is now not one).
- Where someone was from, a bishop's see, or where pilgrims were going is not where it
  happened: Saint Erc's death, the burning of the "idoll of Trym", the arrest of its
  pilgrims and Finian's baptism are now nowhere in particular.
- Never more precise than the book: "Sackville Street", which Logainm has only in halves, is
  held by Dublin city; an unnamed cross street by Grafton Street too; a castle "near Trim"
  that Logainm lacks by County Meath; Da Derga's Court, which the book puts at
  Bohernabreena or near Donnybrook, by County Dublin; a journey turned back at three
  sentry posts by the county that holds them.

Five answers outside the 66 were wrong and are corrected. Logainm has the General Post
Office (1418532), which the 15 December answers said it lacked (4 answers); it also has
the Four Courts, Christ Church Cathedral and the Magazine Fort, but not Dublin Castle, the
Mansion House or the Bank of Ireland. Castle Street does not hold Dublin Castle, so the
Castle yard is held by Dublin city. Kennedy's Lane goes back to Dublin city.

| Verdict, lookup-v4, choose-v4 | before (270 answered) | after (286) |
|---|---|---|
| right | 80 | 85 |
| near | 25 | 29 |
| coarse | 40 | 41 |
| too precise | 0 | 1 |
| missed | 84 | 91 |
| wrong | 4 | 6 |
| rightly none | 20 | 23 |
| not a story | 10 | 10 |
| unsure | 7 | 0 |

(The "before" column is the table above with Kennedy's Lane still counted right.)

- **Wrong (6):** the four known, Kennedy's Lane, and Saint Erc's death chosen at Slane,
  his see.
- **Near:** three of the new Trim stories chose Trim townland (39220), not the town, because
  extraction typed Trim a townland. The Curse of Tara chose Tara's village point, not the hill.
- **Missed (91), by why nothing was chosen:** outside the book's counties 34, not found 25,
  ambiguous 14, no place named 14, name not in the text 4. The book-area rule in
  ChoosePlace is the largest single cause: Butler's Trim tells of a Parliament in Dublin
  and Simnel crowned at Christ Church, and Mellifont's history reaches Graiguenamanagh
  and Holy Cross, and the rule drops every candidate outside the book's counties.

These were the hand-check's last answers. It was removed the same day: the steps keep only
what they are sure of, and nothing is checked by hand. The 286 answers were exported to
`tmp/checks-2026-12-16.json` (not in Git, since moved to the Trash); the verdicts above are the record.

## Does a book's place-name density predict its yield? (17 December, no app change)

Asked before building book discovery: could a downloaded text be ranked for free, by how
densely it names its own counties' places, before paying to read a sample? Measured on the
nine books with measure-v3's old place-name count (Logainm's Administrative Names), against
what the 20-passage sample of each, spread evenly through the book, actually yielded.

| Book | Pins per passage read | Stories per passage read | Its counties' place names per 1,000 words | Different places in its counties |
|---|---|---|---|---|
| county-dublin-6 | 1.60 | 1.95 | 19.6 | 166 |
| sinn-fein-rebellion | 0.95 | 3.20 | 2.3 | 8 |
| mellifont-abbey | 0.75 | 1.50 | 7.4 | 34 |
| butler-trim | 0.70 | 1.35 | 14.7 | 149 |
| beauties-of-the-boyne | 0.65 | 1.45 | 9.4 | 106 |
| dublin-in-irish-legend | 0.61 | 1.72 | 8.2 | 20 |
| diocese-of-meath-1 | 0.40 | 1.20 | 10.4 | 203 |
| police-magistrate | 0.35 | 1.45 | 3.0 | 43 |
| neighbourhood-of-dublin | 0.25 | 0.65 | 17.4 | 218 |

- No form of the measure ranks the books by yield. Six were tried (all names, names in the
  book's counties, names found only there, their share, distinct names, distinct names per
  10,000 words), on the whole text and on the sample read: rank correlations with pins per
  passage from −0.38 to +0.28. Nine books would need about ±0.7 to mean anything.
- Against stories found, density points the wrong way (−0.48). The Neighbourhood of Dublin
  is a tour listing places: 218 Dublin places and the fewest stories. The Sinn Féin
  Rebellion names 8 Logainm places (its streets and buildings are not administrative
  names) and finds the most stories per passage.
- Stories found in the sample do predict pins (+0.78): reading a sample measures the thing
  itself.
- Not tested: whether density screens out books plainly about somewhere else. All nine
  are on target.

So book discovery ranks by the catalogue record and then reads a sample; it does not
measure place density.

## Finding books for Meath, Dublin, Kildare and Wicklow (find-v1, 17 December)

`FindBooks` searched the Internet Archive's catalogue and Gutenberg's for each county:
its name (guarded), Logainm's towns (guarded) and distinctive terms (unguarded). Only
catalogue records were read; no text was downloaded.

| County | Hits | Scoring 3+ | At the top score (5) | Shortlisted | Text of the shortlist |
|---|---|---|---|---|---|
| Meath | 148 | 39 | 3 | 17 | 8.5 MB |
| Dublin | 2,259 | 783 | 96 | 25 | 18.5 MB |
| Kildare | 261 | 92 | 2 | 25 | 23.5 MB |
| Wicklow | 126 | 48 | 5 | 20 | 7.1 MB |

- **Meath and Wicklow run out.** Fewer than 25 of their records score 3, have a
  downloadable text of 40 KB or more, and are not copies. Most of Meath's hits are short
  journal articles (under 40 KB) or score below 3.
- **Dublin cannot be ordered by its record.** 96 books tie at the top score, and the 25
  shortlisted are the most downloaded of them, not the most useful: the Theatre Royal's
  annals and a register of wills sit beside histories of the county.
- **Terms bring in namesakes.** 11 of Meath's 17 shortlisted name the Boyne, mostly the
  battle and national histories of it. Aughrim (a Wicklow town) found the battle of Aughrim,
  in Galway. Names in authors' and translators' names were scored as places (Mabel Boyne,
  de Slane); Dunsany, the writer, was dropped from Meath's terms.
- **Measured against dark_drive's hand decisions** on its Kildare and Wicklow candidates
  (2 and 3 September): of the books scoring 3 or more, 42% (Kildare) and 55% (Wicklow) had
  been kept, against 38% and 30% of all the usable books. After adding plays and clergy
  charges to the kinds that tell no stories, 45% and 65%; that change was made looking at
  these same decisions, so those two are optimistic. dark_drive's model suggestions were
  kept 74% and 94% of the time, but every book kept had been suggested by it, so that is
  partly agreement with itself, not a fair comparison.

So the record rules narrow a county's hits to the books about it, and turn away what
cannot be read, but rank the on-target books barely better than chance against a person's
choices, and not at all among Dublin's ties.

What changed (find-v2, rank-v1): FindBooks now only filters, keeping records that score 3
or more (Meath 35, Dublin 779, Kildare 92, Wicklow 48), and `RankBooks` has the model order
them from their records before the shortlist is drawn. Whether its order is any better is
to be measured the same way as everything else: pins per passage of each shortlisted
book's sample.

## Ordering the books by the model (rank-v1, then rank-v2, 17 December)

`RankBooks` sent every kept record to GLM 5.2 (via OpenRouter, DeepInfra), 40 to a call:
26 calls, $0.24. The verdicts are kept: rank-v2 redrew the shortlists from them at no cost.

| County | Kept records | Judged not about it | About it | Specific to it | Shortlisted | Text |
|---|---|---|---|---|---|---|
| Meath | 35 | 10 | 25 | 22 | 12 | 5.8 MB |
| Dublin | 779 | 542 | 237 | 202 | 25 | 19.7 MB |
| Kildare | 92 | 34 | 58 | 48 | 25 | 16.5 MB |
| Wicklow | 48 | 12 | 36 | 25 | 15 | 5.2 MB |

- **Dublin's ties are broken.** Of the 779, the model put 542 aside; a sample of them was
  broadsides, grand jury panels, bills, poems and a regimental history. The shortlist is now
  histories of the city, the county and its parishes, and guides; the Theatre Royal and the
  register of wills are gone.
- **rank-v1 let copies and one work through.** Two copies of one Boyne book and one Dublin
  book (catalogues punctuate subtitles differently), copies with no volume given, and eight
  volumes of the Kildare journal took a third of Kildare's places, and six parts of Ball's
  history of County Dublin six of Dublin's. rank-v2 keys a work on its
  first eight words, reads "Co." as county, counts a longer title that begins with a whole
  shorter one (five words or more) as the same work, turns away a copy with no volume when
  a volume of the work ranks higher, and takes at most two volumes of a work: if they yield,
  the rest are read. Ten volumes were held back and ten unnumbered copies turned away.
- **The five-word rule can join two books.** "The life of Saint Bridget" (1861) was taken
  for a copy of a Gutenberg "Life of Saint Bridget, virgin and abbess"; another copy of the
  1861 book is shortlisted, so nothing is lost here.
- **Meath and Wicklow still run out.** Meath's 12 include the siege of Londonderry and a
  history of England (national, low yield): the model said so, and they are last. More books
  for those counties need other searches, not a better order.

Whether the model's order is any better than the record's is still to be measured: pins
per passage of each shortlisted book's 20-passage sample.

## A street named after a place, and a county the book names (choose-v5, 17 December)

Story #321 (*Beauties of the Boyne*) tells of a tumulus "at Knockmaroon, in the Phoenix
Park, near Dublin". Logainm has a Knockmaroon locality and hill in Dublin, and a street
called Knockmaroon near Oldcastle, Meath. Logainm puts nothing inside the Phoenix Park, so
the within rule kept nothing; the book area (Meath and Louth) then dropped both Dublin
places, and the street, alone, was chosen and pinned as a street: 70 km out, looking
precise. #367 ("King Mesgedra's Court in Naas", research only) went to a Dublin street
called Naas the same way. The 20 other stories chosen at a street are streets the story
names (Grafton Street, St. Stephen's Green).

choose-v5 adds two rules:

- **county_named**, before the book area: when the book's own words for where (found in
  the book, less the story's own place name) name a county, keep the candidates in it.
  What the book says of the story beats what the book is about.
- **named_after**: no lone street for a story not about a street when a place of the same
  name was a candidate; the street is named after it.

Re-run on all 286 stories, five changed and none of the rest: #321 to Knockmaroon, Dublin
(a settlement); #123 to Dunbrody's parish, Wexford ("of Dunbrody, Co. Wexford"); #138 and
#265 to counties Waterford and Westmeath, which get no pin; #367 to none. The map went from
110 stories to 111.

Two other ways were tried and not taken. Reading all of the book's words for where as a
larger place, not only a county, moved Killyon to an electoral division and Donore to a
doubtful townland, through Logainm's modern "Trim (municipal district)". Ignoring modern
areas as containers instead would lose Newtown Trim (#338, #339), right only through one.

## The placed stories reviewed (choose-v5, pin-v2, 17 December)

Every placed story was marked thumbs up or down at `/admin/reviews`: 122 of 125, **120
right and 2 wrong**. Both wrong were put at Dublin's city point: #314, "in Dublin Castle",
and #359, Tristan arriving "at Dublin in Ireland".

The places are right but coarse, and they stack:

| Precision | Placed | Right | Wrong |
|---|---|---|---|
| settlement | 68 | 65 | 2 |
| townland | 23 | 22 | 0 |
| street | 19 | 19 | 0 |
| parish | 10 | 9 | 0 |
| site | 4 | 4 | 0 |
| feature | 1 | 1 | 0 |

- **125 stories on 59 points.** Finglas holds 12, Mellifont 11, Trim 12 (as two marks), St.
  Stephen's Green 5. Most say no more than the place: "at Finglas", "in Trim".
- **26 of the 121 not at a site name a building or site** the story happened in, and are
  placed at its town, townland or parish: "in his own Castle of Trim", "at the monastery of
  Mellifont", "Mulhuddart church", "Within the castle walls" (Dunsoghly). Logainm is a
  gazetteer of names: it has the town, rarely the castle or the churchyard. None of the 17
  stories the model typed castle or church or abbey is at a site.
- **One place, two marks.** Trim is chosen as the town for 9 stories and the townland for
  3; Mulhuddart as the parish for 3 and the village for 2. The kind of place the model gave
  ("townland", "parish") picks a different unit of the same place, so their marks overlap.

## Landmarks inside the chosen place (dry run, 17 December)

33 placed stories, none yet at a site, name a landmark in the book's words or the type the
model gave them: castle, church, abbey, churchyard, bridge, house or cross. For each, the
SMR (`monuments`) and OpenStreetMap (`osm_features`) were searched within the pin's circle
(pin-v2's radius; for a townland, the SMR records in that townland too) for landmarks of
the kind named. A landmark counts as found when one there is named in the book's words
("Trim Castle" for "his own Castle of Trim", "Dunsoughly Castle" for "Dunsoghly Castle"),
or when it is the only one of its kind there (several within 150 m count as one site). A
scratch script, not a step: nothing was written.

| | One landmark | Several | None |
|---|---|---|---|
| OpenStreetMap | 16 | 9 | 8 |
| SMR | 14 | 13 | 6 |
| Either | **19** | 8 | 6 |

- **Where both find one, they agree to 1–19 m** (11 stories): Trim Castle, Castleknock
  Castle, St Canice's church and graveyard at Finglas, Mellifont's graveyard, Grange Abbey.
- **Each fills the other's gaps.** OpenStreetMap names what the SMR only types: Dunsoughly
  Castle among four castle records near Ward, Slane Church, Newtown Abbey. The SMR finds
  what OpenStreetMap's circle misses: Mellifont Abbey, 910 m from the townland's point but
  recorded in the townland, and the one bridge at Finglas.
- **Several, in towns** (8): Trim's churches (6 in OpenStreetMap, 10 in the SMR), the houses
  of Dawson Street and St Stephen's Green, Mulhuddart's two churches. These need the name:
  where the book gives none, the story stays at its town.
- **None** (6): Finglas Abbey (twice: no record of the kind), two unnamed houses, Grafton
  Street's cross, and Dublin Castle, whose story (#314) was chosen at Dublin's city point,
  2.9 km away: the choice is wrong there, not the search.
- **The 19 are candidates, not answers**: no one has looked at them yet.

## Landmarks found (FindLandmark, landmark-v1, 17 December)

Run on all 286 pins, from the local tables: **12 found**, 6 several, 3 none, 100 unnamed
(the book's words for where name no landmark), 165 skipped (no point, a site already, or
wider than a parish). 11 of the 12 are published: those 11 stories moved on the public map from
a circle to a dot.

| Stories | The book's words | Landmark | Rule | Point | From the pin |
|---|---|---|---|---|---|
| #237, #238 | "in his own Castle of Trim", "in the castle yard" (Trim) | Trim Castle | named | SMR | 540 m |
| #134 | "at the monastery of Mellifont" | Mellifont Abbey | named | SMR, by townland | 906 m |
| #119 | "\"God's Acre\" at Mellifont, the cemetery of the monks" | Mellifont's graveyard | only one | SMR, by townland | 847 m |
| #287 | "Within the castle walls" (Dunsoghly Castle) | Dunsoughly Castle | named | SMR | 227 m |
| #266 | "the Castleknock stronghold" | Castleknock Castle | named | SMR | 650 m |
| #298, #315 | "in the churchyard" (Finglas) | St Canice's graveyard | only one | SMR | 204 m |
| #275, #278 | "Mulhuddart church", "to the church of Mulhuddart" | Church of Mary (ruins) | only one | SMR | 1,111 m |
| #339 | "the cathedral church of Saint Peter of Newtown, near Trim" | Newtown Abbey | named | SMR | 253 m |
| #255 | "in the Church of the Grange of the Priory of All Saints at Baldoyle" | Grange Abbey | named | OpenStreetMap | 383 m |

- **Several** (6): the churches of Trim (twice: five sites, the book naming none), Chapelizod,
  Donnycarney and Donnybrook, and "Finglas Bridge", which is neither Finglaswood Bridge nor
  Cardiff's Bridge by name.
- **None** (3): Finglas's "Celtic abbey" (twice: the SMR records the site as a church, not
  a religious house) and Dublin Castle (#314, chosen at Dublin's city point 2.9 km away:
  the choice is wrong, not the search).
- **Stricter than the dry run (19)**, on purpose. The step reads only the book's words: the
  dry run also took the kind of place the model gave, which is generated text. Seven stories
  the model typed castle or church have words that name none ("at Castleknock", "stationed
  at the Ward"), and stay at their town. And every record of the kind must make one site:
  Ward's four castle records are four sites, so OpenStreetMap's one castle there is not
  enough.
- **Fixed while building**: "the cross streets" read as a cross; "Our Lady's Well", a
  place of worship in OpenStreetMap, counted as a church; "Chapelizod" matched "chapel".
- **All 12 marked right** on the review page, the same day. All placed stories: 121 right,
  2 wrong (#314 and #359, both at Dublin's city point), 2 unmarked.

## A city's circle (pin-v3, landmark-v2, 17 December)

Both stories marked wrong sat on Logainm's point for Dublin, which lies by the docks: 2.3 km
from the GPO, 2.9 km from Dublin Castle, 3.6 km from the Grand Canal at Portobello. A city
was pinned as a settlement, a 1.2 km circle, too small to hold it, so FindLandmark could not
reach Dublin Castle. A city is now its own precision with a 4 km circle (the old city
between the canals), and FindLandmark looks in it.

- **#314, "in Dublin Castle"**: now at Dublin Castle (SMR DU018-020488, an Anglo-Norman
  masonry castle; named by OpenStreetMap), 2.9 km from the city's point.
- **#359, "at Dublin in Ireland"** and **#209, "in the city of Dublin"**: no landmark named;
  they stay on the city, now drawn as a 4 km circle.
- Nothing else moved: 3 pins are cities (all Dublin), 13 landmarks found.

## Logainm first, then OpenStreetMap by name (lookup-v5, choose-v6, landmark-v3, 17 December)

Of 161 stories not on the map, the largest group was Dublin's: 36 placed only in County
Dublin and about 25 whose names Logainm lacks, most from the 1916 diary (*Sinn Féin
Rebellion*) and the police magistrate's book. They name buildings and streets: the G.P.O.,
the College of Surgeons, Sackville Street. OpenStreetMap (already loaded) holds most of them,
under today's names or old ones: O'Connell Street is tagged "Lower/Upper Sackville Street",
City Hall "Royal Exchange", Christchurch Place "Skinners Row". Logainm has the General Post
Office and O'Connell Street, but as Upper and Lower halves and not under the old name.

Built: LookUpPlace asks Logainm first, then its names respelt (a doubled letter single,
hyphens dropped), then the larger place the book gives, then the book's county where
OpenStreetMap holds a building or street of the name. FindLandmark looks first for a
building or street by name, old name or initials, in the pin's circle or the county.
osm_features gains 70,545 named buildings, amenities and offices and 1,703 renamed streets,
each with its county (166,334 in all).

| | Before | After |
|---|---|---|
| Stories placed | 125 | 151 |
| Published | 111 | 132 |
| Landmarks found | 13 | 33 (20 by name) |

- **By name, 20:** General Post Office ×4 (by initials, the heritage-listed one preferred over
  Garristown's), Sackville Street ×5 (O'Connell Street's stretches, one 494 m circle), Royal
  College of Surgeons ×3, Dublin City Hall, Liberty Hall, Clerys, Mercer's Hospital (an old
  name on an RCSI building), W&R Jacob's, Skinner Row (Christchurch Place), the Coombe and the
  Mansion House. All in County Dublin, all but one from the 1916 diary.
- **Respelt, 6:** Glennasmole ×5 (Glenasmole; *Dublin in Irish Legend*, not published) and
  "Rock-road" (Rock Road).
- **Several, left at the county:** "Exchange" (the Royal Exchange, now City Hall, and an
  office called The Exchange), "Bank of Ireland" (104 branches and machines), "Phoenix House".
- **Not recorded:** the Royal Hibernian Hotel ×3 and the Linen Hall barracks (demolished),
  Boland's bakery, Jacob's biscuit factory ×2 (the record is "W&R Jacob & Co.", and every word
  of the book's name must be in it), the Head Police-Office.
- **Refused, rightly:** a one-word name across a county counts only for a heritage-listed,
  historic or renamed record. Without that rule, "Boyne" went to a viewpoint called Boyne,
  "Lower Castle Yard" to a shop called Castle Yard in Dalkey, and Delany's "Delville"
  (Glasnevin, demolished) to a ruined house called Delville in Lucan.
- The 13 landmarks found before are unchanged. Not yet checked by a person: the 21 newly
  published stories are on the review page.

### Outside the book's area (choose-v7, 17 December)

35 stories were dropped because no place of their name lies in the counties the book is
about. Searching OpenStreetMap by name in the book's county would have placed none of them:
most are places outside it that Logainm already has (Dublin, Kilkenny, Christ Church, in
books about Meath). Two changes, measured first on a rolled-back run, then made:

- **A city, town or county elsewhere is kept** when no candidate is in the book's counties.
  A townland, street or minor feature elsewhere is still a namesake and dropped.
  Placed: Dublin ×4 (parliaments and the Council Chamber, from Butler's *Trim* and the
  *Diocese of Meath*), the Castle of Dublin (then Dublin Castle, by name, in the SMR),
  Kilkenny ×2 (parliaments), Wexford, Dundalk, Greystones (where the nurse set out on foot),
  Newry (Mellifont's first daughter house). Dunran, which the book puts only "in Wicklow", is
  given County Wicklow and no point: the county is kept too, so the larger-place rule still
  prefers it to its town.
- **Old county names read as today's:** "King's County" is Offaly, "Queen's County" and
  "Leix" Laois. Placed: Durrow ×2 (Offaly, not Durrow in Laois, Kilkenny or Westmeath) and
  Obowey (Timahoe, Laois).

Stories placed 151 → 165, published 132 → 146; nothing else moved. Still dropped, 20:
namesakes (Pigeonhouse ×3 and Shelbourne in Offaly, Poulaphuca in Clare and Kerry, Saint
Mary's Abbey in Wexford for Trim's), places abroad (Avignon, Cornwall), bare "Castle" and
"Park", and two Dublin churches Logainm has as ecclesiastical sites: St Patrick's Cathedral
would be placed if ecclesiastical sites were kept elsewhere too, Christ Church not (Logainm
gives it no point). Not kept: ecclesiastical sites are namesake-prone (Saint Mary's Abbey).

### Old town names (lookup-v6, choose-v8, landmark-v4, 18 December)

Of the 15 ambiguous stories, Kingstown ×5 (troops landing, steamers for Liverpool; the 1916
diary and the police magistrate) is the harbour town, called Dún Laoghaire since 1920.
Logainm answers "Kingstown" with three Dublin townlands 4 to 26 km from it, and its record
for Dún Laoghaire carries no old name, so none was chosen, rightly. OpenStreetMap's
Dún Laoghaire carries `old_name=Kingstown`; 43 towns, villages and suburbs carry old names
(Queenstown, Cobh; Maryborough, Portlaoise; Parsonstown, Birr).

Built: those 43 load as `place:` features, kept out of the landmark searches. LookUpPlace
asks Logainm for the town by today's name when the book's name is its old name, and keeps
Logainm's town within 2 km of OpenStreetMap's; ChoosePlace prefers it to the places that
bear the old name now. CLAUDE.md's rule allows it (decided 18 December). All five
Kingstowns go to Dún Laoghaire as a town (1.2 km circle): placed 165 → 170, published
146 → 151, nothing else moved.

The reload of OpenStreetMap changed which of two College of Surgeons records, 58 m apart,
FindLandmark took as the point: ties went by database order. They now go by reference
(landmark-v4), and the point is the one it was.

Left ambiguous, rightly: Donore ×3 (one near Drogheda, as village, parish and townland, and
townlands near Moynalty and Trim; the Trim friars' "Friary of Donore" may be the one near
Trim), Tara and Mellifont (also townlands in another county), Jamestown (four Dublin
townlands), Newtown (13 Meath townlands), Lucan Road ×2, Leeson Street (Upper and Lower), and
Hyde Park (the book's is in London).

## Fifty more books lined up (18 December)

The shortlisted books RankBooks judged very high or high in place yield, less two that
failed the gate on 14 December (Gilbert's *History of the City of Dublin* vol. 1, the
*Statistical Survey of Meath*), plus the next two Meath books by rank: 24 Dublin, 12
Kildare, 7 Meath, 7 Wicklow; 49 Internet Archive scans and one Gutenberg text, 27.6 MB.
30 are public_release (published by 1855, or every author's death by 1955 in the
catalogue); 20 are internal_research until a death year is found.

Loaded, measured and split. **24 passed the gate.** 8 failed narrowly and are read anyway,
each reason recorded in `config/books.yml`: footnotes and abbreviation keys counted as
broken paragraphs (Taney 3.09%, Booterstown 3.03%, Castledermot, the Boyne diaries,
*Temair Breg*), stray `^ < >` marks counted as garble (Ball 1902, the Bray guide), Latin and
Irish counted as unknown words (the Curragh). **18 stay out:** the two *Chartularies of St
Mary's Abbey* (56% and 68% unknown words: Latin charters); garbled scans (the *Statistical
Survey of Kildare* 38 per 1,000 words, the *Hand-book to Wicklow* 19, Ball 1903 18, Gilbert
vol. 3 14, the 1919 Ward Lock guide 13, *Fingal and its Churches* 12, Fitzpatrick's
*Dublin* 10, both Kildare journals 9, Sherlock's *St Brigid*, Tottenham's *Maynooth*,
Alexander's *Rebellion*, the 1908 *Handbook*); and unknown words with broken paragraphs
(Gilbert's *Viceroys* 12%, Comerford's *Kildare and Leighlin* vols. 1 and 3, 5%). The
gate's ranking by the model did not foresee the scans' state: 6 of the 18 were "very high".

32 cleared, 4,143 prose passages: $13.77 to $20.90 to read in full (GLM 5.2, DeepInfra),
about 18 hours at 16 seconds a passage one at a time; a 20-passage sample of each, 622
passages, $2.11 to $3.11, about 3 hours. The first nine books still have 1,202 passages
unread ($4.00 to $6.06): they were read in samples.

## The fifty sampled (extract-v3, lookup-v6, choose-v8, pin-v3, landmark-v4, 19 December)

20 prose passages from each of the 32 cleared books, spread through each (the whole book
where it has fewer: the Boyne diaries 16, the Curragh 10, *The Boyne Valley* 17): 622
passages, $2.82 with GLM 5.2 on DeepInfra, about 23 seconds a passage. Two failed, the
output running past 32,000 tokens.

**907 stories, 483 placed: 0.78 a passage** (the first nine books: 0.96). 166 of them at
a site, a street or a landmark the book names. Meath books place best (0.91), then Dublin
(0.84), Kildare (0.77), Wicklow (0.50). By book, from 2.00 a passage (the Boyne diaries)
to 0.10 (the 1884 Bray guide); 22 of the 32 place 0.6 or more. The best are mostly
internal_research: 13 books placed 237 stories that cannot be published yet, among them
Chart's *Story of Dublin* (1.60), Peter's *Sketches of Old Dublin* (1.35) and Collins's
*Life in Old Dublin* (1.30), all strong on streets and buildings. The 19 public books
placed 246, 237 published. The map went from 170 placed stories to 653.

Lost, by cause: not found in Logainm 126 (foreign places, from Powerscourt's German
pictures to Flanders; "Boyne" ×12, a river; old spellings: Hillsbourrow, Naule, Rapho,
Annagassen), placed only at a county 84, outside the book's area 65, no place named 52,
several places fit 45, the name not in the book's text 29.

Wrong or missing, seen while reading the results:
- *Historical Reminiscences of Dublin Castle*: about 20 stories are about "Dublin Castle"
  but the text says "the Castle"; the name is in the title and running heads only, so it
  is not looked up (name_not_in_text). Not changed: it would need a rule that the title
  is the book's text.
- Logainm has Christ Church Cathedral as a site with no point, so 7 stories from Wright's
  guide have no pin. Looking for the book's name in the county instead, as for a county,
  was tried and dropped: "Christ-church" finds Christ Church in Sandymount, a Methodist
  church, because the cathedral's record is "Christ Church Cathedral".
- Places that moved or were renamed: the Royal Hibernian Academy went to today's
  building in Ely Place, not Abbey Street; "Mary's Lane" to a namesake near Pearse Street.
  Not changed.
- Fixed (lookup-v7, landmark-v5), each checked first on a run of steps 5 to 8 over all
  1,193 stories, rolled back:
  - The search by name took shops: "Crow's Nest" (the Dublin Society's house in Crow
    Street) went to a barber's of that name, twice. About 7,200 named buildings are shops,
    pubs or cafés. Now one found only by its name counts only if it is heritage-listed,
    historic or under an old name (J.W. Sweetman, now J.R. Mahon's, still counts; the
    Brazen Head is in as an attraction).
  - "Royal Hospital", less "Royal", matched a building named "Hospital 1" at St James's.
    Now a record named only by what it is names nothing. A first version took the words
    of the book's name too, and lost "the City Hall" (Dublin City Hall): dropped.
  - "conducted him from church to the Cornmarket" went to a church 85 m from Cornmarket.
    Now words after "from" do not count for a kind.
  Six stories changed and no others: the three above, now unplaced or at their street,
  and three "from" phrases that had found nothing. 650 placed, 385 published.

## The twelve read in full (lookup-v8, landmark-v6, 19 December)

All 2,069 prose passages of the 12 read (GLM 5.2, DeepInfra): $8.20 in all for the 12,
samples included, against $9.32 estimated. 37 passages failed on OpenRouter's rate limit
(429) and 3 at the 32,000-token limit; all 40 were read on a second try. 2,859 stories,
1,583 placed and 1,542 published (lookup-v10, choose-v9). Placed a passage, by book:

| Book | Passages | Stories | Placed | Placed a passage |
|---|---:|---:|---:|---:|
| Tallaght | 76 | 153 | 119 | 1.57 |
| Gilbert, History of the City of Dublin | 93 | 231 | 121 | 1.30 |
| Ball, County Dublin (1902) | 114 | 148 | 120 | 1.05 |
| Booterstown and Donnybrook | 294 | 370 | 255 | 0.87 |
| D'Alton, County of Dublin | 416 | 664 | 355 | 0.85 |
| Ball, County Dublin (1906) | 164 | 174 | 121 | 0.74 |
| Castledermot crosses | 22 | 27 | 16 | 0.73 |
| Dublin Catholic cemeteries | 194 | 191 | 115 | 0.59 |
| County Wicklow guide | 112 | 118 | 64 | 0.57 |
| Battle of the Boyne | 275 | 428 | 146 | 0.53 |
| Powerscourt | 94 | 150 | 48 | 0.51 |
| Diocese of Meath, vol. 2 | 215 | 205 | 103 | 0.48 |

Read in full, the Boyne, the Wicklow guide and Powerscourt placed 0.5 a passage, as their
samples had. The Diocese of Meath fell from 0.64 to 0.48 when its index stopped being
looked up. Across all books: 3,706 stories, 2,042 placed, 1,738 published; published at a
settlement 830, a site 250, a townland 188, a street 169, the city 137, a parish 123, a
feature 38, a barony 3. 45 newly chosen places were described: 35 found in Wikidata.

Reading the first finished books' landmarks by hand:
- Fixed (lookup-v8, landmark-v6), checked first on a run of steps 5 to 8 over all 1,849
  stories, rolled back:
  - Two words were one when their first five letters matched and their lengths were within
    two. That joined Curragh and "Curran's" (a building), Kilmacrinan and Kilmahuddrick,
    Ballysonan Castle and Ballyteague Castle, Peter's Church and "Peterson of Dublin" (a
    tobacconist), and Knocktow and Knockbrack (which put the story in County Dublin). Now
    the first five letters must match and the words be a letter apart, two in words of
    eight or more. Measured on every landmark found by name: it loses those five and keeps
    every right one (Bulloch and Bullock, Dunsoughly and Dunsoghly, Clonmacnois, Houses,
    Sweetman's).
  - "in Abbey-street" went to St Mary's Abbey. Now a kind in a street's name (Abbey,
    Church, Castle, Bridge Street and so on) names no landmark.
  Six stories changed and no others: the six above, now unplaced, at no landmark, or at
  their pin.
- Not changed: Logainm's only Abbey Street in County Dublin is Howth's, so the city's Abbey
  Street (Gilbert's printing office) is pinned at Howth. Artane's and Beaumont's castles
  both went to one unnamed SMR castle, so one is likely wrong. Brian Boru's body "conveyed
  to their cathedral" in Armagh went to the Catholic cathedral's cemetery, not the old
  cathedral.
- Fixed (lookup-v9): Solyman taking Rhodes in 1522, which D'Alton tells because the Knights
  of St John held Clontarf, was on the North Bull. Logainm has no Rhodes; the model gave
  "the island" as another name for it, and Logainm's only Dublin townland of that name is
  "North Bull or The Island", off Clontarf by chance. Now an other name with no capital
  letter is not looked up. Checked first on a run of steps 5 to 8 over all 2,778 stories,
  rolled back: that story, now not found, and no other changed.
- The story page now shows the paragraph a story was read from, the whole passage, and how
  it was placed (the book's words, what Logainm was asked and gave, the place chosen and
  those set aside, and the mark): that is how the North Bull was seen.

## A spot check of 50 published stories (19 December)

Fifty published stories chosen at random (lookup-v9, landmark-v6), each read against its
passage and its placing:
- 42 in the right place; 7 of them at a landmark, all 7 right (Dublin Castle twice, Monkstown
  Castle, St Matthew's in Ringsend, Tallaght's old church twice, College Green as Hogges).
  Some could be finer: Glasnevin Cemetery, Booterstown Church, the Finglas cross ("the
  ancient cross") and Baggotrath Castle are in their town's or townland's circle.
- 1 not known: the battle of the wood of Tolka, put at Castleknock, the book's larger place.
- 3 in the right place but not stories: lines of the index of *The Diocese of Meath*, vol. 2
  ("Mullingar ... town burned, i., 289"), read as prose. All 35 published stories from
  passages thick with page references come from that index.
- 4 wrong:
  - St John the Evangelist's, Sandymount: the book says "in the parish of Donnybrook", and
    the village was chosen; its circle (1.5 km) misses the church, 2.3 km away.
  - The Devil's mill at "Clonsillagh": not found in Logainm (Clonsilla), so put at
    Castleknock, the larger place; its circle misses Clonsilla, 3.6 km away and more.
  - A race in Luttrellstown Park (the demesne), 1790: put on Luttrellstown Park, a modern
    street 2.5 km from the castle, Logainm's only place of the name, as a street (150 m).
  - Swords Castle's parliament house: the model gave the passage's heading, Donnycarney,
    though the passage had moved on to Swords.

100 more, chosen the same way and none of the first 50: 94 right, 6 wrong, none from an
index. Across the 150: 136 right (91%), 10 wrong, 3 index lines, 1 not known. The 6:
- The quoit club at St Anne's monastery, Glenasmole: put in St Anne's parish in the city.
  The book puts it in Tallaght, but no candidate lay in Tallaght, so that was not used.
- Smyth "took the hill-side ... in Tipperary" (1848): put at Tipperary town, the county set
  aside as the same place as the town. Of 95 published stories placed where a county was so
  set aside, those read (Dublin, Kilkenny, Armagh) are right; "Tipperary" is the exception.
- "Into the wilds of the County Wicklow": put at Wicklow town. "County" is dropped from the
  name before it is asked; 1 published story.
- The parliament at Baldoyle, 1373, in a book about Trim: every Baldoyle in Dublin set
  aside as outside the book's area, and a Meath townland, "Baldoyle or Curtistown Lower",
  kept. Another book places the same parliament right, at Grange Abbey, Baldoyle.
- Lord Castlemaine's church at Moydrum, near Athlone: the book's larger place, "Meath", is
  the diocese, which takes in Westmeath, but was read as the county, so a Meath townland,
  "Moydrum or Bogstown", was kept.
- Four fairs "in this town" (Swords): put at Donnycarney. The scan of D'Alton lost its
  headings from Clonliffe to Portrane, so 35 passages, Santry and Swords among them, are
  all under "Donnycarney". 6 published stories are placed by a name found only in a heading.

Five fixes followed (lookup-v10, choose-v9), each checked on a rolled-back run of steps 5
to 8 over all 3,156 looked-up stories: 148 changed, 48 of them published.
- An index (more than 12 page references in 1,000 characters; prose stays under 9) is not
  looked up, nor read again: the 41 stories above that line all came from the index of
  The Diocese of Meath, vol. 2. 39 placed, 34 published, come off the map.
- A name that says County keeps the county: "the County Wicklow" is no longer Wicklow town.
- "In the parish of Donnybrook" keeps the civil parish: St John's, Sandymount, is inside
  its circle, not 2.3 km from Donnybrook village.
- An old "-agh" ending is tried as "-a": Clonsillagh is Clonsilla, Loughreagh Loughrea.
- A namesake far from the larger place the book gives is dropped. Where no candidate lay
  inside the larger place, 159 placed stories, most were right (Bullock, which Logainm
  does not put inside Blackrock), so a candidate is dropped only if more than 8 km from
  Logainm's place of that name in the book's counties, or with no point, and never a town
  of the book's own name (Bray, "near Blackrock"). If none is left, the larger place is
  chosen. Of 15 placed stories over 8 km away, 11 were wrong: Golden Bridge put at Golden
  in Tipperary, Moira House in Down, Annfield, St Mary's Church, Donnybrook, 11 km off.
  About 30 stories unplaced before are now at the larger place (Old Bawn, Friarstown at
  Tallaght; St John's Well at Kilmainham; St Mary's Abbey at Trim), or at a landmark found
  inside it (Sheep Street, Rosemary Lane, Leinster House). The larger place is a town
  where the book names one, so a house out in the parish (Templeogue House, 3.5 km from
  Tallaght) lies outside the circle. One story is made wrong: "the coast of Flanders",
  under the lost heading Donnycarney, is put at Donnycarney.

## A spot check of 200 more (lookup-v10, choose-v9, 19 December)

200 published stories at random, none checked before, from 22 books (D'Alton 42,
Booterstown 29, the Boyne 20, Tallaght 18, Gilbert 18 and others): 187 right (93.5%), 9
wrong, 4 at a doubtful landmark or too fine.
- 5 at a town of the name in another county: the battle of Aughrim (Galway) four times at
  Aughrim in Wicklow, once at an SMR site there; the Shannon at Shannon town. Across the
  map, 10 stories are at Aughrim, Wicklow, and 7 at Shannon, Clare.
- 2 abroad, put at a namesake in the book's county: Whitehall (London) at a Meath
  townland, the battle of Shrewsbury on Shrewsbury Road.
- 2 at the larger place, whose circle misses them: Lord Ely's lodge on Mont Pelier, 5 km
  from Tallaght village; Kingstown Harbour at Blackrock, the chapter's place, because
  "Harbour" is not taken off the name as "Castle" or "Bridge" are, so the old name
  Kingstown (Dún Laoghaire) was never asked.
- Doubtful: Castledermot's abbey, pillaged in 1040, at the Franciscan friary (founded 1302);
  Synge's chapel at Killorglin at an SMR site; the five-mile stone "on Donnybrook-road" on
  today's short Donnybrook Road; Talbot's Leap at the church it lies below.
Of 154 published stories on a Logainm street, 22 have a book's name with no street word
and are not about a street. Most are right (the Theatre Royal in Crow Street, the Hoges as
College Green); some are housing estates named after the place (Luttrellstown Park,
Castleknock Lodge, Brazeel), the street-name risk seen in the first 50.

## Every published story checked (lookup-v10, choose-v9, 19 December)

All 1,738 published stories, judged by the same standard: the 200 above by hand, the other
1,538 by ten Claude reviewers of about 154 each, from the passage around the quote, how
the story was placed and the mark with its circle, without the web. Right means where the
story happened lies in the circle, or the landmark is the building meant.

| | Stories | Share |
|---|---|---|
| Right | 1,553 | 89.4% |
| Wrong | 115 | 6.6% |
| Doubtful (a building, a point too fine, a circle's edge) | 68 | 3.9% |
| An index line; where unknown | 1; 1 | |

The reviewers were a little stricter than the hand checks (91% of 150, 93.5% of 200), most
often at a circle's edge. By book, the Boyne (81%), Tallaght (76%) and D'Alton (86%) are
worst; Gilbert, the cemeteries, Booterstown and Powerscourt are 94-98%. By how the story
was placed: inside the larger place the book gives 96.5%, not a modern area 98.6%, the
only candidate 89%, a landmark 84%, the book's area 81%, a town elsewhere 84.5%.

The 115 wrong, by cause:
- 30 at a namesake in another county. A town elsewhere chosen though another town of the
  name exists (Aughrim, Galway, at Aughrim, Wicklow, 11 times; Ballymore Eustace at
  Ballymore, Westmeath; Castletown; Carrick); a river at a town (the Shannon, 6); a townland
  in the book's area chosen over the town everyone means (Cavan, Clonmel, Finglas, Tara,
  Ballymore in Offaly, Louth or Meath); Kells in Kilkenny for Kells in Meath.
- 25 at the larger place, whose circle misses them: mostly the Tallaght book (Mont Pelier,
  Mount Venus, Ballinascorney, Templeogue, Kilvare, at Tallaght village's 1.5 km circle).
  The larger place chosen as a town or village is right for 55 of 107 stories; as a county
  49 of 56, as a parish 11 of 11.
- 13 at a namesake inside the book's area: St Catherine's by Leixlip at St Catherine's
  parish in the city (4), Baldoyle at "Baldoyle or Curtistown Lower" in Meath, Moydrum,
  Newtown, Moortown, Abbey Street in Howth.
- 12 at the wrong landmark: St Mary's, Haddington Road, for St Mary's, Mary Street; the
  Academy's later house; a pub named Sweetman's; a modern church of St John the Baptist.
- 9 abroad, put at an Irish namesake: Whitehall (5), Shrewsbury, Richmond, Bond Street,
  the Skerries off Anglesey.
- 9 from D'Alton's lost headings (Donnycarney for Swords, Flanders, Arundel,
  Philadelphia, Portrane) and two stale running heads (Shanganagh for Killiney).
- 5 on a modern street named after an old house (Luttrellstown Park, Castleknock Lodge,
  Santry Court).
- 7 on a stand-in point: Logainm gives a street it cannot place the point of its city (44
  Dublin streets share 53.3475, -6.2588; Cork, Waterford, Galway, Kilkenny, Sligo and
  Limerick have their own). Brazeel (near Swords), Dolphin's Barn and Oxmantown Green
  were put there; College Green (40 stories) is right only because the stand-in lies
  350 m from it.

Rules measured against these verdicts, before any code:
- A town elsewhere becomes ambiguous if another settlement of the name exists, and a
  river, lake, hill, island, coast or valley gets no town elsewhere: 25 stories leave the
  map, 19 wrong and 6 right (Cashel 2, Dromore, Ballinamore, Glencullen, Tallaght).
- A townland in the book's area is not chosen when the name is a town only outside it:
  13 leave the map, 11 wrong (Whitehall 5, Ballymore 2, Baldoyle, Tara, Clonmel, Cavan)
  and 2 right (Hollywood, Ballyreagh).
- A street Logainm marks as not accurate has its city's point: pinned at the city's 4 km
  circle, Dolphin's Barn and Oxmantown Green become right, College Green coarser.

### How it was checked

The aim was a verdict on every story the public map shows, so that a change to a step can
be scored by the stories it moves, not by a new sample.

**What was checked.** `Story.published` at lookup-v10, choose-v9, pin-v3, landmark-v6:
1,738 stories from 27 books. The 200 of the spot check above (random, `md5(id ||
'spot3-19dec')`, excluding the 189 checked before) were judged by hand; the other 1,538
went to reviewers. The 189 of the earlier checks were judged at older versions, so they
were judged again.

**What a reviewer saw.** One block per story, written by a script from the database (no
generated text but the model's own fields, each marked as such):
- the id, book, passage number and the passage's heading;
- the book's name for the place, the other names, the larger place the book gives, the
  kind of place, and the book's own words for where (each only when found in the book);
- every name asked of Logainm, with how many places it gave, and which were respellings,
  the larger place, the larger place asked around, or today's name for an old one;
- the place chosen (name, category, county) and the rules that chose it;
- the mark: a circle of a given radius at a point, or a landmark (name, SMR or
  OpenStreetMap reference, kind, metres from the place's point), with its coordinates;
- the passage around the quote: 260 characters before it and 160 after, from the
  passage's text where the quote was found (`TextMatch.quote_range`), the quote itself if not.

**Batches.** The 1,538, ordered by book, passage and story, cut into ten batches of about
154, so that a reviewer reads a book's stories together and sees its headings run on.

**Reviewers.** Ten Claude subagents (Opus 5.5) at once, one batch each, with one brief.
They could read their batch and write their verdict file, and nothing else: no web, no app,
no database. Each took about 2½-4½ minutes and about 120,000 tokens; the ten ran in about
five minutes.

**The brief, in short.**
- Right: where the story happened, read from the passage, lies in the circle, or the
  landmark is the building or site the book means. Coarse is right: "in Dublin" at the
  city's 4 km circle; a church in Finglas in Finglas's circle; a place inside the larger
  place, put at it, if inside or at the edge of its circle.
- Wrong: a different place of the name (Aughrim, Galway, at Aughrim, Wicklow; the Shannon at
  Shannon town; Whitehall, London, in Meath; the battle of Shrewsbury on a Dublin road), or
  the spot clearly outside the circle (Mont Pelier, 5 km from Tallaght, in its 1.5 km circle).
- Doubtful: probably the wrong building, a street or point finer than the book supports, or
  not sure the spot is inside the circle. Index: an index or list line, not a story.
  Unknown: where it happened cannot be told.
- A cause for each wrong or doubtful one, from a fixed list: town_elsewhere,
  abroad_namesake, namesake_in_area, larger_place_misses, wrong_landmark, over_precise,
  wrong_heading, county_as_town, street_estate, not_a_place_story, other.
- Use the passage and knowledge of Irish places; 0.01° is about 1.1 km north-south and
  0.67 km east-west here. Known pitfalls named: D'Alton's lost headings (judge by the
  passage, not the heading), housing estates named after old houses, a larger place taken
  from a heading.
- Output: one line per story, `id, verdict, cause, note`, tab-separated; a reply of under
  300 words with the counts and every wrong and doubtful story.

**Putting them together.** The hand verdicts were written in the same form. The eleven
files were joined and checked: 1,738 lines, four fields each, no id twice, none missing,
none extra. They were then counted by verdict, cause, book, and how the story was placed.
A proposed rule is scored before it is written: a query picks the stories it would move,
from the choice's saved candidates (`considered`, with each candidate's category, county
and the rule that dropped it), and their verdicts say how many wrong and right it moves.

**What to be careful of.**
- The reviewers judge from the passage and memory; their distances are estimates, and no
  story was judged by both a reviewer and a hand check, so their agreement is not
  measured. They were stricter at a circle's edge than the hand checks.
- Naming the known pitfalls in the brief makes them easier to see and may have made them
  more often found.
- Doubtful is a judgement; the count of wrong is the firmer figure.
- The verdicts belong to these versions. After a change, the stories it moves keep no
  verdict: those still published at a new place must be judged again.

The batches, verdicts and scripts are kept in `tmp/census-19dec/` (not committed): the
dump (`census_dump.rb`), the summary (`census_sum.rb`) and the rule scoring
(`census_rules.rb`), with `all.tsv` holding every verdict.

### The three rules made (choose-v10, pin-v4, 19 December)

- A town elsewhere is not chosen when towns of the name lie in two counties, nor for a river,
  lake, hill, island or coast. A valley was in the list at first, and the rolled-back run took
  four right stories off the map with it (Glencullen Village, Tallaght, Ballymore Eustace
  twice): the model had called those villages valleys. It was taken out.
- A townland in the book's counties is not chosen when the name is a town outside them, but
  only when the book gives no larger place: after the near rule it took off one right
  Newtown and one wrong one, as the census, which scored it only without a larger place,
  had not counted.
- A street Logainm marks as approximate is pinned in a city's circle (4.3 km, approximate).

The rolled-back run of steps 6-8, scored against the verdicts, then matched what was
applied: 35 stories left the map, 30 wrong (Aughrim 11, Whitehall 5, Ballymore 5, the
Shannon 4, Baldoyle, Tara, Clonmel, Cavan, Carrick, Castletown) and 5 right (Cashel twice,
Dromore, Ballyreagh, Ballinamore). 48 stayed on the map in a city's circle: College Green
(40) right but coarser, Dolphin's Barn and Oxmantown Green now right, Brazeel (4) still
wrong. None came newly on the map; 17 unpublished stories changed.

| Published | Stories | Right | Wrong | Doubtful |
|---|---|---|---|---|
| Before (choose-v9, pin-v3) | 1,738 | 89.4% | 6.6% | 3.9% |
| After (choose-v10, pin-v4) | 1,703 | 91.1% | 4.8% | 3.9% |

The 82 wrong left: 25 at a larger place whose circle misses them (Tallaght's book most), 12
at the wrong landmark, 11 at a namesake in the book's area, 9 from D'Alton's lost headings,
7 at a town elsewhere (the Shannon 3, Kells, Killeigh, Finglas, Old Kilcullen), 5 on modern
estate streets, 4 abroad, 8 other (Brazeel 4). The verdicts carried forward are in
`tmp/census-19dec/all_v10.tsv`. College Green's stories could have their point back from
OpenStreetMap by the street's own name, a FindLandmark change not yet made.

## Four reviews, and six changes (lookup-v11, choose-v13, pin-v5, landmark-v7, 19 December)

Four reviewers (Claude Fable 5.2, one question each) read the code and the census's verdicts:
how the stories are read (extraction), how a place is chosen, how precisely it is pinned, and
how far the census can be trusted. Their reports and scripts are in `tmp/fable-review/` (not
committed). Every finding acted on was run again here, rolled back, before it was made; the
counts below are those reruns.

**The measure.** The census's verdicts are now kept in `db/verdicts.tsv`, each with the mark it
judged (place, precision, landmark, radius), the judge and the date (README). A change is
scored by running it inside a transaction that is rolled back and comparing each story's
mark before and after with its verdict (`tmp/verdicts/rollback.rb`). Seeded from the census
carried to choose-v10: 1,703 published, 91.1% right, 4.8% wrong; by distinct name and mark,
80.8% of 639.

**The six changes, in order, each applied before the next was measured.**

1. *A larger place is the story's town only when the book's words for where, or the quote,
   name it* (choose-v11; reviews 1 and 2 found it apart). A town taken from a heading or the
   book's title is not where a story in its hills happened: Mount Venus and Mount Pelier are
   5 km from Tallaght. 78 left the map: 27 wrong, 17 doubtful, 1 unknown and 33 right (Old
   Bawn 3, Donnybrook 7, Glendalough 5, Tara 4). Three of the right are the book's own old
   spellings of the town ("Donnybrooke", "Donabrook"), which a respelling in LookUpPlace
   could find under their own name; not made.
2. *The larger place read better* (choose-v12, lookup-v11). A larger place that holds every
   candidate is no longer overridden by the book's counties; the story's own name is taken
   out of the larger place's words ("Clondalkin parish"); "the parish of Lucan" is asked as
   Lucan. 12 came on the map, all judged right (St Patrick's Cathedral twice, Thomond Bridge
   twice, Puck's Castle, Spike Island, Leperstown at Tully); Kells moved from Kilkenny to
   Meath, now right; Clondalkin twice from the townland to the town, still right; 3 wrong
   left (St Catherine's by Lucan, put at the city's parish).
3. *The only one of its kind, guarded* (landmark-v7; reviews 1 and 3). Not taken when the pin
   is the larger place, when only OpenStreetMap records it, or when the book's words put the
   story near it ("past the chapel"); a burial ground or memorial is no church by its name.
   13 dots went back to their circles: 8 wrong or doubtful now right in the circle (Glasmore
   Abbey for Swords, Armagh's cemetery for its cathedral, Corr Bridge for Howth's), the
   Circular Road turnpike doubtful, Benburb still right. Kells church gained a dot (3, right):
   without a memorial node named "Kells Presbyterian Church" its old records are one site.
4. *Honest circles* (pin-v5; review 3). Logainm's approximate points are mostly the nearest
   crossing of the kilometre grid (635 of 818 "grid" points, against 11 of 7,917 surveyed;
   Tallaght is ITM 708000, 727000), so they add 700 m, not 300; a street's circle is 300 m
   (24 of 37 measured streets run past 150 m), a townland's 1,000 m (a third of a townland's
   own monuments lie past 700 m; Mellifont Abbey is 908 m out). A street, townland, site or
   field whose point Logainm extrapolated, a stand-in shared with others, gets its city's
   circle, else a parish's (Cullenswood, Portobello and Milltown share one point). 686
   published circles grew by 400 m and none left the map; 9 "only church" dots became
   circles in the wider look (all right, still right); Portobello Bridge and the Cabbage
   Garden, wrong only for their circles, are right; St Stephen's Green, Townsend Street and
   Donnybrook Castle are right in 300 m.
5. *The story page says what is true* (no step changed). The note under the map says when the
   story is at the larger place because Logainm lacks the book's name (40), when the book
   speaks of a church but several or none are recorded (98), when a point is a
   stand-in (64), and that an only-one dot is "the only church recorded here", without a
   nearby record's name the book never gives (27). "It puts the story in X" is said only
   when the passage says X; otherwise the heading (74) or the book's title (258) does.
6. *The river guard reads the book's words* (choose-v13; review 1). A town elsewhere is not
   chosen when the name holds river, lough, hill or island, has one beside it in the
   passage, or is one word always written "the Shannon"; not the model's kind of place,
   which had missed the Shannon where it said "other". Only for candidates by the story's
   own name: "the Rotunda" says nothing of its larger place. 2 left, both wrong (the
   Shannon); "hill of Bray" is a hill named after the town, so "kind of X" is not read.

**Judged again.** The 101 published stories whose mark changed, or that were new, were judged
by two fresh reviewers, blind (the brief in `Verdicts::BRIEF`; files in `tmp/verdicts/`).
None of the 30 right before turned wrong; 15 wrong or doubtful became right; all 12 new were
right. Two moved by the second judge alone: Dublin Bay (doubtful to wrong, the wrecks 5 km
from the circle) and Athgoe (doubtful to right).

| Published | Stories | Right | Wrong | Doubtful | By name |
|---|---|---|---|---|---|
| Census (choose-v9, pin-v3) | 1,738 | 89.4% | 6.6% | 3.9% | |
| Three rules (choose-v10, pin-v4) | 1,703 | 91.1% | 4.8% | 3.9% | 80.8% |
| Six changes (choose-v13, pin-v5, landmark-v7) | 1,632 | 94.7% | 2.6% | 2.6% | 86.9% |

The 42 wrong left: 7 a namesake in the book's area, 6 the wrong landmark, 6 a modern estate
street (Brazeel 4), 5 from running heads (D'Alton's), 5 a larger place whose circle misses,
4 a town elsewhere, 4 abroad, 4 other, 1 a county as a town. The 43 doubtful are mostly a
spot at a circle's edge or a book that hedges.

**What to be careful of.**
- The rules were found on the same verdicts that score them; the 101 re-judged are the only
  fresh judgements. The other 1,531 are the census's, carried because their marks have not
  moved.
- Recall is not measured: review 4 estimates about 860 unplaced stories a person could place.
- 198 verdicts are the hand-judged ones of the spot checks (judge "hand"), which review 4
  found kinder than the reviewers'; they have not been judged again.
- Not made: names found only in a heading (8 right lost for 5 wrong), an estate-street word
  list (4 stories), matching dedications across a county (4 cases), a restructured
  ChoosePlace (the same choices, no shorter). The model's kind of place still decides the
  unit chosen ("townland" over the town); reading it from the book's words moves 55 and
  loses 4 right, and is not decided.

## The rest read, Meath built up, and a held-out test (scan-v3, rules unchanged, 19–20 December)

**What was read.** With the rules frozen at lookup-v11, choose-v13, pin-v5 and landmark-v7, the
rest of the cleared books were read (2,845 calls, $10.17), then 21 more books for Meath and
Witherow's *The Boyne and Aghrim* (1,840 calls, $10.09, against an estimate of $6.20 to
$9.40: these books' answers ran longer). Four workers ran at once; DeepInfra's calls slowed
from a few seconds to 25 to 40 as they went. One passage (Cogan vol. 3, #388) runs past the
model's 32,000 tokens each time and stays unread.

**The Meath books.** The Meath search's guard (the county's name must come with Ireland or
"County Meath") hid Cogan's *Diocese of Meath*, whose only subject is "Catholic Church.
Diocese of Meath"; dropping the guard finds 47 more records, but the rest are the Meath
Hospital, bishops' sermons and American lawsuits. Petrie on Tara, Conwell on Loughcrew and
D'Alton's *Drogheda* were found by hand; 12 short Meath articles were ones RankBooks had
turned away as under 40 KB. Most fail the gate on noise in prose that reads clean (Latin
and old spellings in Cogan's documents, Irish in Gaelic type in Petrie), and are read with
the judgement written in `config/books.yml`. Witherow's scan breaks words with ¬ (761), which
LoadScan now mends as a hyphen (scan-v3); it then passes. Thompson's *Statistical Survey*
(1802) reads every long s as f (30% unknown words) and stays unread.

| On the map | 19 December | 20 December |
|---|---|---|
| Published, all books | 1,632 | 4,984 |
| In County Meath | — | 1,507, at 173 places |
| Louth / Westmeath / Offaly | 91 / 48 / 26 | 380 / 307 / 148 |

Cogan's three volumes give 965 of Meath's stories, and most of Westmeath's and Offaly's: his
diocese takes in both. *Temair Breg* places 11 of 144: 33 of its stories name "Temair", which
Logainm does not have (it has Teamhair, Tara); 3 name "New Grange" (Logainm: Newgrange).

**The held-out test.** 434 published stories, judged blind by eight fresh reviewers by
`Verdicts::BRIEF`, shuffled together so none could tell which was which (seed 20261220; files
in `tmp/verdicts/heldout/`): 200 never-judged stories at random, 50 more from Cogan, and the
184 hand-judged stories still current.

| Judged blind | Stories | Right | Wrong | Doubtful |
|---|---|---|---|---|
| New, at random | 200 | 91.0% | 4.0% | 5.0% |
| Cogan (97 at random, 50 more) | 147 | 91.2% | 3.4% | 5.4% |
| Hand-judged before | 184 | 92.9% | 2.2% | 4.9% |

91.0% of 200 is 86% to 94% at 95% confidence. On the 184 the blind reviewers agreed with the
hand verdicts 171 times; all 13 differences are stricter (9 right to doubtful, 3 right to
wrong, 1 doubtful to wrong), and the blind verdicts now stand for all 434. All verdicts
together, the tuned and the held-out: 1,882 judged, 93.6% right, 2.9% wrong, 3.5% doubtful.

The 9 wrong and 14 doubtful among the 247 new stories:
- "Meath" in Cogan is often the diocese: Churchtown and Mayne, parishes in Westmeath, were
  put at namesakes in County Meath (2 wrong).
- "The church" for a Catholic chapel built in the 1700s or later takes the medieval church
  the Sites and Monuments Record holds: Navan twice, Castlepollard (3 doubtful).
- The model's kind of place chose a townland: Witherow's siege of Limerick at a townland
  named Limerick in Wexford (1 wrong).
- Namesakes and plain words: "the Castle" (Dublin Castle) at Castle in Westmeath, St.
  Thomas's church in Taney at the city parish, Kilbride by Blessington at Kilbride in County
  Dublin, Roosk near Dunboyne at a Roosk in Offaly (4 wrong).
- A landmark by its OpenStreetMap name: "New Custom House" at a building of that name in
  Dublin Port (1 wrong). A larger place whose circle misses: Rathaldron, outside Navan's
  circle (1 wrong).
- The other 11 doubtful: spots at a circle's edge (Greystones harbour, Oldbridge weir,
  Leixlip, Clonmacnoise), a whole barony at its town, a county read as its town, an
  unknown site (Rathbreasil) at its nearest town.

**What to be careful of.**
- One reviewer judged each story; the hand verdicts show reviewers are stricter than the
  hand. The 94.7% of 19 December was on stories the rules were tuned on; for books the rules
  have not seen, 91% is the figure.
- Recall is not measured: of 11,026 stories, 5,931 are placed.
- Not made yet: Temair and New Grange as respellings; "Meath" as the diocese in books about
  it; and the model's kind of place, still deciding the unit chosen.

## Old spellings, Meath as the diocese, and a town's own chapel (lookup-v12, choose-v14, landmark-v8 and v9, 20 December)

Three causes the held-out test found, each scored by a rolled-back run against the verdicts
before it was made (`tmp/verdicts/rollback.rb`), then applied to all 11,026 stories.

**Old spellings.** Logainm holds today's names only, in English and Irish. The books write
Tara's Old Irish name, Temair or Temur (Logainm's Irish is Teamhair), New Grange (Newgrange),
and Meath's old English spellings: Skryne (Skreen), Colpe (Colp), Monasterboyce
(Monasterboice), Kilskyre (Kilskeer). When the book's names find nothing, LookUpPlace now also
tries each old spelling of a sound changed at one place (y for i and i for y, -y as -ey, ie as
ee, ou as o, -yne as -een, a last e dropped), two words often written as one (New, Old, Black,
White, Green, Kings or Mount before a name), and a short list of Old Irish names as Logainm
writes the Irish (Temair and Temur, Teamhair; Tailltiu and Taillten, Tailtin; Sliabh na
Caillighe, Sliabh na Caillí). Only names the book contains are respelt. Rolled back over the
3,243 stories Logainm found nothing for, or only their larger place: 145 placed, 7 moved, 1
unplaced, no judged story lost, and Donnybrooke (Donnybrook) back on the map. *Temair Breg*
now places 48 of its 144 stories (11 before), Petrie's *Tara Hill* 64 of 183.

**Meath as the diocese.** In Cogan's and Healy's books "Meath" is often the diocese, which
takes in Westmeath and part of Offaly, and as the county it put Mayne and Churchtown, parishes
in Westmeath, at namesakes in Meath. Read simply as the three counties, every Tara story went
ambiguous (Logainm has a townland called Tara in Offaly) and 4 judged right were lost; that was
dropped. Kept: a diocese is made of parishes, so of the candidates in its counties, those in a
county with a parish of the name, else those in County Meath (choose-v14). Counting a town as
well as a parish sent Parsonstown, "the townlands of Parsonstown and Footstown", to Birr,
whose old name it was; parishes only. Rolled back: 4 stories; Mayne to its Westmeath parish
(3, one judged wrong), Churchtown, a parish in both, unplaced (judged wrong).

**A town's own chapel.** "The chapel of Navan", "the new chapel of Kells": mostly the
Catholic chapel built after the Penal Laws, not the medieval church the Sites and Monuments
Record holds. Guarding every "chapel" lost 3 judged right (St. Catherine's chapel at
Fieldstown, an antiquarian's "small chapel" on Bray Head), so only the place's own chapel, or
one called new, present, late, parochial, parish, Catholic or college, is guarded, and only
against taking the one church recorded there (landmark-v8). Rolled back: 42 moved from that
church to their town's circle, the 3 judged doubtful among them, none judged right.

**Tried and not made.** A candidate that is itself a modern area no longer counting as inside
the book's larger place: the Monasterboice electoral division lies in the municipal district
of Drogheda, its point 3.8 km from the ruins, and the within rule keeps it for "near
Drogheda". Rolled back, it unplaced 12 (2 judged right, St. Mary's in Drogheda and Dillon
Lodge) and moved Kilskyre's stories from a point 360 m from the village to the parish's, 3.8
km away.

| On the map | Before | After |
|---|---|---|
| Placed, of 11,026 | 5,931 | 6,102 |
| Published | 4,984 | 5,127 |
| In County Meath | 1,507, at 173 places | 1,615, at 179 places |
| Westmeath / Louth / Offaly | 307 / 380 / 148 | 337 / 384 / 153 |

The run matched the rolled-back runs exactly: 145 arrived, 52 moved, 2 unplaced.

**Judged blind.** The 197 that arrived or moved, shuffled into four batches for four fresh
reviewers by `Verdicts::BRIEF`, told nothing of the change (seed 20261221; files in
`tmp/verdicts/v12/`):

| Judged blind | Stories | Right | Wrong | Doubtful | Unknown |
|---|---|---|---|---|---|
| Arrived | 145 | 135 | 1 | 8 | 1 |
| Moved | 52 | 50 | 2 | 0 | 0 |
| All | 197 | 185 (93.9%) | 3 | 8 | 1 |

Of the 6 judged before, the three chapels (doubtful) and Mayne (wrong) are now right, and
Kilskyre and Donnybrook stay right. The 12 not right:
- Monasterboyce at the Monasterboice electoral division, whose 3 km circle misses the ruins
  (2 wrong; at Drogheda before, 8 km away).
- Tara for a story that only names it: the battle of Cúl Dreimne, in Sligo, under Diarmait of
  Tara (1 wrong); the Paschal fire at Slane "in full view of Temair", the druid's death at
  Ferta Fer Féic by Slane, an ambush on the road to Temur (3 doubtful); "kings of Temair", a
  title (1 unknown).
- A later chapel the book's words name by its town: "the new chapel of Kilskyre" and "the old
  chapel of Kilskyre" at Kilskyre Church (ruins), taken by name, which the guard does not
  cover (2 doubtful).
- Fore at the Meath barony of Fore, the abbey in Westmeath at its edge; Diamor's church at
  Kilskyre; a confirmation perhaps held at Drumraney, 5 km off (3 doubtful).

**The front page.** It took 92 seconds. `includes`, joined to the books by the published
scope, became one query joining seven tables and all their columns, Logainm's whole record of
each place among them, once per story: 34 s in the database, the rest making the records.
Loaded table by table (`preload`), only the columns the map shows: 1.4 s, with the same
marks for the same 5,103 stories (compared in one snapshot). The place, book and story pages
load their stories the same way: 0.1 to 0.2 s.

**Then (landmark-v9).** A town's later chapel is no longer named by a ruin or old record
named only by the town: "the new chapel of Kilskyre" is not Kilskyre Church (ruins). A church
in use may be the chapel, so it still counts (Ringsend Church, for "St. Patrick's Roman
Catholic Chapel, Ringsend", judged right; a first version on every such record lost it, and
one on SMR records only missed Kilskyre, whose name is OpenStreetMap's). Rolled back and run:
the two Kilskyre chapels moved to the town's circle, both judged right blind.

Tara named in passing was measured and left: of the five, two are titles ("kings of Temair",
"the house of Temur") and one a direction ("to Temur"). Across the published stories, words
of direction are where the story happened 38 times of 41 judged ("to Ringsend", "to
Luttrelstown"), and only 5 are a title, 2 of them judged right ("the people of Navan"): no
rule the measurement supports. The model put these stories at the place they only name.

All verdicts on current marks: 2,073 judged, 93.9% right, 2.7% wrong, 3.3% doubtful.

**What to be careful of.**
- The 199 are the stories the fixes touched, not a sample: 94% of them is not the pipeline's
  accuracy on books it has not seen (91%, the held-out test).
- One reviewer judged each story.
- Not made: the electoral division kept by the within rule; the model's kind of place, still
  deciding the unit; a story the model put at a place it only names.

## 2,000 published stories at random, judged blind (rules unchanged, 20 December)

**How.** 2,000 of the 5,127 published stories, drawn at random (seed 20261222; files in
`tmp/verdicts/sample2000/`, `build.rb` and `score.rb`), in 40 batches of 50, each judged by
a fresh reviewer by `Verdicts::BRIEF` alone. 1,200 had never been judged; 800 had, and were
judged again without the reviewer being told. Every story on the map was as likely to be
drawn, so this is the map as a reader meets it.

| Judged blind | Stories | Right | Wrong | Doubtful | Index or unknown |
|---|---|---|---|---|---|
| All | 2,000 | 92.6% (91.4–93.7) | 3.0% | 4.2% | 4 |
| Never judged | 1,200 | 92.1% | 3.3% | 4.2% | 4 |
| Judged before | 800 | 93.5% | 2.4% | 4.1% | 0 |

The interval is 95% (Wilson). On the 800 the two reviewers agreed 773 times (96.6%); the 27
differences go both ways (11 doubtful to right, 10 right to doubtful, 4 wrong to doubtful, 1
doubtful to wrong, 1 index to right), and none turns right to wrong or wrong to right: the
soft line is doubtful. The 800 keep their earlier verdicts; the 1,200 are kept in
`db/verdicts.tsv`. All verdicts on current marks: 3,273 of 5,127 judged, 93.2% right, 2.9%
wrong, 3.6% doubtful.

| By mark | Stories | Right | Wrong | Doubtful |
|---|---|---|---|---|
| A town or village | 1,067 | 96.6% | 0.8% | 2.3% |
| A city | 149 | 96.0% | 1.3% | 2.7% |
| A site (a house, a church) in Logainm | 50 | 94.0% | 4.0% | 2.0% |
| A feature (a hill, a valley) | 27 | 92.6% | 0 | 7.4% |
| A townland | 176 | 91.5% | 5.7% | 2.8% |
| A landmark's point (SMR, OpenStreetMap) | 185 | 87.0% | 7.0% | 5.9% |
| A parish or electoral division | 249 | 85.5% | 5.6% | 8.4% |
| A street | 91 | 79.1% | 9.9% | 11.0% |
| A barony | 6 | 0 | 0 | 5 of 6 |

Towns, villages and cities are 61% of the map and 96 to 97% right; the finer marks are worse.
By county of the place: Meath 95.0% of 635, Louth 95.7% of 141, Westmeath 96.1% of 128,
Dublin 92.5% of 749, Offaly 80.6% of 67. The worst books are Dublin's: the 1825 and 1821
guides (74% of 35, 84% of 45) and *The Police Magistrate* (83% of 59).

The 59 wrong:
- **Dublin's streets at a namesake in another town** (9). Logainm writes the city's streets
  with their part, Dominick Street Lower and Upper; plain "Dominick Street" in County Dublin is
  Dún Laoghaire's, and the only plain "Abbey Street" is Howth's. So the book's "Abbey-street"
  went to Howth (3), North Strand to Skerries (2), Dominick Street to Dún Laoghaire, New Row to
  Chapelizod, The Mills, Santry Court. On the whole map: 11 stories at those streets.
- **A landmark by the wrong record of its name** (12, 11 of them in Dublin): OpenStreetMap's
  "Christ Church" at Sandymount for the cathedral, "The Haven" for Dublin harbour, the Salmon
  Pool weir for the anchorage, St. Begnet's on the mainland for the ruin on Dalkey Island, and
  buildings of a name later than the story (St. Andrew's at Westland Row, St. Paul's on Arran
  Quay, the Royal Irish Academy in Dawson Street in 1791). Landmarks whose place is only a
  county: 131 on the map in County Dublin; in the sample 61 (59 in Dublin), 82% right.
- **A namesake in the book's area** (12): St. Catherine's (the priory by Leixlip) at the city
  parish (3), Richmond Bridge at the Richmond townland (2), Moydrum, Newtown, Glassmore,
  Killagh, Kilcullen, Trinity Hall, "the Castle" (Dublin Castle) at Castle in Westmeath.
- **A town in another county** (8): Balliver (Ballivor) at a townland in Offaly, Cavan at a
  townland in Longford, Charleville (by Tullamore) in Cork, Finglas, Killeigh (Killeek by
  Swords), Moylough (Moylagh by Oldcastle), Strokestown, Castle Durrow.
- **Abroad** (7): Gibraltar at a townland in Dublin (5; 9 on the map, all from *The Police
  Magistrate*), Charleville-Mézières, Richmond in Surrey.
- The circle misses (4): Monasterboice's electoral division (2), Dunbrody, Usney (Uisneach).
  And 7 others: Louth the county at its village, Ferns the diocese, Tara for the battle of Cúl
  Dreimne, Brazeel at the city's point (2), Donnycarney by its heading, Clonabreny (by
  Crossakeel) at Russagh parish in Westmeath.

The 84 doubtful are mostly a spot at a circle's edge: Clonmacnoise at its civil parish's
point, about 3 km from the monastery (10; 21 on the map), Oldbridge's ford and camp 1.3 km from
the townland's point (4; 22 on the map), Fore at Meath's barony of Fore with the abbey in
Westmeath (5; all 6 barony marks in the sample are Fore), a long road at a 300 m street circle
(Rock Road, Donnybrook Road), a story at the place it only names (the Boyne campaign at Dublin
and Slane).

**What to be careful of.**
- One reviewer judged each story; on the 800 judged twice they agreed 97% of the time, so a
  single verdict is good to about that. Doubtful is the uncertain line.
- The sample is of published stories: recall is not measured (6,102 of 11,026 placed).
- The worst units by measurement are streets (79%), parishes (85.5%) and landmarks (87%).
  Not made: a city's street over a town's of the same name, the circle of Clonmacnoise and
  Oldbridge, Gibraltar.

## Streets (choose-v15, pin-v6, landmark-v10, 20 December)

The street rules were reviewed by a stronger model (Claude Fable 5.2), read-only, its options
scored by rolled-back runs; its report is `tmp/verdicts/streets/REPORT.md`. Of the 220
published stories pinned as a street, those Logainm puts in a city were 130 right, 11 doubtful
and 5 wrong of 146 judged; those it does not, 3 right, 4 doubtful and 9 wrong of 16.

**Why.** Logainm's search is exact, and it writes a city's streets with their part (Dominick
Street Lower and Upper; Abbey Street only as Lower, Middle and Upper; North Strand Road). The
book's plain "Dominick-street" finds Dún Laoghaire's, its "Abbey-street" Howth's, its "North
Strand" Skerries', and "Dublin", the larger place, holds them all as a county. And a street
whose name is no street's (Santry Court, Crinken, Portrane) is mostly a modern one named after
a house or place near it: at 300 m the circle misses the place.

**What was made.**
- A street's name ("Abbey-street", "Kennedy's Lane") in a city the book's words name ("Dublin",
  not "County Dublin"), whose only street of the name lies outside that city, is the city, in
  its 4 km circle (choose-v15). Choosing none when the name is no street's took Portrane and
  Crinken off the map; they are left to the next rule.
- A street whose name ends in no street word (street, lane, row, road, quay, green, place,
  square and the like, less a side: Mount Street Upper) is pinned as a feature, 1,500 m
  (pin-v6). FindLandmark does not take the only church around it: Saint Nessan's, a street in
  Howth, is not St. Nessan's Church on Ireland's Eye.
- A post box, car park, bike or taxi stand named for its street is a stretch of the street,
  never a building; and a street's name counts only by all its words, a kind's too
  ("Abbey-street" is not a mural called "On the Street", nor "O'Connell Bridge" a record
  named "O'Connell's") (landmark-v10). First tried as never a landmark: 3 stories judged right
  (64 Eccles Street, Sandwith Street, by their bike stands) left the map.
- Not made: asking Logainm for a street's parts (Abbey Street Lower, Middle, Upper), names
  the book does not contain, about 580 lookups for the published stories, 1,600 for all; a 1 km
  circle for roads, which would not hold Donnybrook Road or Stillorgan Road (they run for
  miles; 2 of the 5 roads judged doubtful) and would blur Haddington Road and Jones's Road,
  judged right.

Applied to all 11,026 stories, the run matched the rolled-back runs: 44 moved, 1 arrived
(Kennedy's Lane, at the city), 1 left (St. John the Baptist's Bridge, judged wrong).

| Judged blind (seed 20261223) | Stories | Before | Now |
|---|---|---|---|
| A street's name to the city | 10 | 7 wrong, 3 unjudged | 10 right |
| A street named after a place, 1,500 m | 25 | 7 right, 5 doubtful, 4 wrong, 9 unjudged | 18 right, 2 doubtful, 5 wrong |
| At a landmark still, the pin under it a feature; or a stand as its street | 7 | 1 right, 2 doubtful, 4 unjudged | 5 right, 2 doubtful |
| All | 42 | 8 right, 7 doubtful, 11 wrong, 16 unjudged | 33 right, 4 doubtful, 5 wrong |

No story judged right got worse; 3 more (the bike stands) keep their verdicts, a right one
holding when only its circle grows. The 5 wrong were wrong or unjudged before: St. Nessan's
Church (2), Leinster Lawn (Logainm's street of the name is in Clonskeagh, not Merrion Square),
the battle of Shrewsbury at a street in Ballsbridge, and The Mills. Stories pinned as a street
now: 186, of 139 judged 90.6% right and 2.2% wrong (were 82.1% and 8.6%). All verdicts on
current marks: 3,288 judged, 93.6% right, 2.7% wrong, 3.5% doubtful.

**What to be careful of.**
- 42 stories, the ones the change moved: not a sample. The 2,000-story estimate above is of
  the map before this change.
- A city's 4 km circle is right but coarse for a street; only Logainm's parts of the street
  would make it finer.
- Logainm's own namesakes are still taken where the book gives no city (Leinster Lawn, The
  Mills, New Row).

## More books for Kildare and Wicklow (20 December)

Meath and Wicklow ran out on 17 December, and the 20 Kildare and Wicklow books shortlisted
but not taken on 18 December were mostly Maynooth polemics, saints' lives and tours of all
Ireland. So the search was widened before any of them was lined up.

**What the search missed.** Six books about the two counties are in the Internet Archive and
were never found: *Stories of Wicklow* (1886), *The Earls of Kildare* (1858), *A History of
the Kildare Hunt* (1913), *The Leadbeater Papers: the Annals of Ballitore* (1862), the
*Memoirs of Joseph Holt* (1838) and the *Life* of Dr. Doyle, bishop of Kildare (1862). Their
records have no subjects, or none saying Ireland, so the guard on the county's name and its
towns hid them, as it hid Cogan, Petrie and Conwell for Meath on 19 December; Holt's title
names no place at all.

**What was changed.** `config/targets.yml` only (find-v3 is unchanged): the unguarded terms
for Kildare and Wicklow also take the county's own name, the towns no other country has
(Ballitore, Castledermot, Arklow, Enniskerry), and people and places only they have
(Kilkea, Punchestown, Joseph Holt, Michael Dwyer). Two terms were dropped as noise:
Blessington (Lady Blessington) and Leadbeater (the theosophist); Ballitore finds the papers.

| | Hits | Kept | Newly kept | Of those, about the county (specific, regional) | Shortlisted |
|---|---|---|---|---|---|
| Kildare | 261 → 423 | 92 → 144 | 69 | 21, 5 (42 not) | 25 |
| Wicklow | 126 → 196 | 48 → 68 | 29 | 2, 13 (14 not) | 13 |

Books already held are now turned away as held (12 and 9), so the shortlists are new books.
RankBooks read the 99 new records in 3 calls, about $0.03. Five of the six missed books were
found; Dr. Doyle's *Life* is still turned away, and *Stories of Wicklow* the model judged
not about the county (not checked). The noise (Ontario postcards of a Kildare Road, American
sheet music, *Iva Kildare*, a novel) was all turned away. The copy rule let three more copies
of Holt's *Memoirs* onto Wicklow's 13: their catalogue titles differ ("Irisch", "edited from
his Original Manuscript").

**Lined up.** By the rule of 18 December (very high or high in place yield, and Wicklow's next
two by rank): 7 Kildare and 4 Wicklow books, less *The Weird of "The Silken Thomas"*, a
novel. Of the 10, 7.5 MB, one passed the gate; nine are read despite it, each reason in
`config/books.yml` (Tudor spellings in quoted wills and letters, marks from plates, a running
head "1798", sentences over page breaks, race tables). Google's scans of *The Earls of
Kildare* (17% unknown words) and Holt's second volume (garbled 5.5 per 1,000) were swapped for
Toronto's and the Internet Archive's own.

**A 20-passage sample of each**, 200 passages, $0.92 (GLM 5.2, DeepInfra), none failed:

| Book | Rights | Stories | Pinned | A passage | Published |
|---|---|---|---|---|---|
| *The Earls of Kildare* (1858) | public | 61 | 32 | 1.60 | 31 (Dublin 11, Kildare 7) |
| *A History of the Kildare Hunt* (1913) | internal | 73 | 28 | 1.40 | 0 |
| Holt's *Memoirs* vol. I (1838) | public | 50 | 18 | 0.90 | 17 (Wicklow 8, Wexford 5) |
| *Leadbeater Papers* vol. I (1862) | public | 39 | 16 | 0.80 | 13 (Kildare 12) |
| Wright, *Tours in Ireland* (1823) | public | 36 | 12 | 0.60 | 12 (Wicklow 5, Antrim 5) |
| Kildare journal vol. VIII (1917) | internal | 23 | 9 | 0.45 | 0 |
| Kildare journal vol. VII (1914) | internal | 17 | 7 | 0.35 | 0 |
| *Leadbeater Papers* vol. II | public | 7 | 3 | 0.15 | 3 |
| Hall, *Dublin and Wicklow* (1853) | public | 11 | 3 | 0.15 | 3 |
| Holt's *Memoirs* vol. II | public | 35 | 2 | 0.10 | 2 |
| All | | 352 | 130 | 0.65 | 81 |

- **The wider search found the best two.** Neither was found before: *The Earls of Kildare*
  places more a passage than any Kildare book read so far, the *Kildare Hunt* as many as
  *Clongowes Wood* (1.41). The Hunt waits on W. B. Boulton's death year (the Earl of Mayo
  died in 1927).
- **Wicklow still runs out.** 16 of the 81 published are in Wicklow: Holt's first volume and
  Wright's tours. Holt's second volume is mostly in New South Wales (24 of its 35 stories'
  places not in Logainm); Hall's hand-book tells few stories (11), and most of its places,
  the Dargle, the Sugar Loaf, Phoul-a-Phooka, are not found.
- **The journals place few**: wills, members' lists and inquisitions; they are
  internal_research in any case.
- **Lost**, mostly names Logainm does not give (not_found, 98 of the 222 not pinned: the
  Hunt's meets and coverts, Dunstown, Giltown, Nine Tree Hill; New South Wales), then no
  place named (32) and places outside the book's counties (30). Not looked into.

**Read in full**, by the rule of 19 December (public, 0.6 or more a passage): the 577
passages left of *The Earls of Kildare*, Holt's first volume, the *Leadbeater Papers* vol. I
and Wright's *Tours*, $3.35 against $1.97 to $2.94 priced (*The Earls* tells more stories a
passage, and so writes more). For an hour openrouter.ai could not be reached (170 passages
failed, none paid for), and the daily budget ($10) then stopped the run; the failed passages
were read again with the budget at $12.

| Book | Passages | Stories | Pinned | A passage | Published |
|---|---|---|---|---|---|
| *The Earls of Kildare* | 123 | 377 | 185 | 1.50 | 184 (Kildare 52, Dublin 49, Louth 13; 31 at a landmark) |
| *Leadbeater Papers* vol. I | 213 | 421 | 213 | 1.00 | 178 (Kildare 141) |
| Holt's *Memoirs* vol. I | 128 | 266 | 97 | 0.76 | 90 (Wicklow 41, Wexford 26) |
| Wright, *Tours in Ireland* | 193 | 278 | 111 | 0.58 | 108 (Antrim 51, Wicklow 36) |
| All | 657 | 1,342 | 606 | 0.92 | 560 |

The map went from 5,208 published to 5,695; Kildare from 70 at the start of the day to 268,
Wicklow from 122 to 206. The samples' rates held: 1.60 to 1.50, 0.80 to 1.00, 0.90 to 0.76,
0.60 to 0.58. None of the 487 new stories is judged yet.

**Judged blind**: all 568 published from the ten books (12 fresh reviewers, the brief of
`Verdicts::BRIEF`, seed 20261224): **86.8% right** (83.8% to 89.3%), 3.9% wrong (22), 6.5%
doubtful (37), 16 index, below the map's 92.6%.

| | Stories | Right | Wrong | Doubtful | Index |
|---|---|---|---|---|---|
| *The Earls of Kildare* | 184 | 90.8% | 4 | 13 | 0 |
| *Leadbeater Papers* vol. I | 178 | 86.5% | 3 | 5 | 16 |
| Wright, *Tours in Ireland* | 108 | 85.2% | 3 | 13 | 0 |
| Holt's *Memoirs* vol. I | 90 | 82.2% | 10 | 6 | 0 |
| By the county of the place: Kildare | 198 | 89.4% | 1 | 7 | 13 |
| Wicklow | 84 | 83.3% | 7 | 6 | 1 |
| Antrim | 55 | 76.4% | 3 | 10 | 0 |

- **Contents lines** (16 index, 9 of them at Ballitore): *Leadbeater*'s chapters open with a
  run of short heads between dashes ("A rejoicing household. — Mysterious disappearances —
  Free quarters"), and each place in them was read as a story. `Passage#index?` counts page
  references, and caught none of them.
- **Holt's Wicklow and Wexford** (10 of the 22 wrong): townland namesakes in the book's two
  counties (White Rock, Ballydaniel, Newpark, Ballyrahin; Arklow at a Wexford townland;
  Hacketstown, in Carlow, at a Wicklow parish), an ambush on the road to Carnew put at
  Carnew (2), and Montpelier Hill, the Hellfire Club's, at a Dublin street (2).
- **Elsewhere** (12): the castle of Belfast that burned in 1708 at the castle on Cave Hill,
  built in 1870 (3); Sydney Cove at a Wicklow street called The Cove (2); Crookstown, by
  Ballitore, at the one in Cork (2); the Giant's Causeway and Cairn Castle at Kerry
  namesakes, Kerry being one of Wright's counties (2); Christ's Church, Prospect and
  Carrickbradagh outside their circles.
- **Doubtful**: Dunluce Castle at the edge of its parish's circle (8), and a country, not its
  town ("into Galway", Clanricarde's; "into Armagh"; the road from Naas).

**Contents as an index (lookup-v13)**: `Passage#index?` also counts the dashes between a
chapter's heads, and a passage with more than 10 a 1,000 characters is a list whose names are
not looked up. Over all 13,365 prose passages, 72 stories were read from passages over that
line: 17 judged index, 1 wrong, and no other verdict. The prose with most dashes stays under it
(Archdall's *Monasticon* in Butler's *Trim*, 9.2). Steps 5–8 run again on every story, from the
names Logainm had already answered: 19 left the map (the 17 index, Crookstown, and Trim from
the contents of Cogan's *Diocese of Meath*), none moved or arrived. The ten books are now 89.5%
right of 551 published (86.6% to 91.8%); *Leadbeater* vol. I 95.7% of 161.

**Holt's namesakes (choose-v16)**: of Holt's 10 wrong, four rules were measured over every
published story before any was made. A larger place keeping a townland over a town elsewhere
(Arklow, the model's "Wexford") would also undo 56 judged right (Grange, Durrow, Blackrock); a
street for a name that is no street's (Sydney Cove at The Cove) 43 right to 11 wrong (Thomas
Court, Crow Street); a street where the book says hill (Montpelier Hill) 4 right to 2 wrong
(Cork Hill). Only one holds: when the book gives no larger place and its counties hold only a
parish of the name, and the name is a town outside them, none is chosen, as for townlands
(Baldoyle). Hacketstown is a parish in Wicklow and a town in Carlow; Finglas a parish in Offaly.
Steps 6–8 run again: 3 left the map (Hacketstown and Finglas, judged wrong, and Roscrea), none
moved. A parish with a townland of the name stays a place: Kilberry, 6 judged right. The rest
of Holt's wrong need a reader: a spelling (Ballyrahin for Ballyraheen), a house (White Rock), a
road to a town (Carnew), a distance from Wexford the model did not give as the larger place
(Newpark).

**Register lines (lookup-v14)**: Skreen's page showed seven stories, five of them lines of a
bishop's visitation book in Cogan's *Diocese of Meath* ("13. Skreen, none."; "Nov. 1. Skreene
(Rev. Christopher Byrne), 6. — On the example of the saints."), each read as a story; one
passage gave 53. The blind brief asks where a story happened, not whether it is one, so they
were judged right. A quote of that shape, a day, a parish and a count, is now a line of a
register, not looked up (`Story#register_line?`). Over every published story it matched 281,
all in Cogan vols. II and III, none in another book. Marking whole passages dense with such
lines instead would have taken 573, with letters and a priest's life among them. Steps 5–8 run
again: the 281 left (151 judged right, 3 doubtful, 127 unjudged), none moved. A line whose quote
drops the day stays ("Skreene (Rev. Christopher Byrne), 17. — Sermon: On prayer."). Skreen keeps
three: the Ostmen's battles, the commissioners of 1781, and that sermon.

**Three more read in full (21 December)**: the public books the sample had left, read after
the daily budget reset, $1.32 (estimate $1.23 to $1.85), every passage read, none failed.

| Book | Passages | Stories | Placed | Published | A passage | Cost |
|---|---|---|---|---|---|---|
| *Leadbeater Papers* vol. II | 162 | 68 | 25 | 25 | 0.15 | $0.27 |
| Hall, *Dublin and Wicklow* | 110 | 95 | 43 | 42 | 0.38 | $0.37 |
| Holt's *Memoirs* vol. II | 149 | 239 | 17 | 16 | 0.11 | $0.67 |

Published 5,392 to 5,467: Kildare 270, Wicklow 224. Wikidata answered 429 and 502 to 8 of
Hall's places; they are left to retry.

**Judged blind**: all 75 (3 fresh reviewers, seed 20261228): **85.3% right** (75.6% to 91.6%),
8 wrong, 3 doubtful. Hall 37 of 39 right, *Leadbeater* vol. II 20 of 22, Holt vol. II 7 of 14.
Holt's second volume is mostly New South Wales, and its places there went to namesakes in the
book's two counties: Castle Hill at a hill in Wicklow (2), Parramatta by its old name Rose Hill
at a Wicklow street (2), Mount George on Norfolk Island at a Wexford street, Gibraltar at a
Wicklow townland, Bunker's Hill at County Wexford; and Sydney Cove at The Cove (2), judged
before. The book's counties are Holt's, not the volume's. Elsewhere: College Park, Trinity's,
at an estate in Kildare (*Leadbeater*), wrong.

**Holt vol. II abroad, measured, then dropped**: two ways were tried before any change. The
volume with no counties, in a rolled-back run of steps 5–8: the 9 wrong leave, but so do the
2 right at Ballyhack, and 11 arrive, 9 of them at Eagle Island, the Falklands island Holt was
wrecked on, put at Sligo's: the book's counties were guarding against more namesakes than they
caused. A larger place Logainm answers nothing to (New South Wales, Norfolk Island): 762
published, 557 judged right, since Logainm has no "County Dublin", "Co. Louth", dioceses or most
baronies by those words; only New South Wales, Norfolk Island and London are abroad. Neither is
made. The volume itself is dropped instead (21 December): it is set abroad, and 9 of its 16
published were wrong. Its 177 passages and 239 stories are deleted, with the 7 right (Ballyhack,
Glendalough, the Pigeon House); its entry in `config/books.yml` is a note, so it is not lined up
again. 90 books, 5,451 published, Wicklow 215.

All verdicts on current marks: 3,741 judged of 5,451 published, 92.9% right (92.0% to 93.7%),
2.9% wrong, 4.1% doubtful, none index. Of the 260 wrong or doubtful, the most wrong are
namesakes in the book's area (25), wrong landmarks (20), towns elsewhere (13), a larger place
missed (11) and streets for estates (11); abroad is 10.

Not looked for yet: books of all Ireland with chapters on a county (Brewer's *Beauties of
Ireland*, Cromwell's *Excursions*, Hall's *Ireland*), which no county search finds.

## Older books from the notes of *Irish Historical Studies* (21 December)

Can a journal's footnotes find old books the county searches miss? Only *Irish Historical
Studies*' open-access articles can be read (about 75, all recent; the rest show an extract).
Eleven are on Dublin or the Pale, none on Meath, Kildare or Wicklow. Their notes cite mostly
records: calendars of state papers, the fiants, the *Ancient Records of Dublin*, annual
reports, directories, catalogues. Five works cited are narrative or topographical, on the
Internet Archive or Gutenberg, and were never found by a county search; all five are about
all of Ireland, so their counties are empty, like *Boyne and Aghrim*'s:

| Work | Texts | Passages | Sample stories | Published | Right (judged) |
|---|---|---|---|---|---|
| Gilbert (ed.), *Contemporary History of Affairs in Ireland, 1641–52* (1879) | 4 | 3,583 | 80 | 27 | 18 of 27 |
| Carte, *Life of James, Duke of Ormond* (1851) | 6 | 3,532 | 99 | 25 | 19 of 25 |
| Hogan (ed.), *The Description of Ireland in 1598* (1878) | 1 | 316 | 29 | 5 | 4 of 5 |
| Pückler-Muskau, *Tour in England, Ireland, and France* (1832–33) | 1 | 444 | 17 | 1 | 1 of 1 |
| Fitzpatrick, *Irish Sport and Sportsmen* (1878), internal research | 1 | 183 | 45 | 0 | — |

All 13 texts fail the gate on 17th-century spelling, margins and footnote references, and are
read despite it. A sample of 20 passages each, 260 in all, $0.82: 270 stories, 58 published,
**0.24 a passage**, against 0.74 for the public books read before. Pückler-Muskau's letters
name few places (8 of 17 stories no place at all).

**Judged blind**: all 58 (3 fresh reviewers, seed 20261229): **72.4% right** (59.8% to 82.2%),
13 wrong, 3 doubtful. Dublin 11 of 11 and Louth 9 of 9 right; outside the Pale 22 of 38. Seven
wrong are places abroad at Irish namesakes: Oxford at a townland in Mayo (3, one of them with
"England" as its larger place), the Tower of London at Tower in Cork (2), Cornwall at a
Wexford townland, the treaty of Breda at a townland in Down. Then Galway city at a townland in
Limerick, the battle of Scarrifhollis at Derry, Ballysadare at Sligo's circle, O'Briensbridge
at a Donegal townland, St Patrick's Cathedral at a church in Leitrim, the barony of Muskerry at
a Cork street.

A townland mark is where it fails: in books with counties 305 right and 21 wrong of 337
judged; in the books with none, 4 right, 8 wrong and 1 doubtful. All 7 taken as the only
candidate (Oxford, Cornwall, Breda, Londonderry, Ballinunry) are wrong or doubtful; the right
ones were chosen by type (Carrickfergus, Loughrea, Tralee). None of the 13 is read in full
($17.40 to $26.32 for 5,188 passages).

**A townland in a book about all of Ireland (choose-v17, 24 December)**: a book with counties
never takes a townland outside them (the Pigeonhouse in Offaly); a book with none had no such
guard, so any townland of the name was Ireland's. Two ways it failed: a townland the only
candidate (Oxford, Cornwall, Breda), and a townland chosen over a city by the model's kind of
place (Galway at a townland in Limerick, Limerick at one in Wexford, Youghal in Tipperary). The
rule, where the book gives no larger place: a townland alone is not chosen; where a city or
town of the name is a candidate, a townland is kept only in its county and within 5 km of it,
the town's own. Measured first in rolled-back runs of steps 6–8 over the 14 texts with no
counties, and every story that moved or arrived judged blind (3 fresh reviewers, then 1):

| Version of the rule | Left | Moved or arrived | Judged on them |
|---|---|---|---|
| a townland gives way to anything not a townland | 8 (1 right, Loughrea) | 86 | — |
| ... to any town or village, unless in the town's county | 7 | 70 | 60 right, 7 wrong, 1 doubtful, 2 index |
| ... to a city or town only, unless in its county | 7 | 66 | Dromore 2 wrong: a townland 34 km from the town |
| ... unless within 5 km of it | 7 | 58 | Athlone and the Naul lost, 6 right: townlands of two counties |
| **... unless in its county and within 5 km** | **7** | **65** | **60 right, 2 wrong, 1 doubtful, 2 index** |

The second version also put the Boyne's Oldbridge at a minor feature in Wicklow (4 wrong) and
Killclare at a Leitrim hamlet. The rule made: 7 left (6 wrong, 1 doubtful; Oxford 3,
Cornwall, Breda, Londonderry, Ballinunry), 4 moved (Limerick and Youghal to the city and town,
right; two Galways to the city, one right, one doubtful), 61 arrived (57 right; Athlone's camp
two miles out and Slane's bridge for the ford wrong; two lines of chapter contents the dash
test missed, in Gilbert vol. II and Carte vol. III). The real run matched the rolled-back one
mark for mark, and no book with counties changed. The 13 texts: 66 published, **83.3% right**
(from 72.4%), 6 wrong; *Boyne and Aghrim*: 172 published, 92 right of 98 judged (from 45 of
50). Left wrong in the 13: the Tower of London at Tower in Cork (2), St Patrick's Cathedral at
a church in Leitrim, Bryan's Bridge, Ballysadare at Sligo, Muskerry at a Cork street. Tests
build a book about Kerry, Dublin or Meath where they pin a lone townland.

All verdicts on current marks: 3,855 judged of 5,563 published, 92.8% right (92.0% to 93.6%),
3.0% wrong, 4.0% doubtful. The most wrong: namesakes in the book's area 25, wrong landmarks
22, towns elsewhere 13, abroad 12, streets for estates 12.

## The phone on the road (encounter-v2, 25 December)

What would the phone say on a drive? Four drives were simulated through `Encounter`, a
position every 5 seconds as the app sends them, nothing written: Dublin to Trim by the N3
(45 km), the Boyne from Drogheda to Trim (40 km), Dublin's coast from Ringsend to Bray
(21 km) and Bray to Glendalough (30 km); 124 minutes in all.

Under `encounter-v1` (the nearest mark in reach) the phone told 93 stories, one every 1.2
to 1.7 minutes, speaking 28% to 38% of the time. What was wrong with what it said:

- **Nearest is not best.** It took whatever mark was nearest, so wide circles won: 23 of
  the 93 were "somewhere in the parish (or barony) of…", and only one was a named site.
- **Fragments and misreadings read aloud.** 37% of published quotes start mid-sentence
  ("he educated and fed with his own hands…"); 8% hold a scan's slip; a footnote was read
  as a story ("I.e. " Lake of the Sallows"…").
- **Said twice.** The summary restated the quote: in 42% of published stories more than
  half its words are the quote's. A telling ran a median 66 words.
- **The same place twice.** Logainm's town, townland and parish of one name are three
  places, so "never a place told of" let Dunboyne, Dunshaughlin and Kilmessan be told
  twice on one drive and Slane three times: 13 places twice over the four drives.

`encounter-v2` makes five changes, each tried first on the same drives:

- **The tightest mark first**, then the nearest: a site before a street, a townland, a
  town, a parish. Told over the drives: sites 1 → 28, parishes and baronies 23 → 13.
  (Rejected: nothing inside a told story's circle, which silenced the castles and churches
  of a town once the town was told, 93 tellings → 54, mostly parishes.)
- **The book's whole sentences** around the quote, not the model's cut, mended only of the
  scan's stray marks (spaces before punctuation, carets, bars, footnote stars), not
  between a saint's "St." or an initial and the name. The quote is found again in its
  passage for every published story.
- **Not said** when those sentences run past 60 words (1,250 of 5,563 published, 22%) or
  hold a word the dictionary does not know (577, 10%): a misreading, an old spelling, Irish
  or Latin. 3,736 (67%) can be said: 80% of the Gutenberg books' stories, 67% of the scans'.
  The rest stay on the map. A few real words the dictionary lacks are lost with them
  ("felonies", "crozier", "obsequies", "honourably"): its plain forms miss "-ies" for "-y"
  (taught it later the same day: Scan errors on the phone, below).
- **The summary left out** when more than 30% of its words are in the book's sentences:
  above that it repeats them (the Volunteers at the Royal Exchange, Delaval off Cape
  Clear); below, it often gives what the sentences leave out ("He never suspected that it
  was silver" needs the summary's silver slab). It is said for 17% of the stories that can
  be said. A telling now runs a median 53 words (most 104, where the book's sentence starts
  mid-story and the summary is needed).
- **A place once by name**: a story is not told of a place with the name of one told of
  within 10 km. A story at a landmark is of the landmark, not the town, so Trim Castle may
  follow Trim. Places told twice over the drives: 13 → 0.

The drives under v2: 94 stories, speaking 20% to 33% of the time. How often the phone
speaks was left as it is (quiet for 45 seconds after a story): with 2 minutes the drives
had a story every 2½ minutes, with 3 minutes every 3 to 4.

Still to do, by what was heard: the stories chosen are often routine records (a
confirmation, a chapel built, a bishop's visitation) when something better is in reach;
a model's rating of how worth telling each story is would choose between them. Where-words
repeat a landmark's name when its place has the same one ("at Athlumney Castle in
Athlumney Castle").

## How worth telling: a sample rated, and judged blind (rate-v1, 25 December)

The drives (above) showed the phone telling routine records when better stories were in
reach. Step 10, `RateStories`, asks the model how worth telling each story the phone can say
is, by what the listener would hear (title, summary, the book's sentences; not where), in
five bands. 200 of the 3,736 stories the phone can say, drawn at random (seed 1), were
rated: 5 calls, $0.038, 72 seconds, none failed. Four fresh Claude reviewers rated the same
200 blind, 50 each, from the same entries and rubric, without the model's bands.

| Band | Model | Reviewers |
|---|---|---|
| 5 a set piece | 40 | 16 |
| 4 a good story | 46 | 49 |
| 3 worth a mention | 42 | 65 |
| 2 a dry record | 57 | 63 |
| 1 not a story | 15 | 7 |

The same band for 60%, within one for 96%; weighted kappa 0.80. Dry record or not a story
against the rest, the split the phone most needs, agreed for 85%. The model rates higher
than the reviewers for 29%, lower for 12%:

- **Generous at the top.** 23 of its 40 set pieces the reviewers called good stories
  (Turgesius seizing Armagh, O'Neill's surrender at Mellifont): judgement calls, and both
  are the top of what the phone would choose from.
- **The event named, not the telling.** Of 9 stories two bands apart, 5 the model rated
  high for an event the book's words only name: a trial by combat at Dublin Castle "mentioned
  but never told", the battle of Dergne in one line with a citation, an election dispute
  "called important, but nothing of it is told".
- **A bare line of something happening as "not a story".** The other 4 the model rated 1
  where the reviewers gave 3: the steeple of Ardbraccan falling, the Danes plundering Slane
  and Fennor, the first stone of Howth pier. The rubric keeps 1 for lists, citations and
  descriptions in which nothing happens.

rate-v2 adds two lines to the rubric: rate what the book's words tell, not the event they
name (a battle, a siege or a trial named in a line is worth a mention at most); and a bare
line saying something happened is a dry record or worth a mention, not "not a story". The
same 200 were rated again ($0.039 for these and 100 more), and the next 100 drawn (seed 1,
never seen while the rubric was changed) were judged blind by two fresh reviewers given the
rate-v2 rubric:

| | rate-v1, the 200 | rate-v2, the 200 | rate-v2, 100 held out |
|---|---|---|---|
| Same band | 60% | 62% | 68% |
| Within one | 96% | 97% | 98% |
| Dry record or not a story, against the rest | 85% | 84% | 87% |
| Model higher / lower | 29% / 12% | 23% / 16% | 18% / 14% |
| Weighted kappa | 0.80 | 0.81 | 0.79 |
| Two bands or more apart | 9 | 7 | 2 |

The events named but not told came down (the trial by combat 5 → 4, Schomberg at
Carrickfergus 5 → 3, the Chapelizod accounts and the election dispute 4 → 3), and the model's
set pieces from 40 to 35, none of them the reviewers' 3. But the second line did not take:
the model now gives "not a story" to more bare lines, not fewer (15 → 19 of the 200; "Bare
line saying rebels attacked Mellifont; nothing of the attack told"), and every one of the 7
stories two bands apart is a 1 the reviewers called a 3. Held out, the two are a castle's
remains and an annual regatta: descriptions, which the rubric does put at 1, and customs,
which it puts at 3. A run costs less than priced: 1,103 to 3,536 output tokens a call of 40,
most under 1,500.

Every story the phone can say was then rated under rate-v2: 3,736, in 101 calls over the
day (samples included), $0.65 in all. Four calls came back with the ids wrong though the
reasons were the stories' own, in order: the model counted up from the first id ("3930,
3931, 3932…"), copied ids that were not sent, or put titles of blog posts for three. Their 74
stories were saved as failed, not matched by position, and asked again in 2 calls. The 1,827
published stories the phone cannot say are kept as skipped, with why.

| Band | Stories |
|---|---|
| 5 a set piece | 376 (10%) |
| 4 a good story | 659 (18%) |
| 3 worth a mention | 1,180 (32%) |
| 2 a dry record | 1,304 (35%) |
| 1 not a story | 217 (6%) |

The dry records are where the drives heard them: Cogan's *Diocese of Meath* vol. 3 is 81%
dry record or not a story (4% good story or set piece), vol. 2 48%, Healy's 51%, *Booterstown
and Donnybrook* 49%. The memoirs and narratives are the other way: Holt's *Memoirs* 60% good
story or set piece, the police magistrate's 54%, *The Boyne and Aghrim* 54%, the Leadbeater
papers 52%, *The Sinn Fein Rebellion as I Saw It* 52%.

## The phone tells the best story in reach (encounter-v3, 25 December)

The same four drives, under encounter-v2 and three orders that use step 10's bands (a story
rated not a story last in each, told only when nothing else is in reach):

| Order | Stories | Good story or set piece | Dry record or not a story | Named sites | Mean metres to the point |
|---|---|---|---|---|---|
| v2: tightest mark, then nearest | 94 | 26% | 30% | 28 | 1,951 |
| Best band, then tightest mark | 89 | 72% | 6% | 14 | 2,457 |
| 5 and 4 together, then 3, then 2; tightest mark within | 88 | 73% | 7% | 16 | 2,465 |
| Tightest mark, the band breaking ties | 92 | 54% | 15% | 26 | 2,211 |

`encounter-v3` takes the third: as good as the best band first, and it does not lean on the
model's choice between a set piece and a good story, where it and the blind reviewers
differed most. A story not yet rated counts as worth a mention. On the Boyne the drive is now
Sir Neal O'Neill holding the ford at Slane, the burning of Athlumney Castle, Mass said by
stealth below Blackcastle, the priest-hunters, the riot at Newtown and the burning of Trim
Castle, where v2 told confirmations at Rushwee and the bulls of Bishop Balscot's
translation. The cost is in precision: 16 named sites told against 28, and about 500 m
further to the point, a good story in a parish now beating a dry record at a castle. Driven
by encounter-v3 itself: 89 tellings, 72% good story or set piece, 7% dry record or none, as
in the trial. A decision at the densest point (O'Connell Street) takes about 270 ms.

## Scan errors on the phone (25 December)

Of the 577 published stories not said for a word the dictionary does not know, most hold a
misreading ("tlie", "whicli", "llth", "chuich", "extraordinaay", "rendwned", "awajr"); the
rest an old spelling ("majestie", "towne"), an Irish or Latin word ("daimhliag", "anno") or
a real word the dictionary lacked. And misreadings slip into stories that are said: in
Dowth's flag-signalled Mass "distain-f" passes ("distain" is a word, a single letter is not
checked) and "Difjnus" for *Dignus* (a capital is taken for a name).

The dictionary now knows a word through the plain form of a plural in "-ies", a comparative,
a "-men" or a "-cked" too ("felonies", "busiest", "pleasantest", "highwaymen",
"bivouacked"): 48 of the 577 are said again, 3,784 in all. The comparative only for words of
six letters or more: "ther", "ter" and "ver", fragments, passed for "the" compared. The other
529 hold a misreading or a word only a reader can vouch for, and the misreadings are for a
proofreading of the book's sentences, correcting the scanner and never the author, so that
the phone still says the book's words. Priced on its draft instructions, 20 stories a call,
for the 4,313 stories said or held back for an unknown word: $0.74 to $1.85; 200 drawn at
random $0.03 to $0.09.

Built as step 11, `MendStories` (mend-v1): the model names each misreading and what the page
said, and of each word the dictionary does not know whether it is the author's; Ruby makes
a correction only when the misread text is in the sentences, at most two letters or a third
of them change, and the correction's words are in the dictionary or the book. 200 stories
short enough to say, drawn at random (seed 1), cost $0.0999 in 10 calls, against $0.09 at
most estimated: the thinking ran from 10 to 15,525 tokens a call, 4,465 on average, beyond
the 4,000 allowed. The rest, 4,113 stories, priced again on that: $1.41 to $2.47.

- **49 stories mended, 59 corrections made, 10 refused.** 31 of the corrections were in
  stories the phone already said: the slips the dictionary cannot see ("Kev." for "Rev.",
  "1 185" for "1185", "bunit" for "burnt", "conv.-ni'-nt" for "convenient", "Avas" for "was").
- **20 of the 24 stories held back for an unknown word can now be said**; 4 still hold a word
  the model neither corrected nor kept.
- **Judged blind** by four fresh Claude reviewers, 50 stories each, given the same
  instructions and passages but not the model's answers. They made 88 corrections. Of the
  model's 59, 50 were theirs, 5 differed in detail ("yth" as 7th or 9th, "Teach-" or
  "Teagh-Sinche"), and 4 they did not make: two doubtful, a closing quotation mark taken out
  ("English\"." → "English.") and "questionsaide" guessed as "questioned". Of the reviewers'
  88, the model made 55, proposed 10 that Ruby refused, and missed 23: plain ones among them
  ("Claro" for "Clare", "Skefiington", "I4th", "1 790", "18 th"), and "M'deoghegans" for
  M'Geoghegans, which it kept as the author's.
- **The checks refused too much.** The reviewers made 9 of the 10 refused: a word misread past
  a third of its letters ("LhTord" for "Lifford", "Iliyh" for "High", "Ix-cn" for "been"), and
  corrections the dictionary and book do not hold ("victimised", "Tigernach"). One story
  stays held back for a word its own correction made ("knowingo" → "knowinge", an old
  spelling nobody was asked about).

**mend-v2**, the same 200 again, $0.0386 in 11 calls. Three changes: a misreading that is no
word may change half its letters ("LhTord" → "Lifford", "Iliyh" → "High"); a correction's
own words need no vouching ("knowinge"); and the instructions ask for every word read,
short words, names and broken numbers among them, the quotation marks left as printed, and
a listed word kept only when the author plainly wrote it, with "most passages have no
fixes" dropped. The new examples are not in the 200, but they are of the kinds the sample
showed missed, so the same 200 flatter it; a fresh sample would test it fairly.

| On the same 200, against the reviewers' 88 corrections | mend-v1 | mend-v2 |
|---|---|---|
| Proposed by the model | 65 (74%) | 71 (81%) |
| Made, past the checks | 55 | 59 |
| Proposed but refused by the checks | 10 | 12 |
| Missed | 23 | 17 |
| Made with no reviewer's like it | 4 | 4 |
| Listed words kept that the reviewers corrected | 3 | 5 |

The four made by mend-v2 alone: "O' Conor" → "O'Conor", "J Swords" → "J. Swords", a
quotation's spacing, and again "questionsaide" guessed as "questioned". It still misses
plain ones ("Claro", "Skefiington", "1 185", "2,3rd") and keeps more misreadings as the
author's ("yth", "foi", "uue", "M'deoghegans"), which lets the phone say them. The model's
thinking varies most: 6 of the 11 calls thought for 8 to 13 tokens, and one of them answered
20 empty ids, saved as failed and asked again. The calls that barely thought proposed 79% of
the reviewers' corrections, those that thought 82%. The rest, 4,113 stories: $0.71 to $1.95.

**mend-v3** keeps no word of three letters as the author's (the fragments "yth", "foi",
"uue"), and was tried on 100 fresh stories, drawn at random (seed 2) from those short enough
to say and not in the first 200, so the instructions were never shaped on them: $0.0346 in 5
calls. Two new blind reviewers made 34 corrections. The model proposed 30 of them (88%) and
made 25; the checks refused 5 that the reviewers made (names neither the dictionary nor the
book holds, "Halifax", "Hussey"; and two misread past the letters allowed, "1 1" for "It").
It missed 5, mostly words broken at a hyphen ("News- Letter"). 23 stories mended, 31
corrections made; the 10 held back for an unknown word can all be said, none for a word
kept wrongly. Of the 6 corrections no reviewer made, 3 are sound ("War. \"MSS." is Ware's
manuscripts), 2 doubtful ("tection" as "Section", "General Barnett and aide-de-camp" made
"an aide-de-camp") and 1 wrong: "St. Bridget" made "St. Brigid", where the book spells her
Bridget 23 times and Brigid never; the dictionary knows Brigid as a name. A name in a
correction having to be in the book would refuse it and "Section" among the 300 stories
read, and one sound one ("Friar;" → "Friary").

**mend-v4**, the full run: a name in a correction, one the dictionary knows only as a name
("Brigid", not "High" or "Friary"), must be in the book; tried on the 300 read before, it
refuses "Brigid" alone. Every published story short enough to say, 4,313, in 237 calls
(2 errors, asked again): $1.2758, against $0.75 to $2.04 priced. 1,250 too long, not read.

- **1,091 stories mended, 1,479 corrections made**, 310 refused. The commonest: "Eev." and
  "Kev." for "Rev." (28), a list of Cogan's parishes run together in 18 stories ("Moyvore,Trim",
  "7;468"), "Bally more" (11), "llth" (9), "tlie" (8), "Donny brook" (7), "iu", "bv", "ho".
- **752 of the 3,784 stories the phone said were mended (20%)**: the misreadings the
  dictionary cannot see.
- **453 of the 529 held back for an unknown word can now be said**; 76 still hold a word
  nobody vouched for. Saying the mended sentences, the phone could say 4,237 of the 5,563
  published stories (76%), against 3,784 (68%).
- **The name rule refused 108**, more than the 300 promised: of them only 12 replaced a word
  or name the dictionary knows ("Catalans" → "Catalani"); 96 mended a garble the book never
  spells right, because the scanner misread the name each time it came ("lona" → "Iona",
  "Hihernica" → "Hibernica", "Dradshaw" → "Bradshaw", "Llalifax" → "Halifax"), and a few
  of those change the author's spelling ("Sydney" → "Sidney", "Edmondsbury" → "Edmundsbury").
  Refusing a name only where the misread text is a word the dictionary knows would make the
  96; the model's answers are kept, so the checks can be run again on them without it (mend-v5,
  below).
- The refused besides: 80 that changed nothing (the model's way of keeping a word), 70
  changing too many letters, 29 not in the sentences, 23 words neither the dictionary nor the
  book holds.

**encounter-v4** says the book's sentences as step 11 corrected them, when step 11 read those
very sentences (a reading of sentences since changed is not used), and holds back a story
only for a word nobody vouched for. The phone can say 4,236 of the 5,563 published stories
(76%), against 3,784; one corrected story grew past 60 words. Dowth's flag-signalled Mass
now says "hoist a flag in the distance" and "Domine non sum Dignus". On the four drives, the
same 89 tellings in 124 minutes, 72% a good story or set piece; 14 of them with corrections
and 2 of stories held back before. The 501 stories said since step 10 ran (by the mending
and the dictionary's new forms) were then rated under rate-v2, $0.0874 in 13 calls: 5: 59,
4: 118, 3: 140, 2: 171, 1: 13; 35% a good story or set piece, against 28% of the first 3,736.
All 4,236 the phone can say have a band: 5: 435, 4: 776, 3: 1,320, 2: 1,475, 1: 230.

**mend-v5**, the checks again on mend-v4's answers, without the model (`pipeline:mend_recheck`,
a minute, no cost). Most of the names refused were in neither the dictionary nor their book,
because the scanner misread them each time they came, but other books hold them: "Iona" 6
books, "Hibernica" 22, "Halifax" 12, "Hussey" 33. So did "Brigid", in 35, so the library
vouches only for a correction of a garble. And a garble is told from the author's spelling
by how often the book has it: an author spells a name the same way throughout
("Clanrickarde" 19 times, "Lausun" 19, "Edmondsbury" 5, "Tickel" 4), a scanner's misreading
mostly once or twice. The rule: where the misread text is a word the dictionary knows, or
one its book has three times or more, the correction's words must be in the book, or in the
dictionary and no name; otherwise in the dictionary or any book. Tried first on the 131
refused for a name or an unknown word: 58 made. About 5 of them are doubtful, an author's
spelling seen only twice ("Sydney" → "Sidney", "Miltown" → "Milltown", "Limavaddy" →
"Limavady") or the model's modern form ("Cilldarra" → "Cill Dara"); the rest sound ("Iona",
"Bradshaw", "Hibernica", "Hussey", "Tigernach", "Columbkille", "Lebor na hUidre"). It loses
one book's "lona", which the scanner made 14 times. Run on all 4,313: corrections made
1,479 → 1,538, stories mended 1,091 → 1,128, still holding a word nobody vouched for 76 → 68;
the phone can say 4,244.

**encounter-v5: up to 150 of the book's words, a minute's speaking**, as v1 allowed (it
narrated up to 60 seconds at 150 words a minute), where 60 words was a judgment of
encounter-v2's, never measured. The 1,251 stories held back for length ran to 79 words at
the median, 100 at the 75th percentile; their quotes are short (31 words at the median, 11
over 60), their sentences long: 750 are a single sentence, and 1,210 come from the
Internet Archive's scans. At 150 words 1,158 come in and 92 stay too long. (Cut at the
semicolon, colon or dash around the quote, 552 would fit in 60 words, but such a cut often
starts mid-thought: "it was burned later".)

Step 11 read 857 of the 1,158 before its stop, $0.5121 in 47 calls, about twice the cost a
call of the short ones; 4 calls of 20 long passages ran out at 16,000 tokens, 3 of them all
thinking, and failed. 375 mended, 641 corrections. 298 are not read yet: 233 the phone says
as scanned, 65 held back for an unknown word. Step 10 then rated the stories the phone can
say still without a band (all but one), $0.2676, 183 of them on the scanned text though step 11
had mended it (the script's main thread read through Rails' query cache): of the long ones said, 1,064, 5: 154, 4: 256, 3: 351, 2:
268, 1: 35, 39% a good story or set piece. The phone can say 5,312 of the 5,563 published
(95%).

On the four drives: 88 tellings in 124 minutes against 89, speaking 26% to 40% of the time
against 20% to 36%, a telling 28 seconds at the median against 23 and 60 at the longest
against 42; 28 of them say more than 60 of the book's words, and 84% are a good story or set
piece, against 73%.

The 298 left, then 10 passages a call: $0.2225 in 31 calls, against $0.15 to $0.25 priced.
Thinking ran 971 tokens at the median, but 2 calls still thought to the 16,000 ceiling and
failed ($0.029 each, a quarter of the spend), and the model gave no answer for 21 passages
of others. 31 are not read: the cap stopped the asking again. Of the 1,154 long stories said
or sayable, 1,123 are read, 486 mended, 839 corrections made; the phone can say 1,119 of
them, and 5,367 of the 5,563 published (96%). 103 are held back for an unknown word, 93 for
length. Step 10 rated 40 more ($0.0089) before the cap; 16 the phone can say have no band.
254 bands, 183 from the first run and 71 rated on the scan before it was mended, were given
to text that has since changed.

The last 31 read in 4 calls ($0.0103, no failures): every story short enough to say has been
read by step 11. Step 10 then rated the 20 still without a band and rated again, on the text
the phone now says, every band given to a story's scanned text before step 11 mended it:
1,026, not the 254 counted, because the first 3,736 bands (764 of them here) came before step
11 ran at all. $0.1722 in 26 calls; 1,018 rated again, 2 left their band when the model gave
none, 6 waited past the cap. 364 of the 1,018 changed band (36%), 976 (96%) by one band or
none, a little more often up (204) than down (160): 4→5 40, 3→4 54, 2→3 52, 1→2 34; 3→2 59,
4→3 47, 5→4 26. How much of that is the mending and how much the model's own unsteadiness
these runs cannot tell; a band is a judgment within one either way. The phone can say 5,371
of the 5,563 published, all with a band.

**Step 11's runaway calls.** 8 of its 345 calls so far (2.3%) reached the 16,000-token ceiling
and failed, $0.2486 of $2.1938 (11%); every passage in them was answered when asked again.
Two kinds. Six thought to the ceiling, and they come with a heavy list of words the dictionary
does not know: of calls whose heaviest list held 0 to 2 words, 2 of 270 ran away; 3 to 9
words, none of 53; 10 or more (Latin charters, seventeenth-century spelling: "beeinge",
"vnto"), 4 of 22, one batch twice running, then answered at once the third time. Two barely
thought, then wrote whitespace to the ceiling (160,000 characters of tabs and line breaks),
with no pattern. A lower ceiling would not help: 25 answered calls needed more than 8,000
tokens. Only 20 stories list ten unknown words or more, 11 of them said now and 5 of those
rated 4 or 5, so they are kept. Step 11 now reads a passage listing ten or more alone, so a
runaway holds up only its own story, and asks a call that ran out again at once, in halves,
down to one passage; neither changes what it accepts, so the version stays mend-v5.
Split by length too, a runaway wants both a long passage and a heavy list: calls holding a
passage over 60 words and a list of ten or more, 4 runaways in 11; a heavy list with every
passage 60 words or fewer, none in 11; a long passage with every list under ten, 1 in 71;
neither, 1 in 252 (length and list taken per call, not per passage). Only 11 stories are both,
all read alone now, so a lower thinking effort for them was not tried.

**How steady a band is.** 238 stories rated again on exactly the text they were rated on, two
ways, $0.0506 in 12 calls (logged as "rate-again"; no rating replaced): six of step 10's
calls, picked at random (seed 1), sent again word for word; then the same stories shuffled
into six new batches of 40 (seed 2). One call answered only 20 of its 40 stories, though it
finished normally.

| Asked again | Stories | Same band | Within one | Same tier for the phone | Weighted kappa |
|---|---|---|---|---|---|
| the same prompt | 217 | 73% | 99% | 80% | 0.86 |
| the same stories in new company | 238 | 61% | 94% | 69% | 0.74 |
| the two repeats, against each other | 217 | 66% | 96% | 74% | 0.80 |

Only 111 of the 217 (51%) had the same band all three times. Half the model's unsteadiness is
chance, half the stories beside it in the call. Neither leans one way (up 51, down 43 in new
company). A 4 is the least steady band: on the same prompt 22 of 42 stayed, 12 went to 3; then
5, 20 of 28; 3, 51 of 67; 2, 65 of 76. The 36% that changed band when the stories step 11
mended were rated again in new company is what new company alone gives (39%), so these
measurements show no sign the mending moved a band. A band is a judgment within one; between
a good story (4) and one worth a mention (3), where the phone's order changes tier, it is
nearly a coin toss.

Then three more times in new company (seeds 3 to 5), $0.0995 in 18 calls, so that each of 216
stories had six bands: the middle of three (the stored band, the first new company and the
third) against the middle of three others (the same prompt again, the fourth and fifth), the
same prompt sharing the stored band's company, which can only flatter them. The middle of three
agree on the band 78% (one rating against another in different company: 65%), within one 99%,
on the phone's tier 85% (73%). Against the stored band, the middle changes it for 50 of the 216
and the tier for 39 (18%), and leans neither way: 2: 75 → 72, 3: 67 → 72, 4: 42 → 43, 5: 28 → 27.

**rate-v3: the middle of three bands.** Step 10 now asks for each story three times, shuffled
among other stories each time, and keeps the middle band (the lower of two until a third
comes), with all of them; a band counts while the phone says the words it was given on, and
each rate-v2 band, given on those words, counted as the first. The library: 10,764 bands
asked for, $1.4535 in 283 calls ($1.21 to $2.38 priced; four shards at once, about half an
hour), 1 call running out at 16,000 tokens and its stories asked again. Of the 5,371 stories
the phone can say, the band changed for 1,207 (22%) and the phone's tier for 976 (18%), as the
238 foretold (23%, 18%); by two bands or more 111. 1: 253 → 183, 2: 1,784 → 1,775, 3: 1,664 →
1,648, 4: 1,048 → 1,153, 5: 622 → 612. The three bands agreed for 2,534 (47%), spanned two
neighbouring bands for 2,344 and more for 493. On the four drives: 86 tellings against 88, 87%
a good story or set piece against 84%, 60 of them the same stories.

Step 11's checks moved to their own class (`Correction`), the step 170 lines to 129; run on
every stored answer they decide all 2,801 corrections as before, and the mended texts are the
same. Step 10's calls run away too, but seldom: 1 of its 482, a whitespace loop after 1,794
tokens of thinking ($0.0253). It now asks a call that ran out again at once, in halves, as
step 11 does.

**Three new counties: Louth, Westmeath and Wexford (25 December).** Their towns are the
Logainm cache's, less the county town of the county's name; their terms leave out English
words and places elsewhere (Ferns, Fore, Moate; Louth, in Lincolnshire; Dundalk, in
Maryland). Step 0 found 286, 92 and 218 books and kept 77, 37 and 101. Ranking them cost
$0.0408 in 6 calls and shortlisted 8, 6 and 25: it turned away Wexford County, Michigan,
but shortlisted five editions of Taylor's 1798 history and two of Wheeler's. 14 were
fetched (9.9 MB): not national histories passing through, a novel, guides, a dialect
glossary, farming hints or short articles. The gate passed only Woods' two Westmeath books.
Nine failing it read clean and are read despite it (config/books.yml says why for each);
three are held back: Hay (25.5% unknown words) and Jackson (19.6%), printed with the long s
that the scans read as f ("fuch", "fome"), and Cloney, a scan too garbled to say (165 of its
182 prose passages over 3% unknown words). Four have no death year for their author, so
their stories stay internal research: the anonymous Carlingford handbook, Taylor, Jackson
and Griffiths.

Their samples (extract-v3, 25 December): 20 prose passages from each, spread through it, as
pipeline:extract picks them with PASSAGES=20. 196 read for $1.2822 in 196 calls (GLM 5.2,
DeepInfra), no errors; the cap stopped it with 4 of Ferns and all 20 of Doyle unread.
The price task said $0.77 to $1.10 for 220: it allows 1,500 to 2,500 output tokens a
passage, and these averaged 3,100, from 771 (Macalister) to 5,619 (Woods' Annals), so
$0.0021 to $0.0114 a passage. The densest books cost most, because they find most.

| Book | Stories | Placed | Placed a passage | At a site, street or landmark | $ a passage |
|---|---:|---:|---:|---:|---:|
| Flood, Enniscorthy | 122 | 68 | 3.40 | 16 | 0.0101 |
| Woods, Annals of Westmeath | 74 | 49 | 2.45 | 7 | 0.0114 |
| Flood, Ferns (16 read) | 44 | 27 | 1.69 | 8 | 0.0068 |
| Griffiths, Chronicles (internal) | 59 | 30 | 1.50 | 6 | 0.0104 |
| Woods, Sketches of Westmeath | 46 | 26 | 1.30 | 7 | 0.0056 |
| D'Alton, Drogheda | 33 | 23 | 1.15 | 1 | 0.0051 |
| Taylor, 1798 (internal) | 46 | 19 | 0.95 | 3 | 0.0067 |
| Leslie, Kilsaran | 14 | 8 | 0.40 | 0 | 0.0024 |
| Macalister, Muiredach | 10 | 3 | 0.15 | 0 | 0.0021 |
| Carlingford handbook (internal) | 15 | 1 | 0.05 | 0 | 0.0049 |

463 stories, 254 placed: 1.30 a passage (the fifty sampled on 19 December: 0.78), 198
published. Flood's Enniscorthy reads as annals, several dated events to a paragraph, and
one sentence can make two stories (executions at Ballyowen and at Ballygalbert). Leslie's
passages are mostly will abstracts and succession lists; Carlingford's, its directory of
officials and the bay's scenery, with Slieve Gullion spelt "Sliev Gullion". Lost: not in
Logainm 45 (Paris, Sebastopol, Selskar Priory, Wilson's Hospital), only a county 38,
outside the book's area 32, several places fit 31, no place named 22. A scan's small l
for a capital I ("KlLBEGGAN", a heading) is not respelt, so a Kilbeggan story went to the
barony the book gives, Moycashel. Not changed: seen once.

Three read in full (25 December): Flood's Enniscorthy and Ferns and Woods' Sketches, the
public books placing most a passage that the day's budget could take. 386 passages for
$2.41 (the samples' cost a passage said $2.88; Ferns ran cheaper than its 16), 2 of them
past the 32,000-token limit ($0.047 and $0.058 for nothing) and read on a second try. Then
steps 5 to 9, step 11 ($0.19: 230 corrections in 182 stories; one call past 16,000 tokens,
asked again in halves; 11 stories with no answer) and step 10 ($0.30, three bands for 636
of the 653 the phone can say, two for 17). $2.90 in all, under a cap of $3.20.

| Book | Passages | Stories | Placed | Placed a passage (its sample) | Published |
|---|---:|---:|---:|---:|---:|
| Flood, Enniscorthy | 125 | 527 | 317 | 2.54 (3.40) | 307 |
| Flood, Ferns | 217 | 426 | 244 | 1.12 (1.69) | 239 |
| Woods, Sketches of Westmeath | 100 | 197 | 115 | 1.15 (1.30) | 113 |

Each sample overstated its book, by 13% (Sketches) to 51% (Ferns). Bands of the 653: 85
set pieces, 112 good stories, 210 worth a mention, 231 dry records, 15 not a story. The
Sketches, "historical, traditional, and legendary", rate best (34 set pieces of 109);
Ferns, the diocese parish by parish, worst (108 dry records of 238).

Two more read in full, and Doyle's sample (26 and 27 December): Woods' Annals of
Westmeath and D'Alton's Drogheda, 558 passages, and Doyle's 20, for $3.50 (the samples'
cost a passage said $4.35; the Annals ran at $0.0078 a passage, not its sample's $0.0114).
One passage ran past 32,000 tokens and was read on a second try. Then steps 5 to 11 on
every published story of the eleven books not yet proofread or rated: step 11 $0.36 (346
corrections; 40 stories with no answer, 5% of the 729 sent, against 2% the day before), step
10 $0.40 (one call past 16,000 tokens, asked again in halves). $4.26 in all, under a cap of
$5.25.

| Book | Passages | Stories | Placed | Placed a passage (its sample) | Published |
|---|---:|---:|---:|---:|---:|
| Woods, Annals of Westmeath | 243 | 742 | 398 | 1.64 (2.45) | 392 |
| D'Alton, Drogheda | 355 | 710 | 381 | 1.07 (1.15) | 359 |
| Doyle, Notes and gleanings (sample) | 20 | 11 | 6 | 0.30 | 6 |

The Annals' sample overstated it by 49%, Drogheda's by 7%. Doyle's notes are the
county's farming, acreage and estates: not read further. Of Drogheda's 359 published, 33
are too long to say and 16 keep a word the dictionary does not know, its quoted charters
mostly. The map has 6,990 published stories; the eleven books gave 1,427 of them, 1,358
the phone can say: 194 set pieces, 257 good stories, 440 worth a mention, 437 dry records,
30 not a story.

**D'Alton's Drogheda was a second copy (rank-v3, 27 December).** The library had it since
19 December as two volumes, drogheda-1 and drogheda-2 (384 published); dalton-drogheda is
the same 1844 work bound as one, from another scan, and the worse one (garbled 4.74, against
3.03 and 2.15). 331 of its 359 published stories were at places the two volumes already
have a story at. Reading it cost $1.82, sample included, and a share of steps 10 and 11.
FindBooks missed it: it turns away another copy only by the same title words and the same
volume, and this record gives no volume. It is now `blocked` (kept, off the map): 6,631
stories published, Louth's 642 down to 418, the eleven books' 1,427 to 1,068. Turning away a
record of a work we have whenever one side gives no volume was tried and dropped: over the
candidates found so far it would also turn away Gilbert's History of the City of Dublin,
vols. 1 and 2 (we have vol. 3, its title giving no volume), six volumes of the Kildare
Journal, and two records of Ball's County Dublin with no part given (we have parts 1, 4
and 6): volumes we may lack. So RankBooks now says it on the
shortlist instead, "We have the same work: … Check it is not a copy before fetching", and a
person checks before the download is asked for.

**Offaly, Laois and Kilkenny (27 December).** Step 0 found 77, 31 and 241 books and kept
20, 7 and 163; Offaly and Laois are thin, their 1800s books saying King's County and Queen's
County, and Kilkenny's are crowded with state papers (22 volumes of the Ormonde manuscripts'
calendar) that ranking turned away. Ranking cost $0.043 in 7 calls and shortlisted 6, 4 and
25. 15 fetched (9.6 MB). The gate passed only Cooke's Birr; 13 read despite it (their quoted
Latin and Tudor spellings, dialect in Otway, the scanner's li for h in Carrigan's vol. 4);
Graves and Prim's St. Canice is held back, its two-column footnotes read across into the
text. Healy's Kilkenny and Monahan's Ardagh and Clonmacnoise have no death year for their
authors, so are internal research.

Their samples: 260 passages, 20 from each or all of a short one, for $1.33 (the price task
said $0.91 to $1.31); two calls came back empty and were asked again.

| Book | Passages read | Stories | Placed | Placed a passage | $ a passage |
|---|---:|---:|---:|---:|---:|
| Cooke, Birr | 20 | 54 | 36 | 1.80 | 0.0070 |
| Prendergast, The clearing of Kilkenny (all) | 14 | 19 | 15 | 1.07 | 0.0044 |
| Carrigan, Ossory vol. 3 | 20 | 30 | 20 | 1.00 | 0.0049 |
| Prim, The way-side crosses (all) | 13 | 16 | 11 | 0.85 | 0.0043 |
| O'Byrne, Queen's County | 20 | 54 | 15 | 0.75 | 0.0077 |
| Otway, A tour in Connaught | 20 | 28 | 15 | 0.75 | 0.0062 |
| Graves, Tribes of Ossory (all) | 13 | 18 | 9 | 0.69 | 0.0059 |
| Monahan, Ardagh and Clonmacnoise (internal) | 20 | 30 | 11 | 0.55 | 0.0050 |
| Prim, Kilkenny inns | 20 | 33 | 10 | 0.50 | 0.0052 |
| O'Hanlon, St Aengus | 20 | 20 | 9 | 0.45 | 0.0040 |
| Prendergast, The three Brennans | 20 | 24 | 8 | 0.40 | 0.0034 |
| Hore, The map of Leix | 20 | 33 | 7 | 0.35 | 0.0054 |
| Carrigan, Ossory vol. 4 | 20 | 18 | 7 | 0.35 | 0.0030 |
| Healy, Kilkenny (internal) | 20 | 20 | 6 | 0.30 | 0.0046 |

397 stories, 179 placed: 0.69 a passage, against 1.30 for Louth, Westmeath and Wexford's,
157 published. Many stop at a county (59) or a parish (54). Carrigan's vol. 4 finds few
stories in its scan; Prendergast's Clearing places well, but in Dublin and Youghal, not
Kilkenny. Lost: not in Logainm 62 (Seir Kieran as "Saygher", "Shyr" and "Seir Kyran", none
respelt to Seirkieran; "Queen's County" ×8, which LookUpPlace asks for by that name),
outside the book's area 36, no place named 25, several places fit 23.

Read in full (choose-v18): Cooke's Birr, Carrigan's vol. 3 and O'Byrne, and the rest of four
short ones, 635 passages for $3.30 ($0.0052 a passage; one ran to the token limit and was
asked again), then proofreading $0.44 and rating $0.33 for the 14 books' stories: $4.07 in
all, under the cap of $4.50.

| Book | Passages | Stories | Published | A passage |
|---|---:|---:|---:|---:|
| Cooke, Birr | 168 | 494 | 271 | 1.61 |
| O'Byrne, Queen's County | 115 | 322 | 110 | 0.96 |
| Carrigan, Ossory vol. 3 | 385 | 444 | 241 | 0.63 |
| Prim, Kilkenny inns | 22 | 38 | 10 | 0.45 |
| O'Hanlon, St Aengus | 35 | 29 | 14 | 0.40 |
| Prendergast, The three Brennans | 28 | 31 | 10 | 0.36 |
| Hore, The map of Leix | 22 | 38 | 7 | 0.32 |

The 14 books publish 722 (the phone can say 673; bands 1 to 5: 20, 221, 211, 134, 87). On
the map now by the county of the place: Offaly 382, Kilkenny 297, Laois 106. Not yet judged.

**A bridge in Donegal for one on the Shannon (choose-v18, 27 December).** Story 13430,
from Carte's Ormond, has Castlehaven leave "Bryan's bridge" on the Shannon (O'Briensbridge,
by Castleconnell); it was pinned at Bryan's Bridge in Donegal, Logainm's only place of the
name. A book about all of Ireland whose story gives no larger place sets no bounds, and
ChoosePlace refused only a lone townland there. Of the 16 published stories from such books
placed as the only candidate with no larger place, 5 were wrong: that bridge, "St. Thomas's
Island" at Limerick twice (put in Saint Thomas's parish, Dublin), "St. Patrick's church" in
Dublin (a church site in Leitrim) and Muskerry, the barony (a street in Cork). The 11 right
were cities, towns, a village, bays, castles and Mellifont Abbey. Now a street, bridge,
church site or parish named for a saint is not chosen alone there either. Steps 6 to 8 run
again on the 13 such books: those 5 unplaced, no other story changed (261 placed, now 256).

**Off the map when judged wrong (27 December).** That bridge had been judged wrong on 24
December, with St Patrick's and Muskerry; choose-v17 took townlands only, so they stayed on
the map. They were not alone: 111 stories judged wrong where they stood were published, and
156 judged doubtful, all judged before today. Their causes are spread: a namesake in the
book's own counties 25, a wrong landmark 21, a place abroad 12, a town elsewhere 12, other
12, a street named after a place or an estate 11, a larger place that misses 11, a wrong
heading 5, a county read as a town 2. By ChoosePlace's first rule: book_area 26 (4.4% of
592 judged), only_candidate 24 (4.1% of 579), within 16 (2.4% of 664), county 10 (11.6% of
86), city_elsewhere 10 (2.1% of 475), near 8 (14.3% of 56). A rule for one cause moves 10 to
25 stories, and each new county brings new kinds: 18 versions of ChoosePlace in 14 days.

One general check was measured against the 3,845 verdicts on current marks: how far a pin
lies from every other place on the map from its passage and the two either side.

| Nearest other place | Judged | Right | Wrong |
|---|---:|---:|---:|
| 0 to 25 km | 3,175 | 94.3% | 64 (2.0%) |
| 25 to 50 km | 185 | 84.9% | 11 (5.9%) |
| 50 to 100 km | 108 | 86.1% | 7 (6.5%) |
| Over 100 km | 90 | 78.9% | 10 (11.1%) |
| None | 287 | 91.6% | 19 (6.6%) |

A far pin is more often wrong, but a rule at 100 km would take 10 of the 111 and 71 right
ones with them; not made. Decided instead: a story judged wrong where it stands is left off
the public pages (`Story.published`; `Story.publishable` is the map before the verdicts),
until a step moves it and the verdict goes stale. 6,783 publishable, 6,672 published. A
step's rules change only when one cause is 1% or more of a batch judged blind, measured
first; books about all of Ireland (72.4% right of 58) are left aside.

**What goes with a wrong place (27 December).** Nothing is stored as a confidence, but what
the steps record was measured against the 3,845 verdicts on current marks (111 wrong, 156
doubtful):

| Marker | Least often wrong | Most often wrong |
|---|---|---|
| The book's stories at the place | 5 or more: 1.1% of 2,166 | this one only: 7.0% of 799 |
| The mark | a settlement 1.4% of 1,975, a city 1.2% of 402, an SMR landmark 1.4% of 209 | an OpenStreetMap landmark 11.8% of 170, a feature 7.1% of 113, a townland 6.1% of 344, a parish 5.0% of 360 |
| ChoosePlace's first rule | not_modern 0.3% of 607, within 2.4% of 663 | near 14.3% of 56, county 11.6% of 86 |
| The place and the book's counties | in them: 2.5% of 2,979 | outside them: 4.5% of 707 |
| Logainm's candidates | 2 to 5: 2.7% of 2,326 | one: 4.2% of 601 |

Logainm's approximate points are no worse (1.6% of 1,095 wrong). Three of them, counted: a
fine mark (a parish, townland, street, feature or OpenStreetMap landmark), a rule of near or
county, and the book's only story at the place.

| Of the three | Judged | Right | Wrong | Doubtful | Published, no verdict on its mark |
|---|---:|---:|---:|---:|---:|
| None (A) | 2,264 | 96.9% | 0.6% | 2.5% | 1,674 of 3,927 |
| One (B) | 1,083 | 88.5% | 4.7% | 6.8% | 925 of 1,961 |
| Two or three (C) | 498 | 85.5% | 9.2% | 5.2% | 332 of 784 |

The lines were drawn after looking, so they are to be tested on verdicts not yet made; and
they go with the errors, not cause them (a town a book returns to is often a large one). At
these rates about 85 wrong stories are published without a verdict, some 75 of them in B and
C, so those 1,257 are judged next.

**Judged blind**: all 1,257 (26 fresh reviewers, seed 20261230; files in `tmp/verdicts/tiers_bc/`):
**85.7% right** (83.6% to 87.5%), 79 wrong (6.3%), 98 doubtful, 3 index or unknown. The tiers
held on stories they were not drawn from: B 5.1% wrong of 925 (4.7% before), C 9.6% of 332
(9.2%). The 79 are off the map: 6,672 published, now 6,593; 190 held back in all. Every
published story with one of the three markers now has a verdict; the 1,674 left unjudged
are all of tier A (0.6% wrong).

| By mark | Judged | Wrong | | By first rule | Judged | Wrong |
|---|---:|---:|---|---|---:|---:|
| parish | 383 | 15 | | only_candidate | 275 | 9 |
| townland | 327 | 19 | | within | 252 | 15 |
| settlement | 217 | 19 | | book_area | 133 | 12 |
| OpenStreetMap landmark | 99 | 17 (17.2%) | | city_elsewhere | 88 | 9 |
| feature | 79 | 1 | | near | 56 | 10 (17.9%) |
| street | 54 | 3 | | county | 32 | 7 (21.9%) |
| SMR landmark | 42 | 2 | | far | 26 | 7 (26.9%) |

The 79 by cause: a namesake in the book's counties 26 (2.1% of the batch), a town elsewhere
17 (1.4%), a wrong landmark 12, a larger place that misses 10, abroad 7, other 7. The two
over 1%:
- **A namesake in the book's counties** (26) has no one shape: a townland of the name
  elsewhere in the county (Carrick, Blackwater, Lambstown, Ballinlug), a Dublin street or
  church of the name outside the city (Mary's Lane, King Street, St. Mary's), a place a
  book about Ossory has in Kilkenny city put in Laois (St. John's, twice).
- **A town elsewhere** (17) mostly has one: a book about a county whose small place Logainm
  lacks by that spelling, put at a town of the name in another county. By near, which keeps
  a town by the book's own name wherever the larger place is (Taghmon ×2 at Wexford's for
  Delvin's, Moylough at Galway's for Oldcastle's, Donore ×2 at Meath's for Horseleap's, Shee
  Hospital at Hospital, Limerick), and by city_elsewhere (Baltimore, Cork, ×2 for Ballymore
  Loughsewdy; Ballinakill, Durrow and Ballyconnell in the wrong county).
Worst books: Woods' Annals 15 wrong of 220, Flood's Enniscorthy 8 of 136, *The Police
Magistrate* 7 of 41. All verdicts on current marks: 5,109 judged, 91.1% right, 3.7% wrong.

**A town elsewhere, measured and not changed (choose-v18, 28 December).** 30 verdicts of a
town elsewhere stand on current marks. By city_elsewhere, 10; by near's own town, 9; by only_candidate
4; the rest one or two to a rule. city_elsewhere is mostly right: of a town elsewhere with no larger place
judged, 244 right, 13 wrong, 24 doubtful; of a city, 1 wrong of 225. Dropping it would lose
some twenty right for each wrong. Near's own town splits by distance from the larger place:
beyond 50 km 9 of 11 wrong (Taghmon, Moylough, Donore, Charleville, Killeigh, Hospital), within
35 km 11 of 14 right (Bray for Blackrock, Ballymore Eustace for Wicklow), nothing between. Keeping
the own town only within 50 km, run on every lookup and rolled back (`tmp/verdicts/change_own_town.txt`):
43 stories change; 5 wrong leave the map, 4 wrong move to their larger place (Delvin's town
twice for Taghmon, a cemetery at Oldcastle for Moylagh, Horseleap for Donore: three of them
still wrong by their notes), 2 right leave (Clones ×2), and 14 unjudged arrive by the far
path. The 9 wrong were already off the map, so on the map the change removes nothing, loses
two right, and brings back four that moved, to be judged again. The shape is 9 of 5,109
judged (0.2%), under 1% alone. Not made: the verdicts keep them off.

**Offaly, Laois and Kilkenny judged blind (28 December).** All 622 published from the 14
books without a verdict (13 fresh reviewers, seed 20261228; `tmp/verdicts/offaly_laois_kilkenny/`):
**85.4% right** (82.4% to 87.9%), 16 wrong (2.6%, 1.6% to 4.1%), 65 doubtful, 10 index or
unknown. The 16 are off the map: 7,348 publishable, 7,142 published, 206 held back in all.

| Book | Judged | Wrong | Doubtful |
|---|---:|---:|---:|
| Cooke, Birr | 255 | 3 | 34 |
| Carrigan, Ossory vol. 3 | 233 | 6 | 8 |
| O'Byrne, Queen's County | 96 | 3 | 20 |
| the eight others | 38 | 4 | 3 |

The wrong are scattered: a larger place that misses 5, a town elsewhere 4 (Clonmacnoise at
Cloyne ×2, Tulla at Clare's for Ballyadams's), a wrong landmark 2, abroad 2 (Whitehall in
London ×2), a namesake in the book's counties 2, a county as a town 1. None is 1% of the
batch. The doubtful are mostly one cause, the larger place missing (46 of 65): 41 of them a parish's 3 km
circle, 23 at Clonmacnoise, whose monastic site lies about 3 km from Logainm's point for the
parish, on the rim: reviewers called 22 of the 46 there right, 24 doubtful. Doubtful stays on
the map.

The tiers held less well on books they were not drawn from: A 1.7% wrong of 354 (0.6% on the
books before), B 4.0% of 224 (5.1%), C 2.3% of 44 (9.6%). They still order A below B, but C,
only 44 (townlands and parishes), had 42 right. A new book is judged in full, not by tier. All verdicts on current
marks: 5,731 judged, 90.5% right, 3.6% wrong; 1,617 published never judged, none from these
books.

**Doubtful off the map, and the rest judged (28 December).** A story judged doubtful now
leaves the map too, as one judged wrong does, until a step moves it (`Verdicts::HELD`): 319
on the map were doubtful, 153 for other causes, 82 for a circle that may miss the spot (where
reviewers split, as at Clonmacnoise, above), 29 for the landmark. Then the 1,617 published stories never judged, all of tier A from the books read
before Offaly, Laois and Kilkenny (33 fresh reviewers, seed 20270101; `tmp/verdicts/unjudged/`):
**93.2% right** (91.9% to 94.3%), 33 wrong (2.0%, 1.5% to 2.9%), 76 doubtful, 1 unknown. Tier
A again ran above the 0.6% its first measure gave. The wrong by cause: a town elsewhere 13
(0.8%; city_elsewhere 11 of 223 so judged), a larger place that misses 12 (0.7%), a county as a
town 4, other 4; none 1% of the batch. Worst books: Woods' Annals 10 wrong of 172, Flood's
Enniscorthy 6 of 171, *Boyne and Aghrim* 4 of 57.

Every publishable story now has a verdict on its mark: 7,348, of which 6,693 right (91.1%),
239 wrong (3.3%), 395 doubtful (5.4%), 21 index or unknown. The map shows 6,714: the right and
the 21. A new book's stories are judged before they are trusted; a story a step moves comes
back to be judged again.

## The page quotes what the phone says (encounter-v6, 1 January 2027)

A story's page showed the model's cut of the book: of 6,714 published, 2,441 quotes started
mid-sentence and 1,165 held a misreading the phone already corrected. It now shows the
phone's words, the whole sentences as step 11 corrected them, and says when they were
corrected; the 104 whose sentences run past 150 words keep the cut. The paragraph "In the
book" is left out where it is only the quote (995); the whole passage, as scanned, stays.

Two changes to the words, neither touching what steps 10 and 11 read, so no band or mending
went stale:

- **Footnote marks** after a stop are left out ("no traces.t", "Kilkenny.1"): 69 in 66
  stories, each looked at, all footnotes.
- **The summary is said** though the book's words repeat it, when they open with "he" or
  "they" and no name, and the summary has a name they lack: 455 of the 6,479 the phone can
  say, 24 words more at the median. Of 30 looked at, nearly all named who was meant. Another
  289 open so and the summary adds no name the dictionary does not take for a word (Warren,
  Logan) or none at all ("The Baron built the Castle of Sligo").

**encounter-v7 names the book** (1 January 2027): "From The battle of the Boyne, by Demetrius
C. Boulger, published in 1911:", in place of "As Demetrius C. Boulger wrote in 1911:". The
year is a book's publication, not its writing: *The Leadbeater Papers* (177 stories) came out
in 1862, 36 years after their author died, and Carte's *Ormond* in 1851, 97 years after. A
title is cut to what a listener can take in (`Book#spoken_title`); all 79 published were read.
7 words more at the median. Steps 10 and 11 do not read it: nothing went stale.

## Thin stories off the map (encounter-v8, 1 January 2027)

A story step 10 rates a dry record (2) or not a story (1) is now kept off the map and the
phone (`Rating.on_the_map`), as is one not rated yet; steps 10 and 11 read `Story.trusted`,
the stage before, so a new book's stories are rated before they are shown and a thin one can
be rated again. Nothing is deleted. The 235 the phone cannot say are not rated, and stay.

Of 6,714 on the map 2,396 go (2,182 and 214), 4,318 stay: 918 places of 1,138, 78 books of 79,
every county. The worst hit are the diocese and parish histories: Meath 1,375 → 739, Offaly
319 → 167, Dublin 2,115 → 1,511. All three bands were under 3 for 1,764; for 632 one of the
three was not, and the middle one decides. Blind reviewers agreed with the model on this split
for 87% (rate-v2, above), so some hundreds of stories are on the wrong side of it, one way or
the other.

Six drives, a position every 5 seconds at 65 km/h (Dublin to Trim, Drogheda to Trim, Ringsend
to Bray, Bray to Glendalough, Mullingar to Athlone, Gorey to Wexford; 210 minutes):

| | Stories | Good story or set piece | Worth a mention | Thin | Longest quiet |
|---|---|---|---|---|---|
| Before | 124 | 88 | 23 | 13 | 7.8 min |
| After | 114 | 91 | 23 | 0 | 12.3 min (to Athlone, 7.3 before) |

## The map where it is crowded (1 January 2027)

Inner Dublin was solid green. Its 178 marks (928 stories) are mostly circles, and a mark's
centre there is inside a median 26 others, at every zoom from 11 to 17: circles are as wide as
the doubt, so they grow with the map, and 26 fills of 18% are 99% green. Grouping close marks
alone left the haze in the city, so a circle was drawn only for a place chosen; then for none,
for it crossed a dozen places it said nothing of, and the hollow mark and the panel's
"somewhere in the parish" already say it. A story's own map still has its circle.

A first version zoomed in on every bubble until its marks parted. It lost the reader: the 39
stories at Finglas and its church, 150 m apart, became two small marks alike at street level,
37 stories and 2. Stacks are common (482 of 1,094 marks have more than one story, 35 more than
20) and no zoom parts them, so a mark keeps its number, and a
bubble zooms in by 2.5 levels at most and never past 16; one of six places or fewer tells its
stories beside the map as well, goes no closer than 14, and from zoom 13 leaves the map where it
is: four clicks from the 834 stories round Dublin to the Castle's 64.
At 27 zooms, 5 to 18, every mark is in one group, no two touch, and no label covers a mark or
another label. Labels first came on at zoom 13 everywhere, late for open country; now a mark with
two others or fewer within 120 pixels has its label from zoom 8. In a desktop view that is 15
of 17 marks in the fields round Galtrim at zoom 12 and 8 of 45 at 11, 6 of 7 in Connemara at 9,
and in Dublin 3 of 72, out by the coast, at 12 and none at 11. A third line, the year its
story's book was published, makes a label 14 pixels higher: at zoom 13 round Dublin 81 fitted
of 101. So a label with no room for its year goes without: 99 fit, 81 of them with it, and over
all Ireland 777 of 781, 744 with it.

With all Ireland in view the bubble at Dublin held 3,046 stories, Meath's 739, Louth's
239 and Kildare's 201 among them, and those counties looked empty: from zoom 6 to 8 each
county has its own, of 32, moved 5 pixels at most at zoom 6.5 to clear a neighbour and 15 at 6.
The front page is 378 KB for 1,047, the stories being asked for as they are
wanted. A redraw takes 34 to 98 ms at a quarter of the laptop's speed, as on a slow phone (18
to 35 before, when marks were only resized).

## One telling, wherever you are (encounter-v9, 2 January 2027)

The phone's voice is to be replaced by recordings, each paid for once and kept, so what is said
of a story can no longer depend on where the traveller is: "Ahead, somewhere in Trim." is now
"Somewhere in Trim." The direction stays on the phone's screen, where it moves with the
traveller. Anything said is now paid for, so its marks were put right first (`Punctuation`): of
4,083 tellings 1,025 changed, and no letter or digit of any but the numbers and letters of
footnotes, in brackets, in 52 ("in 1806 (1).").

- **Quotation marks** were straight in 807, curly in others, with a space on the wrong side, and
  did not pair in 325. All are now curly and pair. One that runs on past the sentences is closed
  at their end, one round the whole of them is left out, and where an old newspaper opened every
  line with one, those inside go. A few that the scan lost or misplaced are paired in the wrong place
  ("“a” party of rapparees"); single ones, 50 with a stray space, are left as they are.
- **67 are no longer said**: a sign, or letters that are no word, in the middle of them ("13t>0",
  "ParUament", "a:::in:ea"), or a footnote's letter alone. They stay on the map. The check is not
  asked by step 10: a story it does not rate is shown, so a thin one would have come back.

4,016 are said, in 1,732,061 characters.

**encounter-v10 puts the openings right** (the same day), since they too are to be recorded: 140 of the
4,318 published are reworded, each kind looked at. A landmark named as its place is, is named
once ("At Fore in Fore", 19 stories); a name said with "the" has it ("At the Yellow
Steeple", by its first words or from a list, `PlaceName`); and the records' notes go ("Castleinch
Castle (site of)", "Kilkenny Castle, Kilkenny City in Kilkenny"). Logainm's double names are
left ("Birr or Parsonstown", 89 stories).

## A recorded voice (record-v1, 2 January 2027)

The iPhone's own Irish voice, Moira, is a basic one. ElevenLabs' v4 was chosen over it, with
the library voice Beckie, heard side by side on five stories. Measured so far:

- **Cost.** 0.4 credits a character on those five and on 107 place names, 1,882 credits in
  all. Its price list says 1, so the rate may not last: `RecordStories` stops if a reading
  costs a fifth more. At that rate Meath's 664 readings still to make are 109,000 credits and
  all 3,977 are 685,000, about $113 on the Pro plan.
- **Words.** A speech recogniser heard nothing skipped or added in the five. On the place names
  it differed most at Duleek, Dowth, Knowth, Mellifont, Killeagh, Donore, Ticroghan, Ardbraccan
  and Tlachtgha; some of that is the recogniser's own doing, so they are to be judged by ear.
- **Length.** 22 to 43 seconds a story, 2.2 to 2.8 words a second. The quiet after a story now
  goes by its recording's own length.
- **On the phone**, in the simulator and from this machine: the recording was heard a quarter of
  a second after the story was chosen, and ran its full 24.4 seconds; Pause cut another short at
  once; a story with no recording was said by the phone. Not yet tried: a real iPhone, locked, on
  the road, over a mobile signal, or with music playing.

## Stories told whole (stretch-v1 to v3, 2 January 2027)

The phone read the sentence or two around a story's quote. Of 4,016 stories it could say, 3,535
(88%) were only part of their paragraph: 44 of the book's words at the median, from a paragraph
of 168. Reading out the whole paragraph is no answer: 42% hold another story too, and of 14 read
it suited about 5. So step 12 has the model choose which sentences tell the story, by number.

- **Trial**, 41 stories, $0.21: of 40 drawn at random 21 grew, from 38 words to 99 at the median,
  and 19 had nothing more to tell.
- **Meath**, 739 stories in 472 passages: 735 chosen, 4 failed (two choices broke a rule, two
  answers ran out of room). 401 grew by 8 words or more, from 44 to 116 at the median; over all
  735, 44 to 75. 110 of those said are over 150 words, a minute; none is over 250.
- **What can be said.** Once proofread (step 11), no story that could be said before was lost, and
  84 that could not be now can: a garbled word beside the quote had stopped them. 57 still cannot.
  25 stop short of their last sentences, at a word nobody has vouched for.
- **Cost.** $4.20 to choose, 64 or so passages asked twice over (below), and $0.47 to proofread:
  more than the $3 first estimated, as the model thinks longer the more stories a passage holds.
  The other 2,136 passages of the country would be $16 to $19, and $3 or so to proofread and rate.
- **Where it stops short.** 121 stopped where the next sentence is another of our stories. About a
  third of 12 read had lost their ending by it. Asked again, and told that what came of a story
  belongs to it, the model went on in 2 of 87. So `StretchCheck.onward` goes on by rule, where the
  next story opens by pointing back ("Their reverend leader was taken"): 12 stories, all read. An
  ending that opens on a name or a date is still missed ("Mass was in the interim celebrated in a barn").
- **Read through**, by the one who built it and not blind: of 10 drawn at random from those that
  grew, 8 tell their story better. Two do not: the Synod of Kells is now mostly a list of
  bishops' sees, and Father O'Reilly's has a footnote run into it.
- **Not done yet.** Meath's ratings were given on the shorter words; about 1,150 bands are to be
  asked for again ($0.14 to $0.27). Nobody has heard a long one in a car.
- **Recording** grows with the words, by half: Meath is 427,000 characters, about 171,000 credits
  or $28; the whole country would be about $170, not $113, if the rest grows as Meath did.

### A tower's whole story (stretch-v4, 2 January 2027)

The Maiden Tower's story ran from its "old stories" to the maiden's death: 147 words. The book
first says what the tower is, and after goes on to a recluse who lived on top of it and to its
name. The recluse is a story of ours too, at the same place; the phone tells one story of a place
on a journey, the best first, so she would never be heard. 38 of Meath's 735 stop like that.

So step 12 is now told which of the passage's stories share the place, is asked to start where the
book says what stands there, and may take 350 words. Its prompt had also ended by listing the
passage's other stories as "not to be told here", against its own instructions: likely why only 2
of 87 went on when asked again. That is gone.

Tried on 20 stories, $0.16 with proofreading: two asked for, 6 that stopped beside a story of their
place, 6 at a landmark, 6 at random. Read by the one who built it, not blind.

- 9 grew and 11 stayed. Of the 9, 5 are clearly better: the Maiden Tower (147 to 332 words),
  Mageoghegan's horses (29 to 231), the Paschal fire at Slane, the de Lacys at Trim, and Fingal's
  muster at Tara, which now says what became of him.
- 4 are mixed: Dunmoe Castle and the abbot's monument at Navan stop at a footnote's mark the scanner
  left ("It was f Transactions"), so Dunmoe opens on a sentence that makes no sense alone; Our Lady
  of Trim has 190 words of the Reformation before it; Father O'Reilly's is still muddled.
- Of the 6 that stopped beside a story of their place, 4 went on, and 2 rightly did not: the next
  entries of Trim's and Duleek's annals are other matters.
- The higher limit lets one story be said that should not be: the surrender of Bective Abbey, 337
  words of acres and cottages. It was too long to say, so has no rating. **Step 10 must be run after
  step 12 and before any of this is pushed.**

### Meath told whole (stretch-v5, 2 January 2027)

The Maiden Tower (2 min 10) and Mageoghegan's horses (1 min 38) were read, and heard in Beckie's
voice, and judged excellent: they are the standard. All of Meath was then done that way. v5 is
v4 that also asks again of a run through a sentence a footnote broke (a lone letter before a
capital, "It was f Transactions": 8 found in 735, all 8 real).

- 719 of 739 stories were chosen for again; 19 keep their earlier choice, the new one having run
  past 350 words or the model having run out of room; 1 has none. 176 grew on the morning's
  choice, from 90 words to 208 at the median, 38 shrank, 488 stayed.
- Of 12 drawn at random from those that grew, 7 are better and 5 only longer (a letter in Tudor
  spelling, a scholar on his sources), read by the one who built it, not blind.
- **Rated again on the words now said** (step 10), 54 of 740 left the map: synods, funerals, leases,
  who built which chapel. In 42 of them it was the longer words that lowered it. Read through, most
  are right: the quote had named an event, and the book then tells nothing of it.
- **Thin stories.** 231 of Meath's, off the map, were run by mistake: a script read `Story.trusted`
  where the task reads `Story.published` (about $0.60). 96 grew; 73 of them say something no story
  on the map says; rated again, 12 came back, one to the top band, the Battle of the Hill of Tara
  (5, 5, 5). So 1 in 20 of thin stories is worth having for its longer words. 400 of Meath's are not tried.
- **Now**: 698 on the map at 141 places (740 at 151 before); 648 the phone can say, 80 words at the
  median (43 before), 158 over a minute, 55 over 250 words. 139 are in the top band, 147 words at the median.
- **Still wrong.** Footnotes printed mid-sentence across a page: Father Clarke and the
  priest-hunters, one of the best, stops before Ludlow's answer because of one. Two stories of Navan
  Abbey open on 150 words of acres, all one sentence with the quote. Both are the scan's, not step 12's.
- **Cost**: $5.55 for the round with the mistake in it. Recording Meath as it stands: 475,000
  characters, 190,000 credits, about $31; the top two bands alone, 314 stories, 114,000 credits, about $19.

### Kept for later: saying which way the place is

What was said, until encounter-v8 (commit `b4dc608`, `Encounter::LEAD_INS` and `#placing`), was one
of three openings before "somewhere in Trim" or "at Trim Castle in Trim":

| Said | When | `relation` |
|---|---|---|
| "Around here," | inside the mark, with the phone's own accuracy added to its radius | `here` |
| "Ahead," | moving (3 m/s or more, with a course), and the mark within 45° of it | `ahead` |
| "Nearby," | anything else: standing still, or the mark 45° to 100° off; past 100° is behind, not told | `nearby` |

`relation` is still worked out and sent, with the distance and bearing, and the phone still reads
`lead_in` and `side`, sent empty. dark_drive said more, in `app/services/narration/lead_in.rb`: the
side ("Coming up on your right."), how far off the road ("a few hundred metres from the road"),
and what was passed ("Just passed, on your left."), two or three ways of each, taken in turn, and
none for a place too vague to point at. No drive here has measured whether a side is right.

To bring it back beside recordings, record each opening once, as its own sentence ("Ahead."),
and have the phone play the one for `relation` before the story: no story need be recorded
again. Against it: it is true when the story is sent, and may not be by the time it is heard.

## Step by step

Nothing measured yet. To fill in once the books are read and checked by hand:

| Step | Measure | Value |
|---|---|---|
| ExtractStories | stories per book; quotes found; place names found in the book | |
| LookUpPlace | stories whose right place is among the candidates | |
| ChoosePlace | stories whose right place was chosen, when it was a candidate | |
| PinPlace | stories pinned at the right precision | |

## Wrong pins, by cause

| Cause | Count | Examples |
|---|---|---|
| 1. Extraction took the wrong words for where | | |
| 2. The right place was not a candidate | | |
| 3. The wrong candidate was chosen | | |
| 4. The point is coarser than the story | | |
