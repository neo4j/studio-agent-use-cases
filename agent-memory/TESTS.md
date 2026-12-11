# Agent Memory — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.21+ database (Aura or local). Only the Graph Data Science section needs GDS, and only Keyword search over messages and facts needs the `SETUP.md` index; no query needs APOC.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all eighteen CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand. Empty cells are optional endpoints and properties (a fact with no successor, a preference with no component, an extracted component with no team) and must arrive as null, not as empty strings.
3. Run the one `SETUP.md` statement (the `memory_text` fulltext index) before Keyword search over messages and facts. No other query needs it.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. Every `$asOf` is passed as an ISO 8601 string and converted inside the query; no query reads the clock. The sample covers 2026-09-07 to 2026-11-01, so `2026-11-01T00:00:00Z` means "at the end of the sample".
6. `SHOW CONSTRAINTS` should list the ten node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Message.role`, `Component.name`, `Component.source`, `Team.name`, `SAME_AS.status` and `DEPENDS_ON.mode`; note whether Import creates existence constraints for them.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261211, standard library only). It checks the rules below before writing anything and fails loudly if one breaks: every `MENTIONS` target's name appears in the message; every fact's source message states its subject and object; every component a step `TOUCHED` is named in the step's action; every recalled fact was learned at or before the run started; no run starts before its initiating message; a superseded fact's `valid_until` equals its successor's `valid_from`; messages are at most 240 characters with no newlines; no CSV has a byte-order mark. Every figure below was derived from the CSVs by an independent script (`expected.py`) and observed in a Relate 1.6.0 test-mode run.

## Sample-data profile

A fictional online retailer's platform-engineering organisation: 6 teams, 24 users and 72 catalogued components, with two assistants, `ops-assistant` (200 conversations) and `release-assistant` (120), writing to one memory over eight weeks.

### Counts

| Label | Nodes | Notes |
| ----- | ----- | ----- |
| `User` | 24 | four per team, identifiers `u-<first>-<last>` |
| `Conversation` | 320 | 200 ops-assistant, 120 release-assistant; 2 to 19 messages each |
| `Message` | 3,071 | user 1,365, assistant 1,406, tool 222, system 78; at most 102 characters |
| `Fact` | 507 | 460 open at 2026-11-01; 36 superseded; 11 expired with no successor |
| `Preference` | 59 | tooling 18, change_management 16, communication 13, paging 12; 39 apply to a component; 12 have a `valid_until` |
| `ReasoningTrace` | 436 | 354 succeeded; error kinds tool_error 48, timeout 30, wrong_target 2, user_aborted 2 |
| `ReasoningStep` | 1,732 | success 1,649, error 33, timeout 30, failure 18, cancelled 2; 12 tools |
| `Component` | 80 | 72 catalogued (service 40, database 13, queue 6, cache 5, worker 4, website 3, search-index 1) and 8 extracted names with no type |
| `Team` | 6 | storefront, payments, platform, fulfilment, search and data teams |
| `Incident` | 30 | SEV1 2, SEV2 9, SEV3 12, SEV4 7; one still open (`INC-1030`) |

Fact predicates: has_alert 101, depends_on 77, runs_on 46, timeout_ms 41, max_replicas 36, slo_availability 31, written_in 31, runbook 30, on_call_rotation 28, owned_by 28, primary_region 24, engine 17, max_connections 17. Versions form 33 supersession chains (30 of two versions, 3 of three), 69 facts in all.

### Relationships within a layer

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `HAS_CONVERSATION` (User → Conversation) | 320 | `conversations.csv` |
| `HAS_MESSAGE` (Conversation → Message) | 3,071 | `messages.csv` |
| `HAS_STEP` (ReasoningTrace → ReasoningStep) | 1,732 | `reasoning_steps.csv` |
| `SUPERSEDED_BY` (Fact → Fact) | 36 | `facts.csv` |
| `CONTRADICTS` (Fact → Fact) | 10 | `fact_contradictions.csv` |
| `SAME_AS` (Component → Component) | 14 | `same_as.csv` (rejected 6, pending 5, confirmed 2, auto_consolidated 1) |
| `DEPENDS_ON` (Component → Component) | 141 | `component_dependencies.csv` (138 primary, 3 failover) |
| `OWNED_BY` (Component → Team) | 72 | `components.csv` (extracted components have none) |
| `AFFECTED` (Incident → Component) | 44 | `incident_components.csv` |

### Cross-layer relationships

| Relationship | Layers | Count | Source | Seeded patterns that depend on it |
| ------------ | ------ | ----- | ------ | --------------------------------- |
| `INITIATED_BY` (ReasoningTrace → Message) | reasoning → short-term | 436 | `reasoning_traces.csv` | P5 (runs started by an extracted name), P6, P9 (who asked) |
| `EXTRACTED_FROM` (Fact → Message) | long-term → short-term | 507 | `facts.csv` | P2 (each version's speaker), P3, P6 (the ops-assistant source), P9 |
| `HAS_PREFERENCE` (User → Preference) | short-term → long-term | 59 | `preferences.csv` | P1 (the platform-team paging preference and its near misses) |
| `RECALLED` (ReasoningStep → Fact) | reasoning → long-term | 526 | `step_recalls.csv` | P3 (contested recall), P6 (the hand-off), P9 (stale recall) |
| `TOUCHED` (ReasoningStep → Component) | reasoning → grounding | 1,543 | `step_components.csv` | P1, P5, P6, P8 |
| `TOUCHED` (ReasoningStep → Incident) | reasoning → grounding | 147 | `step_incidents.csv` | P1 (the failed restarts are linked to their incidents) |
| `MENTIONS` (Message → Component) | short-term → grounding | 2,373 | `message_mentions.csv` (user 1,312, assistant 839, tool 222) | P5, P7 |
| `ABOUT` (Fact → Component) | long-term → grounding | 507 | `facts.csv` | P2, P3, P4 |
| `APPLIES_TO` (Preference → Component) | long-term → grounding | 39 | `preferences.csv` | P1 |
| `MEMBER_OF` (User → Team) | short-term → grounding | 24 | `users.csv` | P7 |

Identifiers: catalogued components are Backstage entity references (`component:default/<name>`), extracted names `component:extracted/<name-with-hyphens>`, teams `group:default/<name>`; incidents `INC-1001` to `INC-1030` in order of opening; everything else is numbered in time order (`conv-0001`, `msg-00001`, `trace-0001`, `step-00001`, `fact-0001`, `pref-001`).

### How the data was generated

A hand-written core of fixtures carries every pattern the queries look for, each with a near miss; a procedural background fills the memory to scale.

**Grounding.** 72 catalogued components in six levels, from websites down to stores, with `DEPENDS_ON` running only from a higher level to a lower one: no cycle, at most 6 deep, at most 6 dependants per component, and no 3-hop upstream neighbourhood above 16 components. Each team owns 10 to 14 components. Eight extracted components are names heard in conversation: "payments service", "payment-api", "paymnts api", "checkout svc", "order api", "inv service", "sesh cache" and "search svc".

**Seeded patterns.**

- **P1, shared upstream cause.** Three SEV2 incidents on 2026-10-14: `INC-1022` on checkout-api (09:12–10:20), `INC-1023` on cart-service (09:20–10:22) and `INC-1024` on order-service (09:31–10:25). Each affected component reaches `session-cache` over primary dependencies: cart-service directly, checkout-api through session-store-service (2 hops), order-service through order-state-service and session-store-service (3 hops). A run on each (`trace-0326` Amara Osei, `trace-0327` Jonah Feld, `trace-0328` Chloe Martin) queried logs and metrics, linked itself to the incident and then failed at `restart_pod` (error, timeout, error). At 10:02 Kwame Mensah (platform-team) asked to restart `session-cache`; run `trace-0329` succeeded. Ingrid Solberg's preference `pref-015` says to page platform-team before restarting session-cache. Near misses: loyalty-service reaches session-cache only at 4 hops (loyalty-engine → order-state-service → session-store-service → session-cache); `session-cache-replica` is a failover dependency of session-store-service only, and Hamid Karimi's preference on it (`pref-024`) is out of reach of a primary walk; Rosa Delgado's preference on session-store-service (`pref-005`) was withdrawn on 2026-10-01.
- **P2, belief lineage.** `payments-db` `primary_region`: eu-west-1 (`fact-0056`, Leila Haddad, ops-assistant, 2026-09-10), superseded by us-east-1 (`fact-0303`, Rosa Delgado, ops-assistant, 2026-09-29, a stated correction), superseded by eu-central-1 (`fact-0407`, Dmitri Volkov, release-assistant, 2026-10-16). Near miss: `search-index` `max_replicas` 6 (`fact-0193`, Nadia Petrova) superseded by 9 (`fact-0334`, Luis Ortega), which expired at 2026-10-20T18:00:00Z with no successor.
- **P3, contradiction.** `checkout-api` `runs_on` k8s-cluster-a (`fact-0330`, Priya Raman, ops-assistant, 2026-10-02) and k8s-cluster-b (`fact-0378`, Tomas Lindqvist, release-assistant, 2026-10-09); the later one `CONTRADICTS` the earlier and both stay open. Run `trace-0315` (2026-10-12) recalled the cluster-a fact and failed with `wrong_target`. Near misses: run `trace-0271` recalled the same fact on 2026-10-05, before the rival existed; the `cart-service` `runs_on` pair (`fact-0117`, `fact-0258`) contradicts but was resolved by supersession. Background noise: a second open contradiction on `ledger-db` `primary_region` (`fact-0259` eu-west-1, `fact-0446` eu-central-1).
- **P4, catalogue drift.** Six open facts disagree with the catalogue: checkout-api depends_on fraud-scorer (`fact-0359`), inventory-service depends_on catalog-db (`fact-0388`), search-api depends_on customer-db (`fact-0307`), refund-service depends_on orders-db (`fact-0414`), session-cache owned_by storefront-team (`fact-0326`; the catalogue says platform-team) and payments-db owned_by data-team (`fact-0226`; the catalogue says payments-team). No catalogued `DEPENDS_ON` matches any of the four pairs. Near miss: shipping-service depends_on carrier-gateway-legacy (`fact-0093`) was superseded by depends_on carrier-gateway (`fact-0288`), which matches. Every background depends_on and owned_by fact matches the catalogue.
- **P5, entity resolution.** "payments service" (Sofia Rossi, ops) and "payment-api" (Marco Bianchi, release) each have a pending `SAME_AS` to `payments-api`; "paymnts api" (Callum Reid) has a pending `SAME_AS` to "payment-api" only, two hops out. The runs those messages started acted on payments-api. Also pending: "order api" → order-service and "inv service" → inventory-service. Near misses: search-api `SAME_AS` research-api and three other catalogued pairs are rejected; "checkout svc" was auto-consolidated and "sesh cache" and "search svc" confirmed, so none of them is pending.
- **P6, agent hand-off.** Yuki Tanaka told `ops-assistant` on 2026-10-20 that inventory-service runs on k8s-cluster-c (`fact-0430`, conversation `conv-0266`). Three days later Ben Okafor asked `release-assistant` to deploy inventory-service 4.2.0 (`conv-0284`); run `trace-0386` recalled the fact and deployed to that cluster. Near miss: Ben's earlier release run `trace-0331` (2026-10-15) touched inventory-service before the fact existed.
- **P7, who knows.** Among users' own messages, session-cache is mentioned by Jonah Feld 7 times and Marco Bianchi 6 (neither in platform-team, the owner), Amara Osei twice, and each of the four platform-team members exactly once. Femi Adeyemi's message says "sesh cache", the extracted name, and does not count. No background user message names session-cache.
- **P8, tool reliability.** `restart_pod` fails on about 40% of calls against stateful components (databases, caches, queues, search indexes) and about 5% against stateless ones; `query_logs` fails on about 1%. Failures split error, timeout and failure about 5:3:2.
- **P9, stale recall.** Runs `trace-0262` (Sun-hee Park, 2026-10-02), `trace-0279` (Marco Bianchi, 2026-10-06, failed `wrong_target`) and `trace-0306` (Leila Haddad, 2026-10-09) recalled the eu-west-1 payments-db fact after it was superseded on 2026-09-29. Near miss: run `trace-0117` (Marco Bianchi, 2026-09-18) recalled it while it held. Three background runs also recalled a superseded fact (`trace-0131`, `trace-0194`, `trace-0272`).

**Background.** About 300 conversations, each on one component (60% from the user's own team): ops conversations report a symptom or ask for a health check, release conversations ask for a deploy. Runs follow the request with recall, logs, metrics, dependency checks, restarts and deploys, and stop at the first failing step. Users state facts during conversations (a new value for an unknown key, a correction or a bare restatement of a changed value, which also records a contradiction); restating an unchanged value adds no fact. Each user also states two or three preferences. Recall steps recall two or three facts that hold at the run's start. 27 background incidents (one still open) affect one to three components each. No component outside session-cache is touched by more than 8% of runs.

## Memory profile

**Parameters:** none.

**Invariant:** one row per label (ten), then one per cross-layer relationship and target label (ten: `TOUCHED` appears once for `Component` and once for `Incident`), each count equal to the profile above. Labels come first, then relationships, each ordered by layer and element. Every cross-layer relationship appears; a missing one means it was never written.

**Expected:** 20 rows. Labels: Component 80; Incident 30 (opened 2026-09-08T18:53:00Z to 2026-10-30T15:20:00Z); Team 6; Fact 507 (valid_from 2026-09-07T11:18:32Z to 2026-10-30T16:33:15Z); Preference 59 (2026-09-07T12:15:15Z to 2026-10-22T18:48:54Z); ReasoningStep 1,732; ReasoningTrace 436 (2026-09-07T11:12:09Z to 2026-10-30T18:48:37Z); Conversation 320 (2026-09-07T11:12:00Z to 2026-10-30T18:41:00Z); Message 3,071 (2026-09-07T11:12:00Z to 2026-10-30T18:56:47Z); User 24. Relationships: ABOUT (Component) 507; APPLIES_TO (Component) 39; EXTRACTED_FROM (Message) 507; TOUCHED (Component) 1,543; TOUCHED (Incident) 147; RECALLED (Fact) 526; INITIATED_BY (Message) 436; MEMBER_OF (Team) 24; MENTIONS (Component) 2,373; HAS_PREFERENCE (Preference) 59. Untimed labels and every relationship row have null earliest and latest.

## Conversation transcript

**Parameters:** $conversationId = 'conv-0237'

**Invariant:** the messages of Jonah Feld's P1 conversation in index order, each with the components its text names. The third message (index 2) is Jonah's own and mentions both cart-service and session-cache.

**Expected:** 4 rows, all with user Jonah Feld and agent ops-assistant: index 0 (user, mentions cart-service), 1 (assistant, cart-service), 2 (user, cart-service and session-cache), 3 (assistant, session-cache).

## Current facts about a component, with provenance

**Parameters:** $componentId = 'component:default/payments-db', $asOf = '2026-11-01T00:00:00Z'

**Invariant:** primary_region appears once, as eu-central-1 said by Dmitri Volkov through release-assistant (the latest P2 version); owned_by appears as data-team (the P4 drift fact, said by Elif Yilmaz). No superseded or expired fact appears. Every row has a source message and a speaker.

**Expected:** 12 rows, none contested: engine mysql; has_alert connection_saturation, disk_usage, memory_pressure, replication_lag; max_connections 100; on_call_rotation payments-team-primary; owned_by data-team; primary_region eu-central-1; runbook runbooks/payments-db; runs_on k8s-cluster-b; slo_availability 99.95.

**Sensitivity:** with $asOf = '2026-10-01T00:00:00Z', primary_region is us-east-1 (Rosa Delgado); with $componentId = 'component:default/checkout-api' and the same $asOf as above, both runs_on facts appear with contested true (P3).

## What we believed at a time

**Parameters:** $subject = 'payments-db', $asOf = '2026-10-01T00:00:00Z'

**Invariant:** primary_region is us-east-1, the second P2 version, with ended superseded; eu-west-1 and eu-central-1 do not appear.

**Expected:** 7 rows: engine mysql, has_alert memory_pressure, on_call_rotation payments-team-primary, owned_by data-team, primary_region us-east-1 (validUntil 2026-10-16T08:30:00Z, superseded), runs_on k8s-cluster-b, slo_availability 99.95; every row but primary_region has a null validUntil and ended.

**Sensitivity:** $asOf = '2026-09-15T00:00:00Z' gives primary_region eu-west-1; $subject = 'search-index' with $asOf = '2026-10-10T00:00:00Z' gives max_replicas 9 with ended expired (the P2 near miss).

## Preferences in force for a user

**Parameters:** $userIdentifier = 'u-ingrid-solberg', $asOf = '2026-10-14T10:00:00Z'

**Invariant:** includes Ingrid Solberg's paging preference on session-cache, "Page platform-team on-call before restarting session-cache."

**Expected:** 2 rows, both paging: "Always page the owning team when admin-portal has a SEV2 or worse." (admin-portal) and the session-cache preference.

**Sensitivity:** $userIdentifier = 'u-rosa-delgado' at the same instant returns no row: her session-store-service preference was withdrawn on 2026-10-01 and her other two start on 2026-10-21. At $asOf = '2026-09-20T00:00:00Z' she has 1 row, the session-store-service preference.

## Tool reliability by tool and component type

**Parameters:** $minCalls = 10

**Invariant:** restart_pod against databases and against caches fails far more often than restart_pod against services (P8); query_logs fails on 2% or less of calls against every component type.

**Expected:** 34 rows. Top three: restart_pod cache 11 calls, 6 failed, 54.5%; restart_pod database 41, 20, 48.8%; restart_pod service 26, 4, 15.4% (three of the four are the seeded P1 failures). query_logs: database 54 calls 1.9%, service 145 calls 0.0%, worker, cache, queue, website and search-index 0.0%. restart_pod on queues has fewer than 10 calls and does not appear.

**Sensitivity:** $minCalls = 5 adds restart_pod against queues (9 calls), search indexes (8), websites (8) and workers (5), among other rarely used pairs; $minCalls = 50 leaves only the commonest tools, and no restart_pod row.

## One run across all four layers

**Parameters:** $traceId = 'trace-0386'

**Invariant:** the request is Ben Okafor's "Deploy inventory-service 4.2.0 to production." through release-assistant; among the recalled facts is inventory-service runs_on k8s-cluster-c, sourced from Yuki Tanaka through ops-assistant on 2026-10-20 (the P6 hand-off); the acted-on rows are inventory-service.

**Expected:** 7 rows: request; recalled at step 2 (recall_memory): inventory-service has_alert pod_restarts, runs_on k8s-cluster-c, timeout_ms 1000; acted on inventory-service at steps 1 (check_change_window), 3 (deploy_service) and 4 (run_smoke_tests), all success.

**Sensitivity:** $traceId = 'trace-0331' (the P6 near miss) has no recalled row for the k8s-cluster-c fact; $traceId = 'trace-0326' (P1) shows acted-on rows for checkout-api and for incident `INC-1022`, and no recalled rows.

## Belief lineage

**Parameters:** $factId = 'fact-0407'

**Invariant:** the three P2 versions, oldest first, each from a different user and conversation: eu-west-1 (Leila Haddad), us-east-1 (Rosa Delgado), eu-central-1 (Dmitri Volkov). Each version's validUntil equals the next one's validFrom; the last has none.

**Expected:** 3 rows: version 1 eu-west-1, 2026-09-10T10:05:00Z to 2026-09-29T14:40:00Z, ops-assistant, `fact-0056`; version 2 us-east-1, to 2026-10-16T08:30:00Z, ops-assistant, `fact-0303`; version 3 eu-central-1, open, release-assistant, `fact-0407`.

**Sensitivity:** $factId = 'fact-0056' (any version) returns the same 3 rows. $factId = 'fact-0334' (the P2 near miss) returns 2 rows, 6 then 9, with the last version's validUntil set (2026-10-20T18:00:00Z). A fact never superseded returns 1 row.

## Runs that acted on a stale or contested belief

**Parameters:** $asOf = '2026-11-01T00:00:00Z'

**Invariant:** includes the three P9 runs (`trace-0262`, `trace-0279`, `trace-0306`), each recalling payments-db primary_region eu-west-1 with problem superseded, and the P3 run `trace-0315` with checkout-api runs_on k8s-cluster-a, problem contested. Excludes the near misses `trace-0117` (recalled while current) and `trace-0271` (before the rival existed).

**Expected:** 7 rows: the four seeded runs and three background runs that recalled a superseded fact: `trace-0131` (feature-flag-service timeout_ms 500), `trace-0194` (product-page-service runs_on k8s-cluster-b) and `trace-0272` (rate-limit-cache primary_region us-east-1). `trace-0279` and `trace-0315` failed with wrong_target.

**Sensitivity:** $asOf = '2026-10-05T00:00:00Z' keeps only `trace-0262`, `trace-0131` and `trace-0194` (runs started by then).

## Contradictions among current facts

**Parameters:** $asOf = '2026-11-01T00:00:00Z'

**Invariant:** includes checkout-api runs_on, k8s-cluster-a (Priya Raman, ops-assistant) against k8s-cluster-b (Tomas Lindqvist, release-assistant). Excludes cart-service runs_on, whose earlier fact was superseded.

**Expected:** 2 rows: checkout-api runs_on (the P3 pair) and ledger-db primary_region, eu-west-1 (Leila Haddad, ops-assistant, 2026-09-25) against eu-central-1 (Dmitri Volkov, release-assistant, 2026-10-21).

**Sensitivity:** $asOf = '2026-10-05T00:00:00Z' returns no row: the checkout-api rival and the later ledger-db fact did not exist yet.

## Memory against the catalogue

**Parameters:** $asOf = '2026-11-01T00:00:00Z'

**Invariant:** exactly the six P4 facts; no background fact; not the superseded carrier-gateway-legacy fact.

**Expected:** 6 rows: checkout-api depends_on fraud-scorer (catalogue: order-service, payments-api, pricing-service, session-store-service); inventory-service depends_on catalog-db; payments-db owned_by data-team (catalogue: payments-team); refund-service depends_on orders-db; search-api depends_on customer-db; session-cache owned_by storefront-team (catalogue: platform-team).

**Sensitivity:** $asOf = '2026-09-20T00:00:00Z' returns only shipping-service depends_on carrier-gateway-legacy, the near miss while it still held.

## Entity-resolution review queue

**Parameters:** none.

**Invariant:** payments-api is reached from "payments service" and "payment-api" at 1 hop and from "paymnts api" at 2 hops (through "payment-api"). No rejected, confirmed or auto-consolidated proposal is walked: research-api, payouts-api, "checkout svc", "sesh cache" and "search svc" do not appear.

**Expected:** 5 rows: inventory-service / inv service (1 hop, score 0.74, 2 mentions, 2 runs acting on it); order-service / order api (1, 0.78, 4, 4); payments-api / payment-api (1, 0.91, 3, 3); payments-api / payments service (1, 0.84, 2, 2); payments-api / paymnts api (2 hops, scores 0.91 and 0.81, 1, 1).

## Dependency-aware recall

**Parameters:** $componentId = 'component:default/checkout-api', $asOf = '2026-10-14T10:30:00Z', $windowHours = 24

**Invariant:** checkout-api (hops 0) shows the failed P1 run `trace-0326` and incident `INC-1022`; order-service (hops 1) shows the failed run `trace-0328` and `INC-1024`; session-cache (hops 2, through session-store-service) shows the successful restart `trace-0329`. cart-service does not appear: checkout-api does not depend on it.

**Expected:** 5 rows: checkout-api 0; order-service 1; payments-db 2 (background runs `trace-0322` and `trace-0323`, both successful); session-cache 2; shipping-rates-cache 3 (background run `trace-0321`). Steps are listed as tool:status in order; `trace-0326` ends `restart_pod:error`.

**Sensitivity:** $componentId = 'component:default/loyalty-service' at the same instant has no session-cache row: it is 4 primary hops away (the P1 near miss). $windowHours = 1 returns 3 rows: checkout-api with its incident only (the failed run started before the window), order-service and session-cache.

## Preferences in the neighbourhood

**Parameters:** $componentId = 'component:default/checkout-api', $asOf = '2026-10-14T10:30:00Z'

**Invariant:** includes Ingrid Solberg's paging preference on session-cache (hops 2). Excludes Hamid Karimi's preference on session-cache-replica (failover only) and Rosa Delgado's on session-store-service (withdrawn 2026-10-01).

**Expected:** 3 rows: payments-api 1 (Leila Haddad, change_management), fulfilment-queue 2 (Yuki Tanaka, tooling), session-cache 2 (Ingrid Solberg, paging, platform-team).

**Sensitivity:** $asOf = '2026-09-20T00:00:00Z' returns 4 rows, among them Rosa Delgado's session-store-service preference at hops 1, while it held.

## Who knows about this

**Parameters:** $componentId = 'component:default/session-cache', $limit = 10

**Invariant:** Jonah Feld and Marco Bianchi rank first and second, neither in the owning team (teamOwnsIt false); every platform-team member who appears has exactly 1 message (teamOwnsIt true). Femi Adeyemi does not appear.

**Expected:** 7 rows: Jonah Feld 7, Marco Bianchi 6, Amara Osei 2, then Hamid Karimi, Kwame Mensah, Rosa Delgado and Ingrid Solberg with 1 each (newest mention first). components is session-cache on every row.

## How two conversations connect

**Parameters:** $conversationA = 'conv-0236', $conversationB = 'conv-0240'

**Invariant:** one route from Amara Osei's checkout-api conversation (P1) to Kwame Mensah's session-cache conversation through checkout-api, session-store-service and session-cache, entering and leaving through messages that mention them.

**Expected:** 1 row: hops 6, components checkout-api, session-store-service, session-cache, links HAS_MESSAGE, MENTIONS, DEPENDS_ON, DEPENDS_ON, MENTIONS, HAS_MESSAGE. Which message at each end carries the route is not fixed: both conversations have more than one message that mentions the component.

**Sensitivity:** $conversationA = 'conv-0266', $conversationB = 'conv-0284' (P6, two assistants) gives hops 4 through inventory-service alone. With the middle bound lowered to {0,1} the P1 pair has no route.

## Similar past tasks by touched components

**Parameters:** $traceId = 'trace-0323', $minJaccard = 0.5, $limit = 10

**Invariant:** every row started before the given run and shares at least half of the combined components; runs that touched payments-db alone score 1.0.

**Expected:** 5 rows: `trace-0322` (1.0, succeeded), `trace-0152` (1.0, failed), `trace-0151` (1.0, succeeded), `trace-0279` (0.5, failed with wrong_target: the P9 run, which touched payments-api and payments-db) and `trace-0160` (0.5, succeeded).

**Sensitivity:** $minJaccard = 1.0 keeps the first three; $minJaccard = 0.3 adds no row here because every other run touches unrelated components.

## Project the topic graph

**Parameters:** none.

**Invariant:** projects every component mentioned in the same message as another component, with one undirected relationship per co-mentioned pair.

**Expected:** 70 nodes and 216 relationships (108 pairs, each counted in both directions).

## Topic communities (optional, GDS)

**Parameters:** $limit = 10

**Invariant:** community sizes sum to the 70 projected components when $limit is at least the number of communities. Louvain is not deterministic, so community IDs and boundaries vary between runs.

**Expected:** components that conversations discuss together tend to share a community: search-indexer with query-cache and search-index, stock-sync-worker with fulfilment-queue, product-page-service with cart-events-queue. session-cache is co-mentioned only with cart-service (twice), payments-api, payment-processor and admin-portal (once each).

## Drop the topic graph

**Parameters:** none.

**Invariant:** removes the component-topics projection; running it again fails because the projection no longer exists.

**Expected:** 1 row describing component-topics.

## Keyword search over messages and facts

**Parameters:** $query = '"eu-central-1"', $limit = 20

**Invariant:** every hit's text contains eu-central-1. Includes the third P2 version (fact, payments-db primary_region eu-central-1, open, source Dmitri Volkov through release-assistant) and the later ledger-db fact (open).

**Expected:** 20 rows of 21 candidates: 14 messages and 7 facts contain the phrase (facts about customer-db, search-index, payments-queue, shipping-rates-cache, payments-db, analytics-warehouse and ledger-db). Scores and the order among equal scores depend on the analyser.

**Sensitivity:** without the `SETUP.md` index the query fails with an error. An unquoted eu-central-1 is split by the default analyser into eu, central and 1, and matches every message containing any of them.
