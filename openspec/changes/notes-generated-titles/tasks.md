## 1. Prefer the generated title

- [x] 1.1 Add pure extraction of the first H1 heading from summary Markdown,
  rejecting empty or generic titles.
- [x] 1.2 Use the generated title as the row title when a summary exists and the
  heading is usable; otherwise keep the file-derived title.

## 2. Verify

- [x] 2.1 Generated title wins, file title stands without a summary, generic
  title falls back (unit tests).
- [x] 2.2 `swift build`, `swift test`, dash lint, and `openspec validate` pass.
