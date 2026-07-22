## 1. Subprocess timeout

- [x] 1.1 Add a `timeout` parameter (default 180s) to `KiroCLIProvider.runProcessDefault` and terminate the child if it exceeds it, resuming the continuation exactly once with a timeout error
- [x] 1.2 Add the same bounded-timeout behavior to `AWSCredentialResolver.runProcessDefault`
- [x] 1.3 Guard the continuation with a single-resume flag so a natural exit and the watchdog cannot double-resume

## 2. Queue dedup

- [x] 2.1 Track the running job's URL in `SummarizationCoordinator` and skip enqueuing a transcript already running or already in `pending`

## 3. credential_process tokenization

- [x] 3.1 Add a pure shell-style tokenizer (whitespace split honoring single and double quotes) and use it to parse the `credential_process` command instead of `split(separator: \" \")`

## 4. Tests

- [x] 4.1 A process runner given a child that outlives a tiny timeout throws a timeout error rather than hanging (use a real short-lived vs sleeping command, or the injectable seam)
- [x] 4.2 Enqueuing the same transcript twice runs the pipeline once (assert a single provider call / single note write)
- [x] 4.3 The tokenizer splits quoted paths and quoted arguments correctly; unquoted input is unchanged

## 5. Verify and ship

- [x] 5.1 `swift build` and `swift test` green on the host
- [x] 5.2 Sensitive-file check, then commit inside the git-ops container with a conventional message
- [x] 5.3 Archive the change and update STATUS.md
