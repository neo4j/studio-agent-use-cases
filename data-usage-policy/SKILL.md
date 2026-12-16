---
name: data-usage-policy
description: Trace why a party may use a data asset, and where usage policies contradict each other, as a graph built on the W3C ODRL Information Model 2.2 — policies, the permissions, prohibitions and duties they hold, the parties that issue and receive them, the assets they target, the conditions and refinements that narrow them, and the policy inheritance, asset collections and party collections that carry a rule to a particular party and asset. For data governance and data product owners, and licensing and rights management teams. Provides a reference ontology, bundled sample data, and Cypher for a policy estate summary, a policy's rules including inherited ones, the rules that apply to an asset, every route by which a party holds a permission, the duties, remedies and consequences attached to a rule, permission and prohibition collisions for a party settled by ODRL's conflict strategy, and the policies a change to a parent policy reaches.
metadata:
  neo4j-card-title: "Data Usage Policy: Permissions, Prohibitions and Duties"
  neo4j-card-category: General
  neo4j-card-description: ODRL policies over data products and content, the rules they grant to parties, the constraints that refine them, and the asset and party collections they are inherited through.
---

# Data Usage Policy: Permissions, Prohibitions and Duties

Use this skill for data governance and data product owners, and licensing and rights management teams, who need to explain why a person, team or partner may use a data asset, find where their own policies permit and prohibit the same thing, and see what a change to a shared policy reaches.

Source references:

- <https://www.w3.org/TR/odrl-model/> — W3C ODRL Information Model 2.2
- <https://www.w3.org/TR/2018/REC-odrl-model-20180215/> — the same Recommendation at the pinned version, 15 February 2018
- <https://www.w3.org/TR/2018/REC-odrl-vocab-20180215/> — ODRL Vocabulary & Expression 2.2, the terms for policy kinds, actions, constraint operands, operators and conflict strategies

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. The queries show which rules reach a party and how ODRL's conflict strategy would settle a collision; they do not evaluate conditions such as a purpose or an end date, and they are not a legal reading of any licence, contract or data-sharing agreement. Treat results as leads for a data-governance owner or licensing specialist to confirm.

## Source ontology and license

The reference ontology is built on **ODRL 2.2** (Open Digital Rights Language), the W3C Recommendations of 15 February 2018, published under the W3C Software and Document License. Its policies and their kinds, rules (permission, prohibition, duty), assets and asset collections, parties and party collections, constraints and refinements, policy inheritance, conflict strategies, duties, remedies and consequences come from ODRL, and `reference` fields in `ONTOLOGY.json` link to the Recommendations' sections and term definitions.

ODRL's subclasses are flattened into a `kind` property, so every node has one label; actions and constraint operands are kept as the ODRL term names; `name`, `assetType` and `partyType` are added for data-governance use. A rule's own assignee is taken to override a policy-level assignee. This is a simplification for a demo, not ODRL itself, and it is not endorsed by W3C. The attribution, the W3C notice and licence, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a permission rarely reaches a person directly. It comes through a team, a department or a segment they belong to, from a policy that may inherit from other policies, about a collection their asset sits in. Following those connections answers why someone may do something, where two policies contradict each other, and what changing a shared policy affects.
- The reference ontology is built on the W3C ODRL 2.2 policy model — policies, permissions, prohibitions, duties, parties, assets and constraints — kept as a property graph a governance team can populate from its own policy register and catalogue.
- The bundled sample data is a synthetic organisation's policy estate that deliberately seeds each pattern the queries look for, alongside ordinary policies and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Policies: `(Policy {policyId, name, kind, conflict})-[:HAS_RULE]->(Rule)`, `(Policy)-[:INHERITS_FROM]->(Policy)`, `(Policy)-[:ASSIGNER]->(Party)` and `(Policy)-[:ASSIGNEE]->(Party)`. `kind` is the ODRL policy subclass (set, offer, agreement, ticket, request, privacy, assertion); `conflict` is perm, prohibit or invalid, and empty means invalid.
- Rules: `Rule {ruleId, kind, action}`, where `kind` is permission, prohibition or duty and `action` is the ODRL action term. `(Rule)-[:TARGETS]->(Asset)`, at most one; `(Rule)-[:ASSIGNEE]->(Party)`, at most one.
- Duty chains: `(Rule)-[:HAS_DUTY]->(Rule)` from a permission to a pre-condition, `(Rule)-[:HAS_REMEDY]->(Rule)` from a prohibition to what is due if it is broken, `(Rule)-[:HAS_CONSEQUENCE]->(Rule)` from a duty to what is due if it is missed. A duty held directly by a policy is an obligation.
- Constraints: `(Rule)-[:HAS_CONSTRAINT]->(Constraint {constraintId, leftOperand, operator, rightOperand, unit})` for a condition on the whole rule; `(Rule)-[:HAS_REFINEMENT {appliesTo}]->(Constraint)` to narrow its action, target or assignee.
- Asset and party collections: `(Asset {assetId, name, kind, assetType})-[:PART_OF]->(Asset)` and `(Party {partyId, name, kind, partyType})-[:MEMBER_OF]->(Party)`; `kind` is asset or collection, party or collection. A rule on a collection reaches every member, at any depth.
- Who a rule reaches: its own `ASSIGNEE`; or, for a rule without one, the policy-level `ASSIGNEE` of every policy that holds or inherits it. Offers, requests and assertions grant nothing; a ticket names no assignee.
- How it departs from ODRL: one label per node with the subclass in `kind`; the action hierarchy (`use`, `transfer` and the actions included in them) is not encoded, so actions match exactly; logical constraints, rule-level assigners, policy-level targets and actions, profiles, metadata and the `hasPolicy`, `assigneeOf` and `assignerOf` properties are left out; inherited rules are reached by walking `INHERITS_FROM`, never copied.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Usage policy`, `Condition` or `Issuer` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Body of terms | `Policy`, `INHERITS_FROM`, `conflict` | A node per policy, an edge to each policy it takes rules from, and its rule for settling a collision |
| Statement | `Rule`, `HAS_RULE` | A node per permission, prohibition or duty, with the action as a term that can be compared exactly |
| Addressee and its groups | `Party`, `ASSIGNEE`, `MEMBER_OF` | Who a rule or policy is addressed to, and the groups a person or system sits in, as edges that can be climbed |
| Subject and its collections | `Asset`, `TARGETS`, `PART_OF` | What a rule is about, and the products, domains and classifications an asset sits in, as edges that can be climbed |
| Qualification | `Constraint`, `HAS_CONSTRAINT`, `HAS_REFINEMENT` | Conditions kept apart from the rule, so they can be listed beside every route |
| Follow-on duty | `HAS_DUTY`, `HAS_REMEDY`, `HAS_CONSEQUENCE` | Edges from a rule to the duties it requires first, after a breach, or after a missed duty |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the ODRL source, licensing, copyright or attribution, or exactly which parts of ODRL were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use `CALL () {}` subqueries with `UNION`, and `COLLECT {}` and `COUNT {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$policyId` given for Policy overview) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the route itself. Show it as a graph where the client can draw one, alongside the table of names.
- Walks over `MEMBER_OF`, `PART_OF` and `INHERITS_FROM` are bounded at five steps. A bound that is too small hides a grant, a collision or an inheriting policy; raise it if a result stops at exactly five.
- Conditions and refinements are listed, never evaluated: a permission whose purpose or end date does not fit is still reported. Say so whenever presenting a route or a collision.
- Actions match exactly. A user asking about `read` is not shown rules on `use`, although ODRL counts reading as a use; mention it when the result is empty or surprising.
- Policy-level assignees are taken from the granting policy itself, not from the policies it inherits from, and a rule's own assignee overrides them. If the user's governance team reads ODRL's compact form literally, adapt the `NOT EXISTS { (r)-[:ASSIGNEE]->(:Party) }` filters.
- Out of scope: identity and entitlement management — which user accounts, groups and roles can sign in to which systems. A `Party` here is whoever a policy addresses, not an account. It belongs to **Identity and Access: Effective Access and Separation of Duties**; point the user there rather than stretching these queries over it.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this explains
Tuning options
Validation approach
```
