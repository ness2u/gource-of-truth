# Todo — Gource of Truth

- [x] Render a fresh 2026 video. Closed 2026-10-30 as already done: the "last known render 2026-01-11" was stale.
  `output/` holds ten 2026 renders, the latest `2026-10-20.mp4` (280 MB, 10-20 02:15), so the ledger's newer repos
  are in it. No new render was made for this row.
- [ ] Consider a periodic (monthly?) render via cron/k8s job. (Renders have been made by hand about monthly:
  03-22, 05-17, 07-18 to 07-20, 08-08, 09-01, 09-12, 09-18, 10-20.)

## Next week (from ness, 2026-11-02)

- [x] **Rendering update** (ness, typed to the TPM): settings that group files and show big projects; parallelism to cut the 15-20 min render.
  Done 2026-11-30 as the `projects` style (see audit). Grouping: colour by project, the project as the worker, subprojects,
  collapse depth, captions, legend. Speed: collapse cut a full-year render ~40% (848 s to 512 s on the same frames); true
  parallelism was not built (below).
- [ ] **Parallel chunked render** (open, needs a call). Gource is the whole bottleneck (single-threaded; bloom, llvmpipe threads
  and the x264 preset change little). `--start-date` starts from an empty tree, so chunks would need a primed log (every file
  alive at the boundary, added at a lead-in) and crossfades to hide the layout jump at each seam. ~N-fold faster, at the cost
  of a visible seam every chunk. `FPS=30` halves the frame count, which should roughly halve the time with no seams (not benchmarked).
- [ ] **Stable project colours.** Hues follow activity rank, so a project's colour can shift between monthly renders. Pin them
  in `got.conf` (e.g. `PROJECT_COLOURS="ipsa-agent=FF6E26 ..."`) if month-to-month consistency matters.
- [ ] **The `projects/` hub is crowded** at year end: ~20 repos sit close to their parent node because gource sizes a node's
  ring by its own files. Labels were moved off it (repo names ride the workers and the legend); the knot of small clusters remains.
