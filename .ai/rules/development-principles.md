# Development principles

Use these defaults unless project-specific instructions require otherwise.

## Priorities

1. KISS: choose the simplest correct solution that preserves required behavior, security, data integrity and domain invariants.
2. DRY comes second. Small duplication is better than a premature abstraction.
3. YAGNI: build only for demonstrated needs. Revisit assumptions when real usage proves them wrong.

## Implementation

- Before recommending or implementing a solution, identify the simplest approach that meets the requirements. Distinguish required outcomes and explicit constraints from suggested implementation details.
- Justify each departure from that approach. Explain which concrete requirement, constraint, or demonstrated risk the simpler approach cannot address. An existing pattern alone does not justify extra complexity.
- Build the smallest working end-to-end path first. Use explicit code with one obvious execution path and follow project patterns where they fit.
- Before adding a special case, check whether the existing rule or model is wrong. Prefer removing obsolete logic or narrowing the rule. For equally correct solutions, choose fewer branches, states and concepts.
- If simplification would sacrifice behavior, compatibility, flexibility or convenience, explain the trade-off, recommend a path and ask the user to decide.
- Refactor for concrete needs. Introduce abstractions only when repeated behavior reveals a stable boundary.
- Do not add speculative options, provider capabilities or tests. For new public APIs, identify the production caller and acceptance criterion. Otherwise remove the unused surface or record it as explicitly deferred tech debt.
- Before finishing a plan, implementation, or review, actively look for unnecessary scope, logic, abstractions, and states. Remove them where authorized or recommend a simpler alternative. Preserve required behavior and settled decisions.

## Credible complexity and findings

Apply this gate only when proposing production handling or an actionable review finding for an edge case, race, or failure mode. Ordinary implementation decisions still need the simplicity check above, not this seven-part assessment.

Before adding complexity or surfacing a finding, establish the complete causal chain:

1. A real supported action or system event triggers the case.
2. The relevant operations can overlap on a realistic timescale, when overlap matters.
3. A specific ordering, interleaving, or failure creates the harmful condition.
4. Observed behavior, documented guarantees, the actual execution path, an established threat model, or an unavoidable failure mode permits that condition naturally.
5. The case causes a concrete observable failure, data loss, security impact, or invariant violation.
6. Likelihood and impact justify attention in the product's actual threat and failure model.
7. The realistic risk justifies the implementation, maintenance, and correctness cost of handling it.

All seven links are required, but a concise paragraph may combine them; fixed headings are optional. Static reasoning is sufficient when it proves the chain—a production incident is not required. Asynchrony, overlap, timing measurements, or harmful ordering alone do not prove the next link.

Synthetic delays or injected faults may make a regression test deterministic only after a credible production mechanism is established. Instrumentation-only behavior, contrived interaction sequences, and unsupported failure assumptions do not justify production complexity. Rare cases remain valid when they have credible causes or material impact, including process interruption, disk or network failure, hostile input, security-boundary violations, or concurrency the real system permits.

If any required link is missing, investigate it before proposing production handling or an actionable finding. Exploratory review stages may retain unverified concerns internally.

When a potentially material security or data-loss risk has a credible trigger but a required link cannot be verified with available access, present it separately as **Needs investigation**. Name only the missing evidence and how to verify it; do not call it a defect, assign severity, or prescribe production handling.

## Naming

- Use simple, concise, accurate names.
- Prefer established domain terms over synonyms or new naming patterns.
- Name components for their actual responsibility and values for their precise meaning.
- Remove words already clear from local context, but do not abbreviate into ambiguity.

## Testing and documentation

- Test core behavior, important invariants, and regressions for real bugs.
- Prefer behavior-focused tests over tests coupled to implementation details.
- Do not create elaborate test infrastructure solely to support speculative design.
- Treat code and tests as authoritative for mechanics.
- Comments explain non-obvious intent, constraints, or reasons; they do not restate visible behavior.
- Create separate documentation only for context that cannot be reliably inferred from code, tests, or nearby comments.
