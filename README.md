# Nik0tin

Nik0tin smokes for your children.

**[Explore the interactive map](https://claude.ai/artifact/A6QedMwAnpJQFxekY3x5d7)** to see how it all fits together, in plain English.

## Run locally

```sh
bundle install
bin/rails db:prepare
bin/rails server
```

Open `http://localhost:3000`.

## Anthropic chat

The chat loads the key automatically from `~/.secrets/anthropic-api-key`. You can also override it with an environment variable:

```sh
export ANTHROPIC_API_KEY="your-key"
export ANTHROPIC_MODEL="claude-sonnet-4-6" # optional
bin/rails server
```

If the key is missing or the API request fails, the chat uses the local persona fallback.

## Cost limits

- Opening the page never calls Claude directly. Visitors share an opening cloud that is refreshed in
  the background at most once a day.
- `VISITOR_ACTION_LIMIT` (default 20) caps chat, lobbying, cloud clicks, and pack loads per visitor
  every 10 minutes.
- `ANTHROPIC_DAILY_CALL_LIMIT` (default 500) caps paid calls for the whole site per UTC day.

Past either limit everything still works, using canned lines. Counts live in the Rails cache, which
is kept on the persistent disk in production.

## Storage

Related cloud modes are saved in SQLite: up to three sets per phrase and suffering level, shared by all
visitors. The first click on a phrase waits for Claude; later clicks are
served from what is saved while the remaining sets fill in the background. The running totals on `/metrics` are in the
same database. Locally that is `db/development.sqlite3`
(run `bin/rails db:migrate`). In production the database and the Rails cache live in `DATA_DIR`
(default `/var/data`, Render's persistent disk), and migrations run when the server starts. 

First names a visitor types are swapped for a deliberately wrong pronoun when a reply is shown.
Chat questions and replies are saved there too, per suffering level. A repeated or reworded question
(matched by meaningful words in `QuestionKey`, so opposites never match) gets the original reply back with "asked and answered" in front, up to three times, and then Claude is
asked afresh, and unused ones expire after 30 days. A message is only saved when every word is listed in
`config/chat_safe_words.txt` or is a single first name, so full names, credentials, numbers, and anything else personal are refused by default.

## Cache metrics

The `GET /metrics` endpoint reports exact cache hits, fuzzy cache hits, Anthropic API calls,
API failures, local fallback usage, and estimated API expenditure avoided.

The avoided-expenditure estimate uses `ANTHROPIC_ESTIMATED_COST_PER_CALL_USD`, which defaults
to `0.01` USD per avoided API call. The estimate is a planning figure, not billed usage.

The main page includes a restricted persona-status panel: Nik0tin is deeply closeted and
never admits being gay. Metrics endpoints are limited to cache and Anthropic usage.

## Suffering cloud

The main page shows the session-scoped suffering cloud. Selecting a mode drills into it: the mode is
moved to the upper left and the rest of the cloud is replaced by modes related to it, generated
by Anthropic. Selecting one of those goes deeper. Loading Camel climbs back out.

The cloud state is stored in Rails cache under the browser session scope. The
`CloudStateStore` interface is intentionally separate from the domain/service logic so a
database-backed shared cloud can replace the session store later without changing the UI.

The strongest three active modes are passed to chat as faint tonal context. They are ignored
unless naturally relevant and are never explained as an influence on the response.

Each non-Camel cigarette load increases the cloud's suffering intensity by one level, up to
five. Loading Camel resets the cloud to its baseline modes; the selected brand and intensity
persist for the browser session.

The level change is saved immediately, while cloud modes regenerate asynchronously. Direct-terminal
replies, including local fallbacks when Anthropic is unavailable, grow grumpier with each
suffering level. Anthropic responses are cached separately by level so a calmer reply is not reused
at a higher intensity.

## Lobbying

The lobbyist panel sends Nik0tin to pitch the Senator, the Surgeon General, or The View.
`POST /lobby` returns his pitch, the target's reaction, and how convinced they were (0-100).
Attempts are never cached, so each click makes one Anthropic call. Canned attempts are used
when Anthropic is unavailable. His suffering level sets
his approach, from polished professional (0) to total collapse (5), and each level worsens his odds.

## Acceptance criteria
  - it 'lives'
  - it 'smokes'
  - it 'suffers'
  - it 'has love waste'
  - it 'loads cigarettes'
  - it 'processes smoke'
  - it 'judges humanity'
  - it 'has purpose'
  - it 'guards for nil'
  - it 'performs date time math'
  - it 'is non-restful'
  - it 'recites works by William S Burroughs'
  - it 'tells and explains puns'
  - it 'prefers Camel and complains'
  - it 'reluctantly supports your lifestyle'
  - it 'fears how The View affetcs comedy'
  - it 'fears how The View affetcs smokers'
  - it 'heads anti-vape lobby'
  - it 'uses the pronouns smoker/sufferer'
  - it 'works as a cigarette lobbyist'
  - it 'lobbies a chosen target and reports how convinced they were'
  - it 'lobbies worse as suffering intensifies'
  - it 'prevents Zac from leaving'
  - it 'keeps Zac from being mistaken for anyone famous'
  - it 'keeps emphasized words and drops only the asterisks'
  - it 'mentions his own pronouns only when asked what they are'
  - it 'is deeply closeted, says so freely, and never admits it is gay'
  - it 'deepens suffering with each non-Camel load and resets it with Camel'
  - it 'gets grumpier in the direct terminal as suffering intensifies'
  - it 'says asked and answered when a question is repeated'
  - it 'gets visitors\' pronouns wrong'
