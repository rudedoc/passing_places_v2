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
