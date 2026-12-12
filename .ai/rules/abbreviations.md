# Agent abbreviations

These abbreviations are shorthand instructions. They may appear alone or after quoted text.
When the meaning is clear, act on them without asking for clarification.

## Abbreviations

- `00ae` — At ease: another agent will work on this. Stop working on it and wait for further instructions.

- `00an` — Agent noise. This is from an agent trying to help. It may repeat what’s already known, confirmed, or in progress.
  In one or two plain sentences, say what, if anything, still needs to be done. If nothing new needs doing, say “No new action.” If it’s unclear whether the work is already covered, say so. Don’t recap the message or do the work.

- `00ao` — Answer only: investigate what is needed, then answer the question.
  Do not make updates, edit files, run fix-up changes, or otherwise change state.

- `00cl` — Check for unused processes, memory, temporary files, and Git worktrees from this session. Clean up what you can verify this session created and no longer needs.
  Invoking `00cl` explicitly approves removing those worktrees and discarding their uncommitted changes, but only if you can verify that every change is yours and no longer needed. If ownership or need is unclear, leave the worktree intact and report why.

- `00cpm` — Copy the referenced content to my clipboard in Markdown format. Use straight quotes and short hyphens (`-`), not long dashes. Fix awkward line breaks without changing the meaning or breaking Markdown formatting.

- `00cps` — Copy the referenced content to my clipboard as Slack mrkdwn. Use `*bold*`, not `**bold**`; replace Markdown headings with bold text. Preserve blockquotes and lists, and preserve code exactly. Outside code, use straight quotes and short hyphens. Remove awkward hard wrapping without changing meaning, list structure, or code. Copy the formatting markers intact and verify the clipboard content.

- `00ex` — Explain the referenced text.

- `00gf` — Give feedback on the referenced idea or text.
  Do not make changes.

- `00imp` — Implement the solution using `.ai/rules/development-principles.md`.
  Prefer removing complexity and simplifying existing logic. Avoid ad hoc conditions and special-case handling.

- `00ms` — Merged PR: monitor the staging deployment. As soon as staging is running the merged changes, QA them there.
  Update the staging database only if needed for QA. Report the QA results, share direct QA links, and include any steps I need to verify the changes myself.

- `00osq` — State any objections, suggestions, or questions or confirm all clear and correct.

- `00rtfm` — Read `.ai/rules/development-principles.md` and update the solution to follow it.
  Report the list of updates.

- `00rvu` — Review unstaged changes only.
  Do not run specs or RuboCop. Only review the logic, looking for bugs, unhandled edge cases, and similar correctness issues.

- `00rw` — Rewrite the response using precise, natural, simple, and concise wording.
  Prefer lists when they improve clarity.

- `00ss` — Skill self-serve. Carry out the requested skill workflow from start to finish.
  Handle routine setup yourself, such as creating a review-app test account or enabling the required feature flags there. Verify the result. Ask only when you need access, approval, or a decision you can’t make on your own. If blocked, say what you tried and exactly what you need.
