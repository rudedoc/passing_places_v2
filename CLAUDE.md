# CLAUDE.md

Read [README.md](README.md) first: the six steps, how to run them, and the plan.

## Keep it small

- One step, one class in `app/steps`, one `call`, under about 150 lines. A step reads the
  previous step's output and writes its own table. It saves failures and "none" outcomes
  too, with a reason a person can read.
- Every step's output has a page. A new output needs a page before it is trusted.
- No new step, table, source or gazetteer until the findings show it is needed. Improve
  only the step that measurement shows is worst.
- Change a step's behaviour → bump its `VERSION`, so old and new outputs can be told apart.
- Rake tasks run the steps, in the foreground. No background jobs until they are needed.
- Two documents: README.md (what and how) and FINDINGS.md (what was measured).

## Rules

- Never place a story more precisely than its book supports. A town's point is not a site in it.
- Generated text is never evidence. A quote, place name or larger place counts only when
  it is found in the book (the `*_found` checks); a name the book does not contain is not
  looked up.
- Sources are books only, and Logainm is the only gazetteer.
- A book being on the web does not license it: `books.rights_status` decides. Dúchas stays out.
- Name the model, provider and estimated cost before any spend (`bin/rails pipeline:price`).
  The model is GLM 5.2 via OpenRouter, DeepInfra only, zero retention, no fallback.
- Tests never call the model or Logainm: stub them (see `test/test_helper.rb`).

```sh
bin/rails test
bin/rubocop
```
