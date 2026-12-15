// # Agent Memory — Query Guidance

// Cypher for the `agent-memory` use case. Every query uses only labels,
// relationship types and properties defined in the reference ontology
// (`ONTOLOGY.json`), and none writes. They run from lookups in one memory
// layer to walks across all four: what was said (short-term), learned
// (long-term) and done (reasoning), and what it concerns (grounding).

// ## Prerequisites

// - **Neo4j 5.21 or later (including Aura), Cypher 5**: quantified path
//   patterns, `SHORTEST 1`, and `COLLECT {}`, `COUNT {}` and `CALL () {}`
//   subqueries. Keyword search needs the fulltext index in `SETUP.md`; the
//   Graph Data Science section needs GDS. Nothing needs APOC.
// - Data is loaded through Import from `ONTOLOGY.json`: the bundled
//   `sample-data/` CSVs, or the user's own memory mapped onto the reference
//   ontology. Its node keys make every anchor lookup an index seek.
// - **Time is a parameter, never the clock.** Queries about what holds
//   "now" take `$asOf`, an ISO 8601 instant such as `2025-06-30T12:00:00Z`.
//   A fact or preference holds at an instant when `valid_from` is at or
//   before it and `valid_until` is null or after it.
// - **A fact is a belief, not the record.** `Component`, `Team` and
//   `Incident` are the record; where memory disagrees with it, say so.
// - **Direction of dependency.** `DEPENDS_ON` points from a dependant to
//   what it needs. Walks for causes follow `primary` dependencies only.
// - Variable-length bounds are literals, as Cypher requires; each `@usage`
//   says what too small a bound looks like.
// - Anchors are parameters. Ask which conversation, run, fact or component
//   the user means, or take one from an earlier result; never invent one.

// ## Adapting these queries

// These queries assume the reference ontology. When the user's database
// differs (their own ontology, or memory written by an agent-memory
// library), the queries are patterns to rebuild, not Cypher to run.
//
// 1. Read the live schema (`CALL db.schema.visualization()`). `Entity`
//    nodes, or `RELATED_TO` relationships carrying a `type` property, mean
//    neo4j-agent-memory wrote it: load `LIBRARY_MAPPING.md`, which gives
//    the rewrite of each query.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no
//    counterpart means the pattern resting on it has no analogue: say so.
// 3. Rewrite from the pattern, and update the annotation block to match.

// ## Memory profile

/*
 * @name           Memory profile
 * @description    Counts each node label by layer, and each cross-layer
 *                 relationship by the layers it joins, with the time span
 *                 of each timestamped label. Crosses all four layers.
 * @params         None
 * @prerequisites  None.
 * @returns        One row per label, then one per cross-layer relationship
 *                 and target label: layer (a layer, or "from → to"),
 *                 element, count, earliest and latest (null where untimed).
 * @usage          Asked by the operator or the developer first, to see what
 *                 memory holds and whether its layers are linked. A
 *                 cross-layer relationship missing from the result was never
 *                 written, so every query that walks it returns nothing.
 *                 Scans every node and cross-layer relationship.
 * @tags           short-term, long-term, reasoning, grounding, profile
 * @sample         Bundled sample data only: returns 20 rows.
 */
CALL () {
  MATCH (n)
  WITH labels(n)[0] AS from, coalesce(n.timestamp, n.created_at, n.valid_from, n.started_at, n.opened_at) AS at
  RETURN from, null AS to, from AS element, count(*) AS count, min(at) AS earliest, max(at) AS latest
  UNION ALL
  MATCH (a)-[r:INITIATED_BY|EXTRACTED_FROM|HAS_PREFERENCE|RECALLED|TOUCHED|MENTIONS|ABOUT|APPLIES_TO|MEMBER_OF]->(b)
  WITH labels(a)[0] AS from, labels(b)[0] AS to, type(r) AS rel
  RETURN from, to, rel + ' (' + to + ')' AS element, count(*) AS count, null AS earliest, null AS latest
}
WITH {User: 'short-term', Conversation: 'short-term', Message: 'short-term',
      Fact: 'long-term', Preference: 'long-term', ReasoningTrace: 'reasoning',
      ReasoningStep: 'reasoning', Component: 'grounding', Team: 'grounding',
      Incident: 'grounding'} AS layerOf, from, to, element, count, earliest, latest
RETURN layerOf[from] + coalesce(' → ' + layerOf[to], '') AS layer, element, count, earliest, latest
ORDER BY to IS NOT NULL, layer, element;

// ## Conversation transcript

/*
 * @name           Conversation transcript
 * @description    Lists a conversation's messages in order, with the
 *                 components each mentions. Crosses short-term memory and
 *                 grounding.
 * @params         conversationId - Conversation.id of the conversation.
 * @prerequisites  None.
 * @returns        One row per message, in order: user, agent, index, role,
 *                 timestamp, content, and mentions (component names,
 *                 alphabetical).
 * @usage          Asked by the agent re-reading a past exchange, or by the
 *                 developer checking what it heard. A component named in
 *                 the text but missing from mentions was not extracted.
 * @tags           short-term, grounding, transcript
 * @sample         Bundled sample data only: $conversationId = 'conv-0237'
 *                 returns 4 rows.
 */
MATCH (u:User)-[:HAS_CONVERSATION]->(c:Conversation {id: $conversationId})-[:HAS_MESSAGE]->(m:Message)
RETURN u.name AS user, c.agent AS agent, m.index AS index, m.role AS role,
       m.timestamp AS timestamp, m.content AS content,
       COLLECT { MATCH (m)-[:MENTIONS]->(x:Component) RETURN x.name ORDER BY x.name } AS mentions
ORDER BY index;

// ## Current facts about a component, with provenance

/*
 * @name           Current facts about a component, with provenance
 * @description    Lists the facts about a component that hold at an
 *                 instant, each with its source message, who said it, which
 *                 assistant heard it, and whether a fact that also holds
 *                 contradicts it. Crosses long-term memory, short-term
 *                 memory and grounding.
 * @params         componentId - Component.componentId of the component.
 *                 asOf - ISO 8601 instant at which the facts must hold;
 *                     pass the current time for what is believed now.
 * @prerequisites  None.
 * @returns        One row per fact: predicate, object, confidence, since
 *                 (valid_from), saidBy, heardBy (the conversation's agent),
 *                 source (the message text), contested and factId, by
 *                 predicate, newest first.
 * @usage          Asked by the agent before acting on a component, so it
 *                 can say where each belief came from. Do not act on a
 *                 contested fact without asking. Confidence is that the
 *                 statement was made, not that it is true.
 * @tags           long-term, short-term, grounding, provenance, recall
 * @sample         Bundled sample data only: $componentId =
 *                 'component:default/payments-db', $asOf =
 *                 '2026-11-01T00:00:00Z'.
 */
MATCH (c:Component {componentId: $componentId})<-[:ABOUT]-(f:Fact)
WHERE f.valid_from <= datetime($asOf) AND (f.valid_until IS NULL OR f.valid_until > datetime($asOf))
MATCH (f)-[:EXTRACTED_FROM]->(m:Message)<-[:HAS_MESSAGE]-(conv:Conversation)<-[:HAS_CONVERSATION]-(u:User)
RETURN f.predicate AS predicate, f.object AS object, f.confidence AS confidence,
       f.valid_from AS since, u.name AS saidBy, conv.agent AS heardBy, m.content AS source,
       EXISTS {
         (f)-[:CONTRADICTS]-(g:Fact)
         WHERE g.valid_from <= datetime($asOf) AND (g.valid_until IS NULL OR g.valid_until > datetime($asOf))
       } AS contested,
       f.id AS factId
ORDER BY predicate, since DESC;

// ## What we believed at a time

/*
 * @name           What we believed at a time
 * @description    Lists the facts about a subject that held at a past
 *                 instant, with when and why each stopped holding.
 *                 Long-term memory only.
 * @params         subject - Fact.subject as stated, such as a component's
 *                     name.
 *                 asOf - ISO 8601 instant to look back to.
 * @prerequisites  None.
 * @returns        One row per fact holding at $asOf: predicate, object,
 *                 confidence, validFrom, validUntil, and ended (superseded,
 *                 expired, or null while it holds).
 * @usage          Asked by the developer reconstructing why the agent acted
 *                 as it did, or by the agent asked what it thought then.
 *                 Matches the subject exactly, so a variant name is missed;
 *                 Keyword search finds variants. Scans every fact.
 * @tags           long-term, temporal, audit
 * @sample         Bundled sample data only: $subject = 'payments-db',
 *                 $asOf = '2026-10-01T00:00:00Z'.
 */
MATCH (f:Fact {subject: $subject})
WHERE f.valid_from <= datetime($asOf) AND (f.valid_until IS NULL OR f.valid_until > datetime($asOf))
RETURN f.predicate AS predicate, f.object AS object, f.confidence AS confidence,
       f.valid_from AS validFrom, f.valid_until AS validUntil,
       CASE
         WHEN f.valid_until IS NULL THEN null
         WHEN EXISTS { (f)-[:SUPERSEDED_BY]->() } THEN 'superseded'
         ELSE 'expired'
       END AS ended
ORDER BY predicate, object;

// ## Preferences in force for a user

/*
 * @name           Preferences in force for a user
 * @description    Lists the preferences a user had given that held at an
 *                 instant, with the component each applies to. Crosses
 *                 short-term memory, long-term memory and grounding.
 * @params         userIdentifier - User.identifier of the person.
 *                 asOf - ISO 8601 instant at which they must hold.
 * @prerequisites  None.
 * @returns        One row per preference: category, preference, appliesTo
 *                 (null when it covers the user's work in general),
 *                 validFrom and validUntil.
 * @usage          Asked by the agent at the start of a conversation, so it
 *                 follows standing instructions without being told again.
 *                 Withdrawn preferences are left out.
 * @tags           short-term, long-term, grounding, preferences
 * @sample         Bundled sample data only: $userIdentifier =
 *                 'u-ingrid-solberg', $asOf = '2026-10-14T10:00:00Z'.
 */
MATCH (u:User {identifier: $userIdentifier})-[:HAS_PREFERENCE]->(p:Preference)
WHERE p.valid_from <= datetime($asOf) AND (p.valid_until IS NULL OR p.valid_until > datetime($asOf))
OPTIONAL MATCH (p)-[:APPLIES_TO]->(c:Component)
RETURN p.category AS category, p.preference AS preference, c.name AS appliesTo,
       p.valid_from AS validFrom, p.valid_until AS validUntil
ORDER BY category, validFrom;

// ## Tool reliability by tool and component type

/*
 * @name           Tool reliability by tool and component type
 * @description    Measures how often each tool's calls failed, by the type
 *                 of component they acted on. Crosses reasoning memory and
 *                 grounding.
 * @params         minCalls - Fewest finished calls a tool and component
 *                     type need to be reported. Start at 10: below that one
 *                     failure moves the rate ten points or more.
 * @prerequisites  None.
 * @returns        One row per tool and component type: tool,
 *                 componentType, calls, failed (failure, error or timeout)
 *                 and failurePct, highest first.
 * @usage          Asked by the developer evaluating tools, and by the agent
 *                 choosing how to act: a tool that often fails on one kind
 *                 of component calls for another approach there. Pending
 *                 and cancelled calls are not counted; a step that touched
 *                 two types counts once for each.
 * @tags           reasoning, grounding, evaluation, tools
 * @sample         Bundled sample data only: $minCalls = 10.
 */
MATCH (s:ReasoningStep)-[:TOUCHED]->(c:Component)
WHERE c.type IS NOT NULL AND s.status IN ['success', 'failure', 'error', 'timeout']
WITH s.tool_name AS tool, c.type AS componentType,
     count(DISTINCT s) AS calls,
     count(DISTINCT CASE WHEN s.status <> 'success' THEN s END) AS failed
WHERE calls >= $minCalls
RETURN tool, componentType, calls, failed, round(100.0 * failed / calls, 1) AS failurePct
ORDER BY failurePct DESC, calls DESC, tool, componentType;

// ## One run across all four layers

/*
 * @name           One run across all four layers
 * @description    Assembles one run from every layer: the request that
 *                 started it and who asked, the facts it recalled and where
 *                 each was learned, and the components and incidents it
 *                 acted on. Crosses all four layers.
 * @params         traceId - ReasoningTrace.id of the run.
 * @prerequisites  None.
 * @returns        One row per part: part (request, recalled or acted on),
 *                 step, tool, status, detail (request text, fact, or
 *                 component or incident), source (who said it, through
 *                 which agent, when), and p, the path, for display.
 * @usage          Asked by the developer auditing a run, or by the agent
 *                 explaining what it did. A fact recalled from another
 *                 assistant's conversation shows knowledge passing through
 *                 shared memory. Steps that touched and recalled nothing do
 *                 not appear.
 * @tags           short-term, long-term, reasoning, grounding, audit, subgraph
 * @sample         Bundled sample data only: $traceId = 'trace-0386'.
 */
MATCH (t:ReasoningTrace {id: $traceId})
CALL (t) {
  MATCH p = (t)-[:INITIATED_BY]->(m:Message)<-[:HAS_MESSAGE]-(c:Conversation)<-[:HAS_CONVERSATION]-(u:User)
  RETURN 'request' AS part, null AS step, null AS tool, null AS status, m.content AS detail,
         u.name + ' via ' + c.agent + ' at ' + toString(m.timestamp) AS source, p
  UNION
  MATCH p = (t)-[:HAS_STEP]->(s:ReasoningStep)-[:RECALLED]->(f:Fact)-[:EXTRACTED_FROM]->(m:Message)<-[:HAS_MESSAGE]-(c:Conversation)<-[:HAS_CONVERSATION]-(u:User)
  RETURN 'recalled' AS part, s.step_number AS step, s.tool_name AS tool, s.status AS status,
         f.subject + ' ' + f.predicate + ' ' + f.object AS detail,
         u.name + ' via ' + c.agent + ' at ' + toString(m.timestamp) AS source, p
  UNION
  MATCH p = (t)-[:HAS_STEP]->(s:ReasoningStep)-[:TOUCHED]->(x:Component|Incident)
  RETURN 'acted on' AS part, s.step_number AS step, s.tool_name AS tool, s.status AS status,
         coalesce(x.name, x.incidentId) AS detail, null AS source, p
}
RETURN part, step, tool, status, detail, source, p
ORDER BY CASE part WHEN 'request' THEN 0 WHEN 'recalled' THEN 1 ELSE 2 END, step, detail;

// ## Belief lineage

/*
 * @name           Belief lineage
 * @description    Walks a fact's versions from first to latest, with the
 *                 message, user and assistant behind each. Crosses
 *                 long-term and short-term memory.
 * @params         factId - Fact.id of any version in the chain.
 * @prerequisites  None.
 * @returns        One row per version, oldest first: version (from 1),
 *                 object, validFrom, validUntil, confidence, saidBy,
 *                 heardBy, source, factId, and p, the chain to this version
 *                 and its source, for display.
 * @usage          Asked by the agent or the operator when a belief is
 *                 questioned. The SUPERSEDED_BY walk is unbounded: a fact
 *                 supersedes at most one and is superseded by at most one,
 *                 so versions form an acyclic chain. A latest version with
 *                 a validUntil expired with no successor.
 * @tags           long-term, short-term, lineage, provenance, path
 * @sample         Bundled sample data only: $factId = 'fact-0407' returns
 *                 3 rows.
 */
MATCH (f:Fact {id: $factId})
MATCH (first:Fact)-[:SUPERSEDED_BY]->*(f)
WHERE NOT EXISTS { (:Fact)-[:SUPERSEDED_BY]->(first) }
MATCH p = (first)-[:SUPERSEDED_BY]->*(v:Fact)-[:EXTRACTED_FROM]->(m:Message)<-[:HAS_MESSAGE]-(c:Conversation)<-[:HAS_CONVERSATION]-(u:User)
RETURN length(p) - 2 AS version, v.object AS object, v.valid_from AS validFrom, v.valid_until AS validUntil,
       v.confidence AS confidence, u.name AS saidBy, c.agent AS heardBy, m.content AS source,
       v.id AS factId, p
ORDER BY version;

// ## Runs that acted on a stale or contested belief

/*
 * @name           Runs that acted on a stale or contested belief
 * @description    Finds runs that recalled a fact which, when the run
 *                 started, was superseded, expired, or contradicted by a
 *                 fact that also held. Crosses reasoning, long-term and
 *                 short-term memory.
 * @params         asOf - ISO 8601 instant; runs started after it are
 *                     ignored.
 * @prerequisites  None.
 * @returns        One row per run and fact: traceId, task, startedAt,
 *                 success, errorKind, belief, problem (superseded, expired
 *                 or contested), askedBy, and p, from the asker to the
 *                 fact, for display.
 * @usage          Asked by the developer evaluating the agent: each row is
 *                 a run that relied on a belief memory already knew was out
 *                 of date or disputed. Judged at each run's start, so a
 *                 fact that went stale later is not held against it.
 * @tags           reasoning, long-term, short-term, evaluation, path
 * @sample         Bundled sample data only: $asOf = '2026-11-01T00:00:00Z'.
 */
MATCH (t:ReasoningTrace)-[:HAS_STEP]->(s:ReasoningStep)-[:RECALLED]->(f:Fact)
WHERE t.started_at <= datetime($asOf)
WITH t, s, f,
     CASE
       WHEN f.valid_until IS NOT NULL AND f.valid_until <= t.started_at
         THEN CASE WHEN EXISTS { (f)-[:SUPERSEDED_BY]->() } THEN 'superseded' ELSE 'expired' END
       WHEN EXISTS {
         (f)-[:CONTRADICTS]-(g:Fact)
         WHERE g.valid_from <= t.started_at AND (g.valid_until IS NULL OR g.valid_until > t.started_at)
       } THEN 'contested'
     END AS problem
WHERE problem IS NOT NULL
MATCH p = (u:User)-[:HAS_CONVERSATION]->(:Conversation)-[:HAS_MESSAGE]->(:Message)<-[:INITIATED_BY]-(t)-[:HAS_STEP]->(s)-[:RECALLED]->(f)
RETURN t.id AS traceId, t.task AS task, t.started_at AS startedAt, t.success AS success,
       t.error_kind AS errorKind, f.subject + ' ' + f.predicate + ' ' + f.object AS belief,
       problem, u.name AS askedBy, p
ORDER BY startedAt, belief;

// ## Contradictions among current facts

/*
 * @name           Contradictions among current facts
 * @description    Lists contradicting pairs of facts that both hold at an
 *                 instant, with who said each and through which assistant.
 *                 Crosses long-term and short-term memory.
 * @params         asOf - ISO 8601 instant at which both must hold.
 * @prerequisites  None.
 * @returns        One row per pair: subject, predicate, then value, saidBy,
 *                 heardBy and since for the earlier and the later fact.
 * @usage          Asked by the operator keeping memory clean: a person
 *                 decides which value is right and the other fact is
 *                 closed. A pair whose earlier fact was superseded is
 *                 resolved and does not appear.
 * @tags           long-term, short-term, quality, contradiction
 * @sample         Bundled sample data only: $asOf = '2026-11-01T00:00:00Z'
 *                 returns 2 rows.
 */
MATCH (later:Fact)-[:CONTRADICTS]->(earlier:Fact)
WHERE all(f IN [later, earlier] WHERE f.valid_from <= datetime($asOf)
          AND (f.valid_until IS NULL OR f.valid_until > datetime($asOf)))
MATCH (later)-[:EXTRACTED_FROM]->(:Message)<-[:HAS_MESSAGE]-(lc:Conversation)<-[:HAS_CONVERSATION]-(lu:User)
MATCH (earlier)-[:EXTRACTED_FROM]->(:Message)<-[:HAS_MESSAGE]-(ec:Conversation)<-[:HAS_CONVERSATION]-(eu:User)
RETURN later.subject AS subject, later.predicate AS predicate,
       earlier.object AS earlierValue, eu.name AS earlierSaidBy, ec.agent AS earlierHeardBy, earlier.valid_from AS earlierSince,
       later.object AS laterValue, lu.name AS laterSaidBy, lc.agent AS laterHeardBy, later.valid_from AS laterSince
ORDER BY subject, predicate;

// ## Memory against the catalogue

/*
 * @name           Memory against the catalogue
 * @description    Finds facts holding at an instant that claim a dependency
 *                 or owner the catalogue lacks: a depends_on fact with no
 *                 matching DEPENDS_ON, or an owned_by fact naming a team
 *                 other than OWNED_BY's. Crosses long-term memory and
 *                 grounding.
 * @params         asOf - ISO 8601 instant at which the facts must hold.
 * @prerequisites  None.
 * @returns        One row per disagreeing fact: component, predicate,
 *                 memorySays, catalogueSays (dependencies or owning team),
 *                 since and factId.
 * @usage          Asked by the operator: the catalogue is out of date or
 *                 the agent was told wrong, and a person decides. Meanwhile
 *                 trust the catalogue and say memory disagrees. Names are
 *                 compared exactly, so a dependency stated under another
 *                 name also appears.
 * @tags           long-term, grounding, quality, drift
 * @sample         Bundled sample data only: $asOf = '2026-11-01T00:00:00Z'
 *                 returns 6 rows.
 */
MATCH (f:Fact)-[:ABOUT]->(c:Component)
WHERE f.predicate IN ['depends_on', 'owned_by']
  AND f.valid_from <= datetime($asOf) AND (f.valid_until IS NULL OR f.valid_until > datetime($asOf))
OPTIONAL MATCH (c)-[:OWNED_BY]->(owner:Team)
WITH f, c, owner,
     CASE f.predicate
       WHEN 'depends_on' THEN EXISTS { (c)-[:DEPENDS_ON]->(d:Component) WHERE d.name = f.object }
       ELSE owner.name = f.object
     END AS matches
WHERE NOT coalesce(matches, false)
RETURN c.name AS component, f.predicate AS predicate, f.object AS memorySays,
       CASE f.predicate
         WHEN 'depends_on' THEN COLLECT { MATCH (c)-[:DEPENDS_ON]->(d:Component) RETURN d.name ORDER BY d.name }
         ELSE [owner.name]
       END AS catalogueSays,
       f.valid_from AS since, f.id AS factId
ORDER BY component, predicate, memorySays;

// ## Entity-resolution review queue

/*
 * @name           Entity-resolution review queue
 * @description    Lists names heard in conversation that the entity
 *                 resolver proposed, pending review, as the same as a
 *                 catalogued component, with how often each was used and
 *                 how many runs it started acted on that component.
 *                 Crosses grounding, short-term and reasoning memory.
 * @params         None
 * @prerequisites  None.
 * @returns        One row per catalogued component and extracted name
 *                 joined by pending SAME_AS within three hops: catalogued,
 *                 heardAs, hops, scores (confidence per hop), mentions,
 *                 runsActingOnIt, examples (up to three messages, oldest
 *                 first), and p, the proposals, for display.
 * @usage          Asked by the operator clearing the backlog. A name the
 *                 agent kept acting on as the catalogued component is
 *                 evidence for confirming; hops above 1 need every link
 *                 confirmed. Three hops reaches a misspelling of a variant;
 *                 longer chains are too weak to review as one.
 * @tags           grounding, short-term, reasoning, quality, entity-resolution, path
 * @sample         Bundled sample data only: returns 5 rows.
 */
MATCH p = SHORTEST 1 (c:Component {source: 'catalog'})
          (()-[r:SAME_AS WHERE r.status = 'pending']-()){1,3}
          (x:Component {source: 'extracted'})
RETURN c.name AS catalogued, x.name AS heardAs, length(p) AS hops,
       [r IN relationships(p) | r.confidence] AS scores,
       COUNT { (x)<-[:MENTIONS]-(:Message) } AS mentions,
       size(COLLECT {
         MATCH (x)<-[:MENTIONS]-(:Message)<-[:INITIATED_BY]-(t:ReasoningTrace)
         WHERE EXISTS { (t)-[:HAS_STEP]->(:ReasoningStep)-[:TOUCHED]->(c) }
         RETURN DISTINCT t.id
       }) AS runsActingOnIt,
       COLLECT { MATCH (x)<-[:MENTIONS]-(m:Message) RETURN m.content ORDER BY m.timestamp LIMIT 3 } AS examples,
       p
ORDER BY catalogued, hops, heardAs;

// ## Dependency-aware recall

/*
 * @name           Dependency-aware recall
 * @description    Recalls recent runs on a component and on what it
 *                 depends on within three primary hops, and incidents on
 *                 them, with each run's outcome. Crosses grounding and
 *                 reasoning memory.
 * @params         componentId - Component.componentId of the component
 *                     about to be acted on.
 *                 asOf - ISO 8601 instant to look back from, usually now.
 *                 windowHours - How far back to look. Start at 24: a day
 *                     covers the run-up to most incidents. Raise to a week
 *                     for recurring problems.
 * @prerequisites  None.
 * @returns        One row per component with a run or incident in the
 *                 window: component, hops (0 for itself), runs (id, start,
 *                 task, success, error kind, steps as tool:status),
 *                 incidents (id, severity, opened, resolved), and p, the
 *                 dependency route, for display.
 * @usage          Asked by the agent investigating a failure: restarts
 *                 failing on the component while one further down the chain
 *                 succeeded point at a shared upstream cause. Three hops
 *                 covers a service's own stores and the services between; a
 *                 cause four hops away is missed and looks like no history.
 *                 Failover dependencies are not walked: a standby is not a
 *                 cause.
 * @tags           grounding, reasoning, recall, dependency, path
 * @sample         Bundled sample data only: $componentId =
 *                 'component:default/checkout-api', $asOf =
 *                 '2026-10-14T10:30:00Z', $windowHours = 24.
 */
MATCH p = SHORTEST 1 (start:Component {componentId: $componentId})
          (()-[d:DEPENDS_ON WHERE d.mode = 'primary']->()){0,3}
          (c:Component)
WITH c, p, datetime($asOf) AS asOf, datetime($asOf) - duration({hours: $windowHours}) AS since
WITH c, p,
     COLLECT {
       MATCH (t:ReasoningTrace)-[:HAS_STEP]->(:ReasoningStep)-[:TOUCHED]->(c)
       WHERE since < t.started_at <= asOf
       WITH DISTINCT t
       RETURN {run: t.id, startedAt: t.started_at, task: t.task, success: t.success,
               errorKind: t.error_kind,
               steps: COLLECT { MATCH (t)-[:HAS_STEP]->(s:ReasoningStep)
                                RETURN s.tool_name + ':' + s.status ORDER BY s.step_number }}
       ORDER BY t.started_at
     } AS runs,
     COLLECT {
       MATCH (i:Incident)-[:AFFECTED]->(c)
       WHERE i.opened_at <= asOf AND (i.resolved_at IS NULL OR i.resolved_at > since)
       RETURN {incident: i.incidentId, severity: i.severity, openedAt: i.opened_at, resolvedAt: i.resolved_at}
       ORDER BY i.opened_at
     } AS incidents
WHERE size(runs) > 0 OR size(incidents) > 0
RETURN c.name AS component, length(p) AS hops, runs, incidents, p
ORDER BY hops, component;

// ## Preferences in the neighbourhood

/*
 * @name           Preferences in the neighbourhood
 * @description    Lists preferences, from any user, holding at an instant
 *                 on a component or on what it depends on within three
 *                 primary hops. Crosses grounding, long-term and short-term
 *                 memory.
 * @params         componentId - Component.componentId of the component
 *                     about to be acted on.
 *                 asOf - ISO 8601 instant at which they must hold.
 * @prerequisites  None.
 * @returns        One row per preference: component, hops, category,
 *                 preference, givenBy, team, validFrom, and p, the route to
 *                 the preference, for display.
 * @usage          Asked by the agent before a disruptive action: an
 *                 instruction on a dependency ("page its owners first")
 *                 applies when the action reaches it. Three hops matches
 *                 Dependency-aware recall; failover dependencies are not
 *                 walked.
 * @tags           grounding, long-term, short-term, preferences, dependency, path
 * @sample         Bundled sample data only: $componentId =
 *                 'component:default/checkout-api', $asOf =
 *                 '2026-10-14T10:30:00Z'.
 */
MATCH p = SHORTEST 1 (start:Component {componentId: $componentId})
          (()-[d:DEPENDS_ON WHERE d.mode = 'primary']->()){0,3}
          (c:Component)<-[:APPLIES_TO]-(pref:Preference)
WHERE pref.valid_from <= datetime($asOf) AND (pref.valid_until IS NULL OR pref.valid_until > datetime($asOf))
MATCH (pref)<-[:HAS_PREFERENCE]-(u:User)
OPTIONAL MATCH (u)-[:MEMBER_OF]->(team:Team)
RETURN c.name AS component, length(p) - 1 AS hops, pref.category AS category,
       pref.preference AS preference, u.name AS givenBy, team.name AS team,
       pref.valid_from AS validFrom, p
ORDER BY hops, component, validFrom;

// ## Who knows about this

/*
 * @name           Who knows about this
 * @description    Ranks the people who have talked about a component or
 *                 what it depends on within two primary hops, and whether
 *                 each one's team owns it. Crosses short-term memory and
 *                 grounding.
 * @params         componentId - Component.componentId of the component.
 *                 limit - Maximum number of people. Start at 10.
 * @prerequisites  None.
 * @returns        At most $limit rows: user, team, teamOwnsIt, messages
 *                 (the user's own messages mentioning these components),
 *                 components, lastMentioned, most messages first.
 * @usage          Asked by the agent when the owner is not answering, or by
 *                 an engineer seeking hands-on experience. Only messages the
 *                 user wrote count. People outside the owning team often
 *                 know more about how a component behaves in use. Two hops
 *                 keeps the list to the component's own stack.
 * @tags           short-term, grounding, people, expertise
 * @sample         Bundled sample data only: $componentId =
 *                 'component:default/session-cache', $limit = 10 returns 7
 *                 rows.
 */
MATCH (start:Component {componentId: $componentId})
MATCH SHORTEST 1 (start)(()-[d:DEPENDS_ON WHERE d.mode = 'primary']->()){0,2}(c:Component)
MATCH (u:User)-[:HAS_CONVERSATION]->(:Conversation)-[:HAS_MESSAGE]->(m:Message {role: 'user'})-[:MENTIONS]->(c)
OPTIONAL MATCH (u)-[:MEMBER_OF]->(team:Team)
WITH start, u, team, count(DISTINCT m) AS messages, collect(DISTINCT c.name) AS components,
     max(m.timestamp) AS lastMentioned
RETURN u.name AS user, team.name AS team,
       EXISTS { (start)-[:OWNED_BY]->(team) } AS teamOwnsIt,
       messages, components, lastMentioned
ORDER BY messages DESC, lastMentioned DESC
LIMIT $limit;

// ## How two conversations connect

/*
 * @name           How two conversations connect
 * @description    Finds the shortest link between two conversations
 *                 through the components they concern (mentioned, acted on
 *                 by a run they started, or described by a fact learned in
 *                 them), across dependencies. Crosses all four layers.
 * @params         conversationA - Conversation.id of the first.
 *                 conversationB - Conversation.id of the second.
 * @prerequisites  None.
 * @returns        At most one row: hops, components (on the route, in
 *                 order), links (relationship types), and p, the route, for
 *                 display. No row when nothing links them within the bound.
 * @usage          Asked by the developer or the operator wondering whether
 *                 two conversations were about the same problem. Fewest
 *                 relationships wins, not strongest evidence. Dependencies
 *                 are walked either way, up to six, the depth of a typical
 *                 service stack; too small a bound reports related
 *                 conversations as unconnected. Messages are reached only
 *                 at the ends.
 * @tags           short-term, long-term, reasoning, grounding, path, connection
 * @sample         Bundled sample data only: $conversationA = 'conv-0236',
 *                 $conversationB = 'conv-0240' returns 1 path.
 * @pattern        (conversation)-message-[via its run's steps or extracted
 *                 facts]-(component)-dependencies-(component)-[mirror]-
 *                 message-(conversation), shortest.
 */
MATCH (a:Conversation {id: $conversationA}), (b:Conversation {id: $conversationB})
MATCH p = SHORTEST 1 (a)-[:HAS_MESSAGE]->(:Message)
          ((x)-[r:INITIATED_BY|HAS_STEP|EXTRACTED_FROM]-(y)
             WHERE (r:HAS_STEP AND startNode(r) = x) OR (NOT r:HAS_STEP AND endNode(r) = x)){0,2}
          ()-[:MENTIONS|TOUCHED|ABOUT]->(:Component)
          (()-[:DEPENDS_ON]-()){0,6}
          (:Component)<-[:MENTIONS|TOUCHED|ABOUT]-()
          ((x2)-[r2:INITIATED_BY|HAS_STEP|EXTRACTED_FROM]-(y2)
             WHERE (r2:HAS_STEP AND endNode(r2) = x2) OR (NOT r2:HAS_STEP AND startNode(r2) = x2)){0,2}
          (:Message)<-[:HAS_MESSAGE]-(b)
RETURN length(p) AS hops,
       [n IN nodes(p) WHERE n:Component | n.name] AS components,
       [rel IN relationships(p) | type(rel)] AS links,
       p;

// ## Similar past tasks by touched components

/*
 * @name           Similar past tasks by touched components
 * @description    Finds earlier runs that acted on mostly the same
 *                 components as a given run, by Jaccard overlap, with their
 *                 outcomes. Crosses reasoning memory and grounding.
 * @params         traceId - ReasoningTrace.id of the run to compare.
 *                 minJaccard - Smallest overlap reported, 0 to 1. Start at
 *                     0.5: half the combined components in common. Lower
 *                     it when runs touch many components.
 *                 limit - Maximum number of runs. Start at 10.
 * @prerequisites  None.
 * @returns        At most $limit rows: traceId, task, startedAt, success,
 *                 errorKind, jaccard, shared and components (what the
 *                 earlier run touched), most similar first.
 * @usage          Asked by the agent before acting, to reuse what worked:
 *                 an earlier failure on the same components with the same
 *                 tool is a warning. Only earlier runs count. The graph
 *                 substitute for vector search over task text: it matches
 *                 what runs did, not how tasks were worded.
 * @tags           reasoning, grounding, recall, similarity
 * @sample         Bundled sample data only: $traceId = 'trace-0323',
 *                 $minJaccard = 0.5, $limit = 10.
 */
MATCH (t:ReasoningTrace {id: $traceId})
WITH t, COLLECT { MATCH (t)-[:HAS_STEP]->(:ReasoningStep)-[:TOUCHED]->(c:Component) RETURN DISTINCT c } AS mine
MATCH (other:ReasoningTrace)-[:HAS_STEP]->(:ReasoningStep)-[:TOUCHED]->(c:Component)
WHERE other.started_at < t.started_at AND c IN mine
WITH mine, other, count(DISTINCT c) AS shared
WITH mine, other, shared,
     COLLECT { MATCH (other)-[:HAS_STEP]->(:ReasoningStep)-[:TOUCHED]->(c:Component) RETURN DISTINCT c.name ORDER BY c.name } AS theirs
WITH other, shared, theirs, toFloat(shared) / (size(mine) + size(theirs) - shared) AS jaccard
WHERE jaccard >= $minJaccard
RETURN other.id AS traceId, other.task AS task, other.started_at AS startedAt,
       other.success AS success, other.error_kind AS errorKind,
       round(jaccard, 2) AS jaccard, shared, theirs AS components
ORDER BY jaccard DESC, startedAt DESC
LIMIT $limit;

// ## Graph Data Science (optional)

// These statements need the Graph Data Science (GDS) library, which some
// Aura tiers lack: confirm it is installed before offering them. Run them
// in order: project, stream communities, drop. The projection is an
// in-memory copy in the GDS graph catalog; nothing here writes to the
// database. Drop an existing `component-topics` before projecting again.

// ## Project the topic graph

/*
 * @name           Project the topic graph
 * @description    Builds the GDS projection 'component-topics': components
 *                 joined when a message mentions both, weighted by how many
 *                 do. Crosses short-term memory and grounding.
 * @params         None
 * @prerequisites  GDS installed; no component-topics projection yet.
 * @returns        One row: graph, nodes and relationships.
 * @usage          Run before Topic communities, and drop it afterwards to
 *                 free its memory. Components never mentioned with another
 *                 are left out.
 * @tags           short-term, grounding, gds, projection
 */
MATCH (m:Message)-[:MENTIONS]->(a:Component)
MATCH (m)-[:MENTIONS]->(b:Component)
WHERE elementId(a) < elementId(b)
WITH a, b, count(DISTINCT m) AS together
WITH gds.graph.project('component-topics', a, b,
       {relationshipProperties: {together: together}},
       {undirectedRelationshipTypes: ['*']}) AS g
RETURN g.graphName AS graph, g.nodeCount AS nodes, g.relationshipCount AS relationships;

// ## Topic communities (optional, GDS)

/*
 * @name           Topic communities
 * @description    Runs Louvain over the topic graph to group components
 *                 that conversations bring up together. Crosses short-term
 *                 memory and grounding.
 * @params         limit - Maximum number of communities, largest first.
 *                     Start at 10.
 * @prerequisites  GDS installed; the component-topics projection.
 * @returns        At most $limit rows: communityId, size, and components
 *                 (alphabetical).
 * @usage          Asked by the developer or the operator to see what users
 *                 discuss together, which can differ from the catalogue's
 *                 grouping. Louvain is not deterministic: compare
 *                 memberships, not IDs. Streams results; writes nothing.
 * @tags           short-term, grounding, gds, community-detection, louvain
 */
CALL gds.louvain.stream('component-topics', {relationshipWeightProperty: 'together'})
YIELD nodeId, communityId
WITH communityId, gds.util.asNode(nodeId).name AS component
ORDER BY component
WITH communityId, collect(component) AS components
RETURN communityId, size(components) AS size, components
ORDER BY size DESC
LIMIT $limit;

// ## Drop the topic graph

/*
 * @name           Drop the topic graph
 * @description    Removes the component-topics projection, freeing its
 *                 memory.
 * @params         None
 * @prerequisites  GDS installed; the component-topics projection exists.
 * @returns        One row describing the dropped projection.
 * @usage          Run last. Fails when the projection does not exist.
 * @tags           gds, projection, clean-up
 */
CALL gds.graph.drop('component-topics');

// ## Keyword search over messages and facts

/*
 * @name           Keyword search over messages and facts
 * @description    Searches message text and fact statements, returning
 *                 each hit with its provenance. Crosses short-term and
 *                 long-term memory.
 * @params         query - Lucene query string, such as 'replica*' or
 *                     'payments AND region'.
 *                 limit - Maximum number of hits. Start at 20.
 * @prerequisites  The memory_text fulltext index from SETUP.md; fails
 *                 without it.
 * @returns        At most $limit rows, best first: kind (message or fact),
 *                 text, at (timestamp or valid_from), who, agent, open (for
 *                 a fact, true while it holds), id and score.
 * @usage          Asked by the agent or the operator who knows a word but
 *                 not the entity: a misspelt name, a region, an error.
 *                 Hits are leads; follow a fact into Belief lineage. The
 *                 default analyser splits hyphenated names, so quote them.
 * @tags           short-term, long-term, search, fulltext
 */
CALL db.index.fulltext.queryNodes('memory_text', $query, {limit: $limit})
YIELD node, score
OPTIONAL MATCH (node)-[:EXTRACTED_FROM]->(src:Message)
WITH node, score, coalesce(src, node) AS msg
MATCH (msg)<-[:HAS_MESSAGE]-(c:Conversation)<-[:HAS_CONVERSATION]-(u:User)
RETURN CASE WHEN node:Message THEN 'message' ELSE 'fact' END AS kind,
       CASE WHEN node:Message THEN node.content ELSE node.subject + ' ' + node.predicate + ' ' + node.object END AS text,
       CASE WHEN node:Message THEN node.timestamp ELSE node.valid_from END AS at,
       u.name AS who, c.agent AS agent,
       CASE WHEN node:Fact THEN node.valid_until IS NULL END AS open,
       node.id AS id, score
ORDER BY score DESC
LIMIT $limit;

// ## Node-key constraints

// Import creates these from `ONTOLOGY.json`. They are listed to check the
// live database with `SHOW CONSTRAINTS`, not to create by hand.

CREATE CONSTRAINT identifier_User_key IF NOT EXISTS FOR (n:User) REQUIRE (n.identifier) IS NODE KEY;
CREATE CONSTRAINT id_Conversation_key IF NOT EXISTS FOR (n:Conversation) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT id_Message_key IF NOT EXISTS FOR (n:Message) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT id_ReasoningTrace_key IF NOT EXISTS FOR (n:ReasoningTrace) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT id_ReasoningStep_key IF NOT EXISTS FOR (n:ReasoningStep) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT id_Fact_key IF NOT EXISTS FOR (n:Fact) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT id_Preference_key IF NOT EXISTS FOR (n:Preference) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT componentId_Component_key IF NOT EXISTS FOR (n:Component) REQUIRE (n.componentId) IS NODE KEY;
CREATE CONSTRAINT teamId_Team_key IF NOT EXISTS FOR (n:Team) REQUIRE (n.teamId) IS NODE KEY;
CREATE CONSTRAINT incidentId_Incident_key IF NOT EXISTS FOR (n:Incident) REQUIRE (n.incidentId) IS NODE KEY;
