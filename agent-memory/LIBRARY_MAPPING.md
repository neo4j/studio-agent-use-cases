# Agent Memory — Library mapping

How the reference ontology differs from the graph that the neo4j-agent-memory
library (neo4j-labs/agent-memory, read at commit `7632a1a`) or the hosted
Neo4j Agent Memory Service (NAMS) writes, and how to rewrite each query in
`QUERIES.cypher` for it.

The memory layers keep the library's labels, relationship types and
snake_case property names, so most of the short-term, long-term and
reasoning patterns carry over unchanged. The differences are in the
grounding (typed labels and typed relationships here, `Entity` and
`RELATED_TO` there), in where tool calls are recorded, and in one
relationship, `RECALLED`, that the library does not write.

## Detecting a library-written database

1. Run `CALL db.schema.visualization()`. Any of `Entity`, `RELATED_TO`,
   `ToolCall`, `Tool` or `MemoryReadAudit` means the memory was written by
   the library or NAMS. If none appears, the reference ontology applies as
   it is and this file does not.
2. List the domain relationship types it holds:
   `MATCH ()-[r:RELATED_TO]->() RETURN r.type AS type, count(*) AS n ORDER BY n DESC`.
3. List how entities are labelled:
   `MATCH (e:Entity) RETURN labels(e) AS labels, e.type AS type, e.subtype AS subtype, count(*) AS n ORDER BY n DESC`.
   All three statements only read.
4. Map what you find onto the role map in `SKILL.md`, then rewrite each
   query from the tables below. Where a row says there is no equivalent,
   say so to the user rather than forcing a fit.

## Reference ontology form → library form

### Grounding

| Reference ontology | Library | Rewrite |
| --- | --- | --- |
| `Component`, `Team`, `Incident` | `Entity`, with the entity type as an upper-case label (a POLE+O type such as `OBJECT`, `ORGANIZATION` or `EVENT`, or a custom type), an optional subtype label, and the label the configured ontology declares, when one is configured | With an ontology that declares `Component`, `Team` and `Incident`, the labels are there: match `(:Component)` and so on. Without one, the kind lives only in `Entity.type` and `Entity.subtype`: match `(c:Entity)` and filter on them |
| `componentId`, `teamId`, `incidentId` | No equivalent. Entities are merged on `name` and `type`, and carry a generated `id` | Anchor on `name`, and ask the user which entity they mean when a name matches several |
| `Component.type`, `criticality` | No equivalent; `Entity.subtype` or the ontology label is the nearest to `type` | Group by `e.subtype` or by label instead of `type`. There is no criticality |
| `Component.source` | No equivalent. Every library entity was extracted from conversation | A catalogued side exists only if the user loaded their own catalogue alongside the memory. Ask before treating any entity as the record |
| `Incident.title`, `severity`, `opened_at`, `resolved_at` | No equivalent, unless the application stores them on the entity | Drop those columns, or read them from wherever the application keeps them |
| `(:Component)-[:DEPENDS_ON {mode}]->(:Component)` | `(:Entity)-[:RELATED_TO {type: 'DEPENDS_ON'}]->(:Entity)` | Filter on `r.type = 'DEPENDS_ON'`. There is no `mode`, so a failover dependency cannot be told from a primary one: drop the `mode = 'primary'` filter and say the walk may include standbys |
| `(:Component)-[:OWNED_BY]->(:Team)` | `(:Entity)-[:RELATED_TO {type: 'OWNED_BY'}]->(:Entity)` | Filter on `r.type = 'OWNED_BY'` |
| `(:Incident)-[:AFFECTED]->(:Component)` | `(:Entity)-[:RELATED_TO {type: 'AFFECTED'}]->(:Entity)` | Filter on `r.type = 'AFFECTED'` |
| `(:User)-[:MEMBER_OF]->(:Team)` | `(:Entity)-[:RELATED_TO {type: 'MEMBER_OF'}]->(:Entity)`, from a person entity to an organisation entity | The library's `User` node is not an entity. A user reaches a team only if the same person was also extracted as an entity, and joining the two by name is a guess: say so, or drop the team column |
| `(:Component)-[:SAME_AS {confidence, status}]-(:Component)` | `(:Entity)-[:SAME_AS]-(:Entity)` with the same `confidence` and `status` values | Change the label only |

### Short-term, long-term and reasoning memory

| Reference ontology | Library | Rewrite |
| --- | --- | --- |
| `User`, `Conversation`, `Message`, `HAS_CONVERSATION`, `HAS_MESSAGE` | Same labels, types and properties (`Message.index` included). `User` is optional in the library: a conversation written without a user identifier has no `HAS_CONVERSATION` | Use `OPTIONAL MATCH` for the user, and show the conversation without one |
| `Conversation.agent` | No equivalent. The library records `session_id`, not which assistant handled the conversation | Drop the `agent` column. On memory shared by several assistants, there is no record of which one heard what |
| `Fact`, `EXTRACTED_FROM`, `ABOUT` | Same labels, types and properties, with `ABOUT` pointing at an `Entity` | Change the `ABOUT` target's label only |
| `SUPERSEDED_BY` between facts | Same type, carrying a `probability` and a `judge`. The library writes the relationship for any judged update, but sets the older fact's `valid_until` only above its confidence threshold | Validity filters carry over unchanged. A lineage walk may include a link whose older fact still holds: show `probability` alongside it |
| `CONTRADICTS` | Same type and direction (newer fact to the earlier one it conflicts with), carrying `probability` | Unchanged |
| `Preference`, `HAS_PREFERENCE` | Same labels and types, with `valid_from` and `valid_until`. Preferences written before the library set `valid_from` have none | Treat a missing `valid_from` as holding, as the library's own as-of filter does: `(p.valid_from IS NULL OR p.valid_from <= datetime($asOf))` |
| `(:Preference)-[:APPLIES_TO]->(:Component)` | `(:Preference)-[:APPLIES_TO]->(:Entity)`; one library code path writes `ABOUT` instead | Match `[:APPLIES_TO\|ABOUT]` |
| `ReasoningTrace`, `HAS_STEP`, `INITIATED_BY` | Same labels, types and properties (`task`, `success`, `error_kind`, `started_at`). `INITIATED_BY` is optional; `HAS_STEP` carries `order` | Use `OPTIONAL MATCH` for the initiating message |
| `ReasoningStep.tool_name`, `status`, `duration_ms` | `(:ReasoningStep)-[:USES_TOOL]->(:ToolCall {tool_name, status, duration_ms})-[:INSTANCE_OF]->(:Tool {name})`. The `status` values are the same | Read the three from the tool call. A step may make several calls, so count tool calls, not steps |
| `(:ReasoningStep)-[:TOUCHED]->(:Component\|Incident)` | `(:ReasoningStep)-[:TOUCHED]->(:Entity)`. The library notes that NAMS does not write `TOUCHED` | Change the target's label. On NAMS, every pattern that needs `TOUCHED` has no analogue |
| `(:ReasoningStep)-[:RECALLED]->(:Fact)` | **No equivalent.** The library records a memory read only as `(:User)-[:PERFORMED_READ]->(:MemoryReadAudit)`, which names neither the run nor the fact read | Patterns resting on `RECALLED` have no analogue. Say so; do not stand in shared messages or shared entities for it |

## Query by query

| Query | Rewrite for a library-written database |
| --- | --- |
| Memory profile | Count `Entity` by type or label in place of `Component`, `Team` and `Incident`; add `ToolCall`; count `RELATED_TO` by `type` for the domain relationships. The `RECALLED` row has no analogue |
| Conversation transcript | `MENTIONS` to `Entity`; drop `agent` |
| Current facts about a component, with provenance | Anchor on `(:Entity {name: $name})`; drop `heardBy`; the user through `OPTIONAL MATCH` |
| What we believed at a time | Unchanged |
| Preferences in force for a user | `[:APPLIES_TO\|ABOUT]` to `Entity`; null-tolerant `valid_from` |
| Tool reliability by tool and component type | `(s)-[:USES_TOOL]->(tc:ToolCall)`; group by `tc.tool_name` and the entity's subtype or label; count `tc`. No analogue on NAMS |
| One run across all four layers | The request part: optional `INITIATED_BY`, drop `agent`. The acted-on part: `TOUCHED` to `Entity`, tool and status from `ToolCall`. The recalled part has no analogue, so the run crosses three layers, not four |
| Belief lineage | Drop `heardBy`; add `probability` from each `SUPERSEDED_BY` |
| Runs that acted on a stale or contested belief | **No analogue**: it rests on `RECALLED` |
| Contradictions among current facts | Drop the two `heardBy` columns; the users through `OPTIONAL MATCH` |
| Memory against the catalogue | Needs a catalogue the user loaded alongside the memory. Compare against `RELATED_TO {type: 'DEPENDS_ON'}` and `{type: 'OWNED_BY'}` only where those came from it; relationships the library extracted are memory compared with memory |
| Entity-resolution review queue | No catalogued side: list `(a:Entity)-[r:SAME_AS {status: 'pending'}]-(b:Entity)` once per pair (`elementId(a) < elementId(b)`), keeping the mention counts, example messages and runs for each side |
| Dependency-aware recall | `RELATED_TO {type: 'DEPENDS_ON'}` with no `mode` filter; steps' tools and statuses from `ToolCall`; incidents through `RELATED_TO {type: 'AFFECTED'}`, without severity or times unless the application stores them. Runs have no analogue on NAMS |
| Preferences in the neighbourhood | The same `DEPENDS_ON` rewrite; `[:APPLIES_TO\|ABOUT]`; drop `team` (see `MEMBER_OF`) |
| Who knows about this | The same `DEPENDS_ON` rewrite; drop `team` and `teamOwnsIt`, or name-join and say it is a guess |
| How two conversations connect | Replace the middle segment with `(()-[r:RELATED_TO WHERE r.type = 'DEPENDS_ON']-()){0,6}` and the `Component` labels with `Entity`; the end segments are unchanged. On NAMS, drop `TOUCHED` from the end segments |
| Similar past tasks by touched components | `TOUCHED` to `Entity`. No analogue on NAMS; the library's own alternative is vector search over `ReasoningTrace.task_embedding` |
| Project the topic graph; Topic communities; Drop the topic graph | `MENTIONS` to `Entity`. The library writes its own `Community` nodes and `IN_COMMUNITY` relationships; these statements read them neither way and write nothing |
| Keyword search over messages and facts | The library creates its own fulltext indexes, `message_content_fulltext_idx` on `Message.content` and `fact_text_fulltext_idx` on `Fact.text`. Query both in a `UNION` instead of creating `memory_text`; their scores are not comparable, so rank within each kind |

## Library structures the reference ontology leaves out

None of these is needed by a bundled query. Mention them when the user asks
what a library-written database holds beyond the reference ontology.

| Structure | What it records |
| --- | --- |
| `FIRST_MESSAGE`, `NEXT_MESSAGE` | The message chain of a conversation; `Message.index` gives the same order |
| `HAS_TRACE` | A user or conversation to its reasoning traces; reached here through `INITIATED_BY` |
| `ToolCall`, `Tool`, `USES_TOOL`, `INSTANCE_OF`, `TRIGGERED_BY` | Tool calls, the registered tools with their running totals, and the message a tool call was triggered by; folded into `ReasoningStep` here |
| `Decision`, `CHOSE`, `REJECTED` | Decisions distilled from conversation, and the entities chosen or rejected |
| `RESTATES` | A fact that repeats an earlier one |
| `Summary`, `HAS_SUMMARY` | Conversation summaries |
| `SUPERSEDED_BY` between preferences | Which preference replaced which; here only `valid_until` records the end |
| `PERFORMED_READ`, `MemoryReadAudit` | An audit of memory reads by user |
| `Community`, `IN_COMMUNITY` | Communities the library writes over entities |
| Embeddings and vector indexes | `embedding`, `task_embedding` and similar properties |
| NAMS observation and reflection tiers | The hosted service's further memory tiers |
| Other properties | `session_id`, `metadata`, `created_at`, `updated_at`; `thought` and `observation` on steps; `outcome` and `completed_at` on traces; `context` and `confidence` on preferences; `text` on facts |
