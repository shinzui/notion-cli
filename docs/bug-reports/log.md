# Bundle Update Log

## 2026-10-13
* **Update**: Fixed BUG-3 in 323c910 through ExecPlan 53: response IDs/types and true/false/missing relation completeness pass fixtures; live 26-entry relation matches direct API with 25 references and has_more true; Cabal/Nix each pass 394 tests; scratch database trashed.

## 2026-10-12
* **Update**: Fixed BUG-2 in cc0f871: process-wide typed NotionError boundary verified by process, HTTP, and live rejection probes; no response metadata or backtrace, exit 1, and page edit exits 2/3 preserved.
* **Update**: Fixed BUG-1 in cc0f871: email/UUID create and set resolution, complete users pagination, local rejection before writes/uploads, and clearing verified by regression fixtures and disposable live probes.
* **Update**: Linked BUG-1 and BUG-2 to ExecPlan 52 and BUG-3 to ExecPlan 53, each with its own Mina intention; reports remain open pending implementation and acceptance.
* **Addition**: BUG-1 reports that people `--prop` values reject the emails shown in `ntn help pages`.
* **Addition**: BUG-2 reports that Notion API errors from `ntn page set` escape as uncaught exceptions with response headers.
* **Addition**: BUG-3 reports that `--json` output drops each property's `type` and `id` and the relation `has_more` flag.
