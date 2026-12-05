## Context

- The Model picker in Settings > AI Provider offered a fixed list per provider plus a Custom field; kiro-cli was read with `--list-models --format json`.
- `normalized()` already moved an untouched previous default to the current one, and launch writes a changed value back to the file.
- `kiro-cli chat --list-models` prints a table: a heading, then `[* ]<id>  <rate>x credits  <description>` per model.
- Bedrock's control plane (`bedrock.<region>.amazonaws.com`) serves `GET /inference-profiles`, paged by `nextToken`, signed with SigV4 for the `bedrock` service.

## Goals / Non-Goals

**Goals:**

- Opus 5.5 by default on both providers, and an untouched old default follows.
- The picker lists what the provider offers today, and never stalls or empties when it cannot.

**Non-Goals:**

- Live listing for the Anthropic direct API: its Models API needs the key first, so its list stays curated.
- Checking that a chosen model is enabled for the account; Bedrock lists system profiles, not model access.
- Changes to the AWS profile field or other provider rows (other workers own them).

## Decisions

### Parse the kiro-cli table, not its JSON

The owner asked for the documented table output.
A row needs an id, a rate column starting with a digit, and a description, split on two or more spaces or a tab; every other line is skipped, so a heading, a notice, or a blank line never becomes a model.
Each model reads by its alias, the name kiro-cli shows and the one passed to `--model`.

### One Bedrock option per model, `global.` first

`ListInferenceProfiles` returns the same model under several geographic prefixes.
Only active Anthropic Claude profiles are kept, grouped by the id after the prefix, preferring `global.`, then `us.`, then the first listed.
Built-in models lead in built-in order so the default heads the list; the rest follow by label, descending.
At most 20 pages are followed, so a server that repeats a token cannot loop.

### Sign the query string

`AWSSigV4` signed an empty query.
It now signs the URL's query in canonical form, and `canonicalQuery` builds the same string for the request URL, so the sent query is exactly the signed one.
The AWS `get-vanilla-query-order-key-case` vector pins it.

### The list lives on the settings model

`SummarizationSettingsModel` holds the last listing with the key (provider, AWS profile, region) it was loaded for.
Settings shows it only while that key is current, so a provider or profile change shows the built-in list at once and a late result for an old key is dropped.
The view starts `refreshModels()` in a `.task` keyed on the same key; the listing itself runs in the `ModelDiscovery` actor, off the main actor.
Alternative: view `@State`.
Rejected: the behavior could not be tested without a UI host.

### Cache only success

`ModelDiscovery` caches a loaded list per key for the app run.
A failure is not cached, so reopening Settings retries after the user fixes a login or a permission.
Tests inject a `ModelDiscovery` so no test runs kiro-cli or calls AWS.

## Risks / Trade-offs

- A profile without `bedrock:ListInferenceProfiles` always sees the built-in list and the footnote; the Custom field still takes any id.
- kiro-cli could change its table; then the parser finds no rows and the built-in list shows with "kiro-cli listed no models".
