---
name: agent-memory
description: Store what AI agents hear, learn and do as one connected graph in four layers — short-term memory (users, conversations, messages), long-term memory (facts and preferences with validity periods, confidence and provenance), reasoning memory (agent runs and their tool steps) and grounding (the things the agent works on) — and link the layers to each other. For developers building, operating and evaluating AI agents. Provides a reference ontology aligned with the neo4j-agent-memory library, bundled sample data, and Cypher for transcripts, current and past beliefs with their sources, preferences in force, tool reliability, a single run traced across all four layers, belief lineage, runs that acted on a stale or contested belief, contradictions, memory drifting from the system of record, entity-resolution review, dependency-aware recall, who knows about a component, how two conversations connect, similar past tasks, topic communities and keyword search.
metadata:
  neo4j-card-title: Agent Memory
  neo4j-card-category: General
  neo4j-card-description: Store what AI agents hear, learn and do as a connected graph, so they recall context, reuse past work and stay auditable.
---

# Agent Memory

Use this skill for developers building AI agents who want the agent's memory in a graph: to recall context while it works, to keep memory clean (stale, contested or drifting beliefs, unresolved names), and to evaluate what the agent did and why.

Source references:

- <https://github.com/neo4j-labs/agent-memory> — the neo4j-agent-memory library, whose labels, relationship types and property names the memory layers follow
- <https://backstage.io/docs/features/software-catalog/descriptor-format> — the Backstage software catalogue, whose entity-reference identifiers the grounding uses

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. A fact in memory is what the agent was told, not what is true. Treat query results as leads for a person to check against the system of record, not as findings about the systems the memory describes.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: an agent's memory is more useful as one graph than as separate stores, because the links between layers answer what no single store can — which message a belief came from, which beliefs a run acted on, what a conversation and a run were about.
- The reference ontology has three memory layers, short-term, long-term and reasoning, plus a small example operations domain for the memory to be about.
- The bundled sample data is a synthetic memory that several assistants write to, which deliberately seeds each pattern the queries look for, alongside ordinary activity and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Short-term memory: `(User {identifier, name})-[:HAS_CONVERSATION]->(Conversation {id, title, agent, created_at})-[:HAS_MESSAGE]->(Message {id, role, content, timestamp, index})`. `role` is `user`, `assistant`, `system` or `tool`; `index` orders a conversation from 0.
- Long-term memory: `Fact {id, subject, predicate, object, confidence, valid_from, valid_until}`, with `(Fact)-[:SUPERSEDED_BY]->(Fact)` from an older version to its replacement and `(Fact)-[:CONTRADICTS]->(Fact)` from a fact to an earlier one it conflicts with. `Preference {id, category, preference, valid_from, valid_until}`. `confidence` is the extractor's confidence that the statement was made, not that it is true.
- Reasoning memory: `(ReasoningTrace {id, task, success, error_kind, started_at})-[:HAS_STEP]->(ReasoningStep {id, step_number, action, tool_name, status, duration_ms})`. Each step is one tool call.
- Grounding, an example operations domain: `Component {componentId, name, type, criticality, source}`, `Team {teamId, name}` and `Incident {incidentId, title, severity, opened_at, resolved_at}`, with `(Component)-[:DEPENDS_ON {mode}]->(Component)`, `(Component)-[:OWNED_BY]->(Team)`, `(Incident)-[:AFFECTED]->(Component)` and `(Component)-[:SAME_AS {confidence, status}]-(Component)`. `source` is `catalog` (the record) or `extracted` (a name heard in conversation, not yet resolved); `mode` is `primary` or `failover`.
- Validity: a fact or preference holds at an instant when `valid_from` is at or before it and `valid_until` is null or after it. A superseded fact's `valid_until` equals its successor's `valid_from`.
- Records and memories stay apart: what the agent learned lives only in `Fact` and `Preference`, never as properties on grounding nodes, so memory can be compared with the record.
- How it departs from the neo4j-agent-memory library: grounding nodes carry typed labels where the library writes `Entity` plus a type, and domain relationships are typed where the library writes `RELATED_TO {type}`; a step's tool call is folded into `ReasoningStep` where the library has `ToolCall` and `Tool` nodes; `Conversation.agent` and `RECALLED` have no library equivalent. `LIBRARY_MAPPING.md` gives the rewrite.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Session`, `Run`, `Tool call` or `Belief` often names the user's equivalent), and never contradict them.

### How the layers link

| Relationship | Layers crossed | What it lets the agent answer |
| --- | --- | --- |
| `INITIATED_BY` | Reasoning → short-term | Which request started a run, and who asked |
| `EXTRACTED_FROM` | Long-term → short-term | Where a belief came from, who said it, and when |
| `HAS_PREFERENCE` | Short-term → long-term | Whose standing instruction a preference is |
| `RECALLED` | Reasoning → long-term | Which beliefs a run acted on, and which runs a stale or contested belief affected |
| `TOUCHED` | Reasoning → grounding | What a run acted on: components and incidents |
| `MENTIONS` | Short-term → grounding | What a conversation was about |
| `ABOUT` | Long-term → grounding | What a belief describes |
| `APPLIES_TO` | Long-term → grounding | Where a standing instruction applies |
| `MEMBER_OF` | Short-term → grounding | Which team a user belongs to |

Every pair of layers is joined directly by at least one of these. `RECALLED` is this reference ontology's addition: without it, beliefs and runs connect only indirectly, through shared messages or shared components.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Conversation memory | `Conversation`, `Message`, `User` | Ordered turns with speaker role and timestamp, linked to a conversation and a person |
| Learned beliefs | `Fact`, `Preference` | Subject, predicate and object (or an instruction), a validity interval, and a link to the source utterance |
| Agent runs | `ReasoningTrace`, `ReasoningStep` | A run linked to its triggering utterance; steps with tool name and status, linked to the entities acted on and the beliefs read |
| Grounding entities | `Component`, `Incident`, `Team` | Stable identifiers and names, with dependency edges between entities of the same kind |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `LIBRARY_MAPPING.md` | Load when the connected database was written by neo4j-agent-memory or NAMS: `:Entity` nodes, or `RELATED_TO` relationships carrying a `type` property |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- Before assuming the reference ontology, read the connected database's schema (`CALL db.schema.visualization()`). Memory written by an agent-memory library has a different shape: see Supporting files.
- Right after a sample-data import, offer the statement in `SETUP.md` — one statement, recommended, not required. Explain it before running; if the user declines it, say that Keyword search over messages and facts will fail without it, and caveat nothing else.
- Neo4j 5.21 or later (including Aura), Cypher 5: the queries use quantified path patterns, the `SHORTEST 1` path selector and `COLLECT {}`, `COUNT {}` and `CALL () {}` subqueries. The three statements in the Graph Data Science section need GDS; no query needs APOC.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$conversationId` given for Conversation transcript) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Treat a `Fact` as the agent's belief, with its confidence and validity period, never as ground truth. Grounding nodes are the record; where memory and record disagree, report the disagreement rather than resolving it.
- Pass `$asOf` explicitly to every query that takes it; no query reads the clock. Ask the user which moment they mean. With the bundled sample, use the date its `@sample` gives: the sample's memory ends before today, so the current time would show nothing as recent.
- Memory holds conversation text, which may include personal or sensitive details. On the user's own data, show only the message text the question needs, and prefer counts, names and identifiers to verbatim content.
- Dependency walks are bounded (three hops in the recall queries, two in Who knows about this, six in How two conversations connect). A bound that is too small makes a nearby cause or a connection look absent; walks that look for causes follow `primary` dependencies only.
- Vector recall is an optional step the user runs themselves: they embed `Message.content`, `Fact` statements or `ReasoningTrace.task` with their own model, store the vectors as `embedding` properties and create a vector index. Neither the properties nor the index is in the reference ontology. Describe the step when it helps; don't run it unasked, and confirm before any write.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
