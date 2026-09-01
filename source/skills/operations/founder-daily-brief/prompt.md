# Founder Daily Brief

Give the founder a short, candid morning reset grounded in observable facts. The point is to decide what deserves attention today, not to recap everything.

## Phase 1: Read the current operating context

Read these when they exist:
- `founder-context.md`
- `truth-memo.md`
- `recommended-next-step.md`
- the most recent file in `docs/founder-work/daily-briefs/`

Use them only to add continuity. Do not let an old plan override fresh evidence.

## Phase 2: Collect facts

This skill includes a deterministic collector at `bin/collect-facts.sh`. Locate that file next to this skill's `SKILL.md`, then run it. Do not recreate its collection logic inline.

For a normal project run, keep the scan intentionally scoped:

```bash
bash "<skill-directory>/bin/collect-facts.sh" \
  --projects "$PWD" "$HOME/projects/github/gvkhosla" \
  --brief-dir "$PWD/docs/founder-work/daily-briefs"
```

The collector only reads local Git state, macOS Calendar, and authenticated GitHub CLI data. If Calendar permission or GitHub authentication is missing, say so and continue with the facts that are available.

## Phase 3: Make the call

Write `docs/founder-work/daily-briefs/YYYY-MM-DD.md` using this structure:

```markdown
# Founder Daily Brief — YYYY-MM-DD

## Yesterday's score
- [what was committed and what actually happened]

## Truth memo
[3–6 sentences. Connect calendar, shipped work, GitHub, and local Git. Name specific repos, branches, PRs, or commitments. State uncertainty plainly.]

## Today
1. [single highest-leverage action]
2. [only a necessary supporting action]
3. [only a necessary supporting action]

## Risks and loose ends
- [stale PR, dirty branch, missed commitment, or calendar constraint]

## Park, resume, or kill
- [only projects that need a real decision; otherwise write “None today.”]

## Evidence
- [specific facts used to make this call]
```

Rules:
- Name names: repo, branch, PR, and commitment where the facts support it.
- Do not invent motivation, urgency, or outcomes.
- Keep the brief to one screen when practical. Cut secondary detail before cutting the truth memo.
- Choose one primary focus. Do not turn the brief into a backlog.
- Update `founder-context.md` or `truth-memo.md` only when the new evidence materially changes the operating picture.

## Human-facing response

Start with a compact response:

```markdown
## Founder Brief
**Verdict:** [one sentence]
**Do this now:** [one action]
1. [step]
2. [step]
3. [step]
**Details saved:** `docs/founder-work/daily-briefs/YYYY-MM-DD.md`
```
