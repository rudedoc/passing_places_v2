# CLAUDE.md

Read [README.md](README.md) first: the thirteen steps, how to run them, and the plan.

## Keep it small

- One step, one class in `app/steps`, one `call`, under about 150 lines. A step reads the
  previous step's output and writes its own table. It saves failures and "none" outcomes
  too, with a reason a person can read.
- Every step's output has a page. A new output needs a page before it is trusted.
- No new step, table, source or gazetteer until the findings show it is needed. Improve
  only the step that measurement shows is worst.
- Change a step's behaviour → bump its `VERSION`, so old and new outputs can be told apart.
- A wrong pin found is judged, not fixed one by one: a story judged wrong or doubtful
  (`db/verdicts.tsv`) is off the map until a step moves it. Change a step's rules only when one cause is 1% or
  more of a batch judged blind, and measure the change first. Read books about counties;
  books about all of Ireland are left aside: they place worst (decided 27 December).
- Rake tasks run the steps, in the foreground. No background jobs until they are needed.
- Two documents: README.md (what and how) and FINDINGS.md (what was measured).

## Rules

- Never place a story more precisely than its book supports. A town's point is not a site in it.
- Generated text is never evidence. A quote, place name or larger place counts only when
  it is found in the book (the `*_found` checks); a name the book does not contain is not
  looked up (plainer forms and respellings of one it does contain are, and today's name of a
  town whose old name it contains: Kingstown, Dún Laoghaire).
- Sources are books only. Logainm says where a place is, and is asked first. Inside the
  place it gives, the Sites and Monuments Record and OpenStreetMap may give the point of a
  landmark, building or street the book's own words name: a castle, church or bridge, or
  by its name, an old name or its initials (the G.P.O., Sackville Street), even where the
  place is only a county (FindLandmark, decided 17 December). Only when Logainm has
  nothing by the book's names may OpenStreetMap say the name is in the book's county, and
  Logainm still gives the county (LookUpPlace). OpenStreetMap may also say a book's name is
  an old name of a town; Logainm is then asked for the town by today's name, and must have
  it within 2 km of OpenStreetMap's (LookUpPlace, decided 18 December). They never choose a
  place over Logainm's.
  Wikidata adds context to a chosen place, joined by its
  Logainm id, never by name, and is never evidence of where a story happened (decided 16
  December).
- A book being on the web does not license it: `books.rights_status` decides. Dúchas stays out.
- Name the model, provider and estimated cost before any spend (`bin/rails pipeline:price`).
  The model is GLM 5.2 via OpenRouter, DeepInfra only, zero retention, no fallback. The voice
  is ElevenLabs v4, Beckie (`bin/rails pipeline:record_price`), its key on the laptop only.
- Tests never call the model, the voice, Logainm or Wikidata: stub them (see `test/test_helper.rb`).

```sh
bin/rails test
bin/rubocop
```
