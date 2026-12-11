---
name: iam-effective-access
description: Resolve users, nested groups, roles and permissions across identity providers and applications into the access each user effectively holds, why they hold it, and where separation-of-duties rules are broken, as a graph whose users, groups, roles and entitlements follow the SCIM 2.0 core schema (RFC 7643). For identity governance (IGA) and IAM teams, internal audit and security architects. Provides a reference ontology, bundled sample data, and Cypher for a user's effective access, every route that grants one permission, disabled or departed users who still hold sensitive access, the users a change to a role reaches, toxic combinations of conflicting permissions held by one user, and loops in group nesting.
metadata:
  neo4j-card-title: "Identity and Access: Effective Access and Separation of Duties"
  neo4j-card-category: General
  neo4j-card-description: Users, nested groups, roles and permissions across identity providers and applications, resolved to who can actually do what, why, and where duties conflict.
---

# Identity and Access: Effective Access and Separation of Duties

Use this skill for identity governance (IGA) and IAM teams, internal auditors and security architects who need to know what a person can actually do once nested groups and role assignments are resolved, through which groups and roles they got it, which leavers still hold sensitive access, who a role change will reach, which users hold both sides of a separation-of-duties conflict, and where group nesting loops back on itself.

Source references:

- <https://www.rfc-editor.org/rfc/rfc7643> — SCIM 2.0 core schema (RFC 7643): the User and Group resources, group membership, roles and entitlements
- <https://neo4j.com/developer/industry-use-cases/agnostic/iam/access-and-authorization/effective-access-analysis/> — Neo4j effective access analysis use case
- <https://github.com/cartography-cncf/cartography> — Cartography (CNCF), release 0.145.0: the names its identity-provider and cloud IAM modules use, taken as aliases only

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Effective access computed here is only as complete as the memberships, assignments and grants loaded; access granted outside them (local accounts, shared credentials, application-internal rules) is invisible. Treat results as findings for an access reviewer or auditor to confirm, not as an audit opinion or a compliance determination.

## Source ontology and license

`User` and `Group`, group membership (including groups as members of groups), and the `roles` and `entitlements` a SCIM user carries come from the attribute names in the schema definitions of RFC 7643, which the IETF Trust licenses as Code Components under the Revised BSD License; every description is written for this package, and none of the RFC's prose is used. `Resource`, `Application`, resource `sensitivity`, user `status`, `SoDRule` and `CONFLICTS_WITH` are added for governance and are not SCIM. Aliases also draw on the Neo4j use-case page and on Cartography's labels (Apache License 2.0). This is a simplification for a demo, not SCIM itself, and it is not endorsed by the IETF or the Cartography project. The attributions, the licence texts, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: access is granted to groups and roles, groups sit inside other groups, and nobody can see from one directory screen what a person can actually do. Walking membership, assignment and grant end to end answers who can do what, why, and what a change will reach.
- The reference ontology follows SCIM's users, groups, roles and entitlements, with resources, applications, sensitivity, account status and separation-of-duties rules added.
- The bundled sample data is a synthetic organisation that deliberately seeds each pattern the queries look for — tangled access routes, toxic combinations, nesting loops, leavers with live access — alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- People and groups: `User {userId, userName, displayName, userType, department, status}` and `Group {groupId, displayName, source}`. `(User)-[:MEMBER_OF]->(Group)` and `(Group)-[:MEMBER_OF]->(Group)` record direct membership only, read from member to container; nested membership is derived by walking `MEMBER_OF` further. `status` is `active`, `disabled` or `departed`.
- Access: `(User|Group)-[:ASSIGNED]->(Role {roleId, name})-[:GRANTS]->(Permission {permissionId, name, action})-[:ON]->(Resource {resourceId, name, resourceType, sensitivity, legalEntity})-[:BELONGS_TO]->(Application {applicationId, name})`. Each permission is one action on exactly one resource; each resource belongs to exactly one application. `sensitivity` is `public`, `internal`, `confidential` or `restricted`.
- Effective access: a user holds a permission when a role that `GRANTS` it is `ASSIGNED` to the user directly or to any group the user reaches over `MEMBER_OF`. The queries bound that walk at six `MEMBER_OF` hops and keep only routes that visit each node once, because nesting can loop.
- Separation of duties: `(SoDRule {ruleId, name, severity})-[:COVERS]->(Permission)` names the permissions a rule constrains; `(Permission)-[:CONFLICTS_WITH]->(Permission)` links the pairs one person must not hold together, stored once per pair and read in either direction. Where a rule applies within one legal entity, only pairs on resources of the same `legalEntity` are linked.
- How it departs from SCIM: SCIM's roles and entitlements are lists of values carried on a user; here they are nodes, so that groups can hold roles, roles can bundle permissions, and permissions can be compared. SCIM's multi-valued attributes (emails, addresses, phone numbers), metadata and the derived `groups` list on a user are left out; `status` replaces SCIM's single active flag with three states.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Entitlement`, `OktaGroup` or `EntraRoleDefinition` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Principal | `User` | One node per account or person, with a lifecycle status that says whether it should still hold access |
| Nestable container | `Group`, `MEMBER_OF` | A membership edge from member to container that also joins container to container, so inheritance can be walked |
| Bundle | `Role`, `ASSIGNED` | A node assigned as a unit to principals or containers, standing between them and individual rights |
| Right | `Permission`, `GRANTS`, `ON` | One action on one target, granted by bundles; the unit reviews and conflicts are stated in |
| Protected target | `Resource`, `Application` | The thing a right acts on, with a sensitivity classification that says which access matters |
| Conflict rule | `SoDRule`, `COVERS`, `CONFLICTS_WITH` | Pairs of rights one person must not combine, grouped under a named rule with a severity |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the SCIM or Cartography sources, licensing, copyright or attribution, or exactly which parts of SCIM were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.21 or later (including Aura), Cypher 5: the queries use quantified path patterns, the `SHORTEST 1` path selector and `COLLECT {}` / `COUNT {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$userId` given for Effective access of a user) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p` (Toxic combinations returns `pa` and `pb`, one route per side), the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Membership walks are bounded at six `MEMBER_OF` hops. A bound that is too small makes access held through deep nesting look absent; if a result reaches exactly six hops, raise the literal. Membership hops measure nesting depth, not how legitimate a route is.
- Blast radius of a role change answers a governance question: which users gain or lose access when a role's grants or assignments change, walking assignment and group membership only. It starts from a role and returns the people who hold it. **Attack Path Analysis**'s "Blast radius of a compromised identity" runs the other way and asks a security question: it treats one workload identity as compromised and returns the cloud services and applications its policies let an attacker act on, as one step in attack paths across hosts and networks. For attacker movement, point the user to that package; never extend these queries into hosts or networks.
- Out of scope: business services, components, APIs, infrastructure and the dependencies between them belong to **IT Service Graph: Dependencies and Outage Impact**. Point the user there rather than modelling services here.
- Label clashes: **Threat-Informed Defence: ATT&CK Techniques and Control Coverage** uses `Group` for ATT&CK adversary groups, keyed on `attackId`, and **Attack Path Analysis** uses `Application` with a required `tier`. Do not import this package into the same database as either without renaming one side's labels, or Import's constraints will reject nodes. That package's `Identity` is a workload identity, not this package's `User`, although `Identity` is among `User`'s aliases.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
