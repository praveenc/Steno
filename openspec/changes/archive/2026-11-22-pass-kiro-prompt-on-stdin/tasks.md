## 1. Spec

- [x] 1.1 Rewrite "Local kiro-cli summarization provider" in the `transcript-summarization` delta with the standard input rule and two scenarios
- [x] 1.2 `openspec validate pass-kiro-prompt-on-stdin --strict`

## 2. Reproduce and verify the interface

- [x] 2.1 Show that a 1,100,000 byte argument fails with `E2BIG` and that 2 MB through standard input reaches `/bin/cat`
- [x] 2.2 Live: a one-line prompt piped to `kiro-cli chat --no-interactive --agent steno-summarizer` with no positional input is answered

## 3. Tests first

- [x] 3.1 `SubprocessRunner.run` with 2 MB of input to `/bin/cat` returns the same 2 MB; watch it fail to compile
- [x] 3.2 A child that exits without reading 2 MB of input returns its own result and Steno is not killed
- [x] 3.3 `KiroCLIProviderTests`: the prompt, including the transcript marker, is the runner's input and no argument contains the marker

## 4. Code

- [x] 4.1 `SubprocessRunner.run` takes `input: Data? = nil`; when set, standard input is a pipe written on its own queue with `F_SETNOSIGPIPE`, then closed
- [x] 4.2 `KiroCLIProvider.runProcess` closure takes the input; `summarize` passes the prompt there and drops it from the arguments
- [x] 4.3 `ModelCatalog.options` passes no input
- [x] 4.4 Fault-inject: putting the prompt back in the arguments fails 3.3

## 5. Verify and ship

- [x] 5.1 `Scripts/swift.sh build -Xswiftc -warnings-as-errors` and `Scripts/swift.sh test` pass
- [x] 5.2 No em dash or en dash in any touched file
- [x] 5.3 Archive the change and commit
