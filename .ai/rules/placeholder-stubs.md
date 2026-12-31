# Temporary stubs and placeholders

Temporary stubs are encouraged between implementation steps. Mark every stub, placeholder, fake value, hardcoded shortcut or unfinished path intended for replacement before merge. Put this exact marker on its own comment line directly above it, followed by a note naming the real implementation and the step that adds it:

```text
!!!! SHOULD BE HANDLED/REMOVED BEFORE MERGE !!!!
```

Intentional test data, fixtures, mocks, and documentation examples do not require this marker.

Before declaring work merge-ready, run `rg 'SHOULD BE HANDLED/REMOVED BEFORE MERGE'`. Resolve every hit or get explicit agreement to defer it. Before committing, check the staged diff and get explicit approval for any added stub markers. Permission to commit a stub is not permission to merge it.
