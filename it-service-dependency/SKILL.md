---
name: it-service-dependency
description: Connect business services to the components, APIs and infrastructure resources behind them, the systems and domains they belong to and the teams that own them, as a graph built on the Backstage software catalogue's entity model. For site reliability and platform engineers, IT operations and service management, and enterprise architects. Provides a reference ontology, bundled sample data, and Cypher for a business service's entry points, the infrastructure behind the most business services, the outage impact of a failed component or resource with failover taken into account, single points of failure between a business service and a type of infrastructure, circular dependencies, dependency chains between two systems, and unowned components on the dependency trees of the most critical services.
metadata:
  neo4j-card-title: "IT Service Graph: Dependencies and Outage Impact"
  neo4j-card-category: General
  neo4j-card-description: Business services, the systems, components, APIs and infrastructure resources behind them, the teams that own them, and how an outage propagates up to the business.
---

# IT Service Graph: Dependencies and Outage Impact

Use this skill for site reliability and platform engineers, IT operations and service-management teams, and enterprise architects who need to know which business services a failing component or resource takes down, which single dependencies a service cannot route around, where dependencies loop, how two systems are connected, and who owns the software on the most critical paths.

Source references:

- <https://backstage.io/docs/features/software-catalog/descriptor-format> — Backstage software catalogue entity kinds and fields
- <https://backstage.io/docs/features/software-catalog/system-model> — the Backstage system model
- <https://backstage.io/docs/features/software-catalog/well-known-relations> — Backstage relations (ownership, APIs, dependencies, part-of)
- <https://neo4j.com/developer/industry-use-cases/agnostic/it-service-graph/it-service-graph/> — Neo4j IT service graph use case

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Dependencies in a software catalogue are declared by teams, not observed, so a missing declaration makes a service look unaffected. Treat query results as leads for an engineer to confirm against tracing, monitoring and runbooks, not as an incident determination.

## Source ontology and license

The reference ontology is built on the entity model of the **Backstage** software catalogue, the open-source developer portal project, published under the Apache License 2.0. Its kinds — Component, API, Resource, System, Domain and Group — and its relations — part of, owned by, provides API, consumes API and depends on — come from Backstage, and `reference` fields in `ONTOLOGY.json` link to the Backstage documentation pages they draw on. Identifiers follow Backstage's entity-reference form (`kind:namespace/name`), so a catalogue exported from Backstage maps onto it directly.

Three things are added that Backstage does not define: the `BusinessService` label with its `tier` and its `SUPPORTED_BY` link to entry components, a `criticality` rating on components, and a `mode` on dependencies that marks a failover. Some aliases use the vocabulary of IT service management (business service, application service, technical service), including ServiceNow's Common Service Data Model; those names are used as aliases only, and nothing from that model is reproduced. This is a simplification for a demo, not Backstage itself, and it is not endorsed by the Backstage project. The attribution, the Backstage NOTICE text, the licence, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: an outage starts in one database, cache or service and reaches the business through chains of components and APIs no one diagram shows. Following those connections answers what a failure takes down, what a service cannot do without, and who to call.
- The reference ontology is built on the Backstage software catalogue's entity model — components, APIs, resources, systems, domains and owning teams — with business services, service tiers and failover added on top.
- The bundled sample data is a synthetic catalogue of business services and the software behind them that deliberately seeds each pattern the queries look for, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Business services: `(BusinessService {businessServiceId, name, tier})-[:SUPPORTED_BY]->(Component)`, to the entry components through which the service reaches its users. `tier` is an integer; 1 is the most critical.
- Software: `Component {componentId, name, type, lifecycle, criticality}`, `API {apiId, name, type, lifecycle}` and `InfrastructureResource {resourceId, name, type}`. `(Component)-[:PROVIDES_API]->(API)` and `(Component)-[:CONSUMES_API]->(API)`; `(Component)-[:DEPENDS_ON {mode}]->(Component|InfrastructureResource)` and `(InfrastructureResource)-[:DEPENDS_ON {mode}]->(InfrastructureResource)`.
- Direction of dependency: a dependant needs what it points at. Walk `DEPENDS_ON` and `CONSUMES_API` forwards and `PROVIDES_API` backwards (from an API to its provider) to go from a business service down to what it needs; reverse all three to go up from a failure to what it affects.
- Failover: `mode` is `primary` or `failover`. A primary dependency is covered when the same dependant also holds a failover `DEPENDS_ON` on another node of the same label and `type`.
- Grouping and ownership: `(Component|API|InfrastructureResource)-[:PART_OF]->(System)-[:PART_OF]->(Domain)`; `(Component|InfrastructureResource|System)-[:OWNED_BY]->(Team)`. At most one of each per node; a component with no `OWNED_BY` has no accountable team.
- Identifiers are Backstage entity references, lower-case, such as `component:default/<name>`; business services carry the organisation's own identifiers.
- How it departs from Backstage: Backstage's Resource and Group kinds are labelled `InfrastructureResource` and `Team`, so they cannot be confused with access-controlled resources and identity groups; Backstage's User kind, group hierarchy and membership, sub-components, API and domain ownership, and entity metadata such as tags, links and annotations are left out.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Application service`, `Technical service` or `Owning team` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Business outcome | `BusinessService`, `SUPPORTED_BY` | A node per service the business cares about, with a criticality tier, linked to the software its users reach it through |
| Deployable unit | `Component` | A node per piece of software that can fail on its own; the unit outages and ownership are reported against |
| Interface | `API`, `PROVIDES_API`, `CONSUMES_API` | A node between provider and consumers, so a dependency through an interface can be walked to whoever provides it |
| Infrastructure | `InfrastructureResource` | A node per database, cache, broker or cluster, with a type that says which resources can stand in for each other |
| Dependency with redundancy | `DEPENDS_ON` and its `mode` | A directed "needs" edge that says whether it is relied on in normal operation or only as a failover |
| Grouping | `System`, `Domain`, `PART_OF` | Containers that a route enters only at its two ends, for asking how two groups of software connect |
| Accountable owner | `Team`, `OWNED_BY` | An ownership edge whose absence is meaningful |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the Backstage source, licensing, copyright or attribution, or exactly which parts of the Backstage entity model were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.21 or later (including Aura), Cypher 5: the queries use quantified path patterns, the `SHORTEST k` path selector and `COLLECT {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$businessServiceId` given for Business service overview) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Keep dependency walks bounded: ten steps below a business service's entry components, eight in the cycle and system-route queries. A bound that is too small makes an affected service look unaffected or a route look absent. Routes are by fewest steps, not by traffic or latency.
- "Covered by failover" assumes the failover target is healthy and has the capacity to take over. Present it as redundancy to verify, not as proof the service stays up.
- Out of scope: who can access what (identities, entitlements, effective permissions) belongs to the identity and effective-access package (`iam-effective-access`), and network reachability and attack paths belong to **Attack Path Analysis**. Point the user there rather than extending these queries into either.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
