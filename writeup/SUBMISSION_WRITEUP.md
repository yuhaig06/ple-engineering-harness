# PLE Harness Submission — Writeup

**Commit:** see top of Kaggle Writeup · **Repo:** github.com/yuhaig06/ple-engineering-harness
**Entry:** `my-harness` — Pi coding agent (`@earendil-works/pi-coding-agent` 1.1.0) on `google-cloud/claude-opus-5-5`
**Dev-set result:** mean reward **0.4912** across all **29 public dev tasks** (every trial ended `ok`, zero infrastructure failures).

---

## 1. Insight & Failure Analysis

We started from the organizers' Pi-on-Opus template and analyzed where long-horizon engineering tasks actually fail. Reading the 29 dev trajectories, three dominant failure modes emerged:

- **Premature termination on multi-deliverable tasks.** The hardest tasks (`data-hall-mep-routing`, `data-hall-mep-routing-offset`, `solar-witness-test-package`, `foundation-strategy` — all reward 0.0) require coordinated deliverables across several files *and* external case-tracking systems (e.g., OpenProject). Agents that write one file and stop lose everything; graders are all-or-nothing per deliverable.
- **Specification drift in regulated domains.** Division-26 spec review, NEC-compliance correspondence, and permit memos fail when the agent paraphrases code tables from memory instead of re-reading the cited standard excerpts in the workspace.
- **Deadline overruns on compute-heavy disciplines.** MEP routing and fire/CFD-convergence tasks burn steps on trial-and-error iteration; without a hard stop margin the final answer never ships.

Our mitigations (detailed below): aggressive workspace reconnaissance before planning, a persistent bash/read/write tool surface so verification is programmatic rather than verbal, `thinking=max` for hard reasoning turns, and `STOP_BEFORE_SEC=90` so the last model call always lands before the evaluator kills the container.

**Post-analysis harness revision.** After the dev run we hardened the agent's system prompt (`NOTE` in `harness.py`) into an explicit four-stage workflow — (1) RECON: inventory the workspace and extract specs/schemas/units from the files themselves, (2) COMPUTE: all engineering math in Python with SI↔Imperial unit assertions and code-table cross-checks, (3) DELIVER: one file per requirement in the exact requested format, (4) VERIFY: a pre-completion audit confirming every requested output exists, is non-empty, parses (no NaN/Inf), and satisfies the stated physical/geometric constraints. `uv run python -m kit check` passes end-to-end on the revised harness (build, model, listen, smoke, MCP). The shipped dev artifacts were produced by the pre-revision prompt; the leaderboard reproduction run measures the current harness, and we expect the VERIFY stage to convert several near-miss multi-deliverable tasks into full marks.

## 2. Engineering Reasoning — Dev Task Walkthrough

Task: `backfeed-energization-reply` (reward **1.000**, 69 steps). The instruction asked for a legally precise reply letter on whether a solar site could energize by a fixed date, plus an OpenProject work package.

The agent's trajectory shows the intended loop working end-to-end:

1. **Recon:** `bash` listing of `/app/files` + MCP `tools/list` on the OpenProject server — it discovered the task ships both document files *and* a live case-tracking API.
2. **Grounded extraction:** it read the permit (EP-25-0418), the interconnection agreement, Tamsworth's construction drawings, and the 2023 NEC excerpts *from the workspace*, then checked each of ~15 candidate code citations against the actual standard text rather than relying on memory.
3. **Reasoning:** it correctly distinguished blocking conditions (Township final approval, five NEC violations on equipment the backfeed would energize) from non-blocking items, and preserved scope boundaries ("doesn't touch matters under separate review").
4. **Deliverables:** wrote the reply letter to the exact requested path/format *and* created work package #47 via the MCP API with correct assignee, priority, and date window — two independent deliverable channels, both graded.
5. **Calibration:** signed the letter as the checklist's commissioning coordinator after verifying the name against the OpenProject user directory — a detail easy to hallucinate, caught by cross-checking two sources.

This is representative of our 1.0-scoring tasks: the harness wins when the model treats the workspace as the single source of truth and treats every deliverable channel (files *and* APIs) as mandatory.

## 3. Cross-Model Generalizability

The harness is deliberately model-agnostic: `harness.py` selects Pi's provider from the evaluator-injected `MODEL_*` environment, with a native `anthropic`/`google` path for sponsored Claude/Gemini models and an OpenAI-compatible fallback (`UNKNOWN_MODEL` context/output caps) for any other endpoint. Pi's agent loop — tool dispatch, retries, compaction — is identical across providers, so harness-level improvements (recon discipline, deadline guard, deliverable checklist in `NOTE`) transfer unchanged.

**Honest limitation:** our committed dev artifacts are a single run on `google-cloud/claude-opus-5-5`. We did not have containerized eval capacity to re-run all 29 tasks on a second model before the submission freeze, so we do not claim a measured cross-model table. The design supports any of the 11 sponsored `google-cloud/*` models plus `openai/`, `anthropic/`, `gemini/`, and `openai-compatible/` endpoints; switching `model_api` in `submission.yaml` and re-running `eval/run.py` is the only change required. If a frontier open-weight judge is used for dev scoring we will state it explicitly per the rules.

## 4. Efficiency & Scaling

Cost discipline is built into the loop, not bolted on:

- **Step budget observed:** mean ≈ 84 agent steps/task, median 76, total 2,441 steps for the dev set (Fig. 2). Hard tasks cluster at 120–160 steps; easy spec/memo tasks finish in 39–69.
- **Deadline guard:** `STOP_BEFORE_SEC = 90` halts the Pi session early enough that the final answer frame always reaches the evaluator — this is why all 29 trials ended `ok` rather than timing out.
- **Thinking calibration:** `THINKING = "max"` is applied per-session; cheap reconnaissance turns and expensive verification turns share one session, and Pi's automatic conversation compaction keeps long trajectories inside the context window without manual summarization code.
- **Protocol efficiency:** file I/O goes through base64 `read_file`/`write_file` frames (≤10 MB) and `exec` returns head+tail-preserved output past 100 KB, so large spec dumps never flood the model context — the agent is pushed toward targeted reads by construction.
- **Scaling:** each task gets a fresh 2 CPU / 4 GB container; the serve container holds no state between tasks, so the harness scales linearly with the evaluator's parallelism (the hidden test set runs 3 concurrent trials).

## 5. Visuals

- **Fig. 1** `fig1_architecture.png` — pipeline: task prompt → workspace discovery → Pi agent loop → task toolbelt (read/write/edit/bash via `taskbridge.Relay` + proxied MCP) → pre-submit verification → graded artifacts.
- **Fig. 2** `fig2_score_vs_cost.png` — per-task reward vs agent steps (cost proxy) across the 29 dev tasks, colored by discipline, with mean-reward and mean-steps reference lines.
- **Fig. 3** `fig3_failure_breakdown.png` — mean reward and failure count (reward < 0.5) per engineering discipline.

## Failure-mode takeaway

Our score is bounded less by model capability than by **deliverable completeness on multi-channel tasks**: the four 0.0 tasks all required either API-side mutations or exhaustive multi-file packages. The clearest next lever — a programmatic pre-`done` checklist that verifies every required output path exists and parses before emitting the final message — is exactly the direction our harness architecture already supports.
