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
  "predictum"); Gilbert's 11.2% are Latin and 17th-century English ("deposeth", "sworne",
  "foote") with real misreads among them ("liis", "wliich"). Both are also just over the
  garble limit (3.6 and 3.8).
- **The *Statistical Survey of Meath* is damaged past what a loader can mend:** 30%
  unknown words and 59 garbled per 1,000.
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
