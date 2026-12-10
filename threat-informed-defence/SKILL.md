---
name: threat-informed-defence
description: Threat-informed defence for security operations, detection engineering, threat intelligence, security architecture and CISO risk teams. Joins MITRE ATT&CK Enterprise (tactics, techniques and sub-techniques, threat groups, campaigns, malware and tools, mitigations, detection strategies) to MITRE D3FEND (defensive techniques and the digital artifacts attacks and defences act on) and to the organisation's own controls and deployed detections, as a connected graph. Provides a reference ontology, bundled sample data and Cypher to profile a group, explain why a technique is or is not covered, find a priority group's uncovered techniques and the software they arrive through, rank the undeployed countermeasure that would close the most gaps across priority groups, show where attacks and deployed defences meet or miss on shared artifacts, report coverage by tactic, and trace the shortest links from a campaign to a tracked group through rare shared tools.
metadata:
  neo4j-card-title: "Threat-Informed Defence: ATT&CK Techniques and D3FEND Coverage"
  neo4j-card-category: Cybersecurity
  neo4j-card-description: Adversary groups, campaigns and software linked to the ATT&CK techniques they use, and to the mitigations, detections and D3FEND countermeasures an organisation has, or has not, deployed against them.
---

# Threat-Informed Defence: ATT&CK Techniques and D3FEND Coverage

Use this skill for security operations and detection engineering, threat intelligence teams, security architects and CISOs' risk teams who want to measure their defences against the adversaries they actually face: which techniques a threat group can use that nothing deployed detects or counters, which countermeasure to deploy next, and how new activity connects to groups they already track.

Source references:

- <https://attack.mitre.org/> — MITRE ATT&CK, the knowledge base of adversary tactics and techniques
- <https://d3fend.mitre.org/> — MITRE D3FEND, the knowledge graph of cybersecurity countermeasures
- <https://neo4j.com/developer/industry-use-cases/cybersecurity/attack-path-analysis/> — Neo4j's cybersecurity use cases (infrastructure attack paths are a separate package; see Operational Constraints)

Disclaimer: the ATT&CK and D3FEND content is public reference data; the organisation's controls, detection deployment and priority groups in the bundled sample are synthetic. Coverage here is a mapping exercise, not a test: a technique marked covered can still evade a real detection, and a route between a campaign and a group is a lead for an analyst, never an attribution.

## Source standards and licence

The reference ontology adapts MITRE ATT&CK Enterprise and MITRE D3FEND, both published by The MITRE Corporation. ATT&CK is used under the ATT&CK Terms of Use; D3FEND is released under the MIT License and MITRE's terms of use. `reference` fields in `ONTOLOGY.json` point to MITRE's published ATT&CK object definitions and D3FEND's IRIs for each element. Credit both when explaining the reference ontology; it is a simplification for a graph demo, not endorsed by MITRE. `NOTICE.md` carries the copyright notices, licence texts, and exactly what was taken, changed and left out.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: ATT&CK describes what adversaries do and D3FEND what defenders can do about it, and the two meet on the same techniques and the same digital artifacts (sessions, files, network traffic). Joined to the organisation's own controls and detections, the graph shows which of a specific group's techniques are uncovered, whether they come in only through one piece of malware, and which single countermeasure closes gaps against several groups at once.
- The sample data is real ATT&CK Enterprise and D3FEND content, plus a synthetic organisation — its controls, deployed detections and priority groups — that deliberately seeds the gaps and links the bundled queries look for.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Adversaries: `Group {attackId, name, aliases, priority}` and `Campaign {attackId, name, firstSeen, lastSeen}`, with `(Campaign)-[:ATTRIBUTED_TO]->(Group)`. `Software {attackId, name, kind, aliases, platforms}` is malware or a tool (`kind`).
- Behaviour: `Technique {attackId, name, isSubtechnique, platforms}` `-[:ACHIEVES]->` `Tactic {attackId, name, shortname}`; a sub-technique `-[:SUBTECHNIQUE_OF]->` its one parent. `USES` runs Group → Technique, Group → Software, Campaign → Technique, Campaign → Software and Software → Technique.
- Defence from ATT&CK: `(Mitigation {attackId, name})-[:MITIGATES]->(Technique)` and `(Detection {attackId, name, platforms, dataComponents, deployed})-[:DETECTS]->(Technique)`; a `Detection` is an ATT&CK detection strategy.
- Defence from D3FEND: `DefensiveTechnique {d3fendId, name, tactic}` and `Artifact {uri, name}`. Both techniques and defensive techniques `-[:ACTS_ON {action}]->` artifacts, where `action` is D3FEND's verb (`accesses`, `modifies`, `analyzes`, `terminates`; a `may-` prefix means possible, not certain). `(Artifact)-[:SUBTYPE_OF]->(Artifact)` runs from narrow to broad. `(DefensiveTechnique)-[:RESTRICTS]->(Technique)` is D3FEND's rare direct link, and `(Mitigation)-[:MAPS_TO]->(DefensiveTechnique)` its mapping from ATT&CK mitigations.
- The organisation: `Control {controlId, name, category, deployed}` `-[:MAPS_TO]->` the defensive techniques it implements. `Group.priority`, `Detection.deployed` and everything on `Control` are the organisation's own data, not ATT&CK or D3FEND.
- **Covered**: a technique is covered when a deployed detection `DETECTS` it, or a defensive technique that a deployed control `MAPS_TO` `RESTRICTS` it or `ACTS_ON` an artifact the technique acts on, or a broader type of it reached up `SUBTYPE_OF`. That artifact route is how D3FEND itself relates countermeasures to attacks; direct `RESTRICTS` links are few. A parent technique's detection does not cover its sub-techniques: the queries flag it as `parentDetected`. Mitigations never count towards coverage.
- How it departs from the sources: ATT&CK techniques and D3FEND's offensive-technique classes are one `Technique` node, and ATT&CK and D3FEND mitigations one `Mitigation` node, joined on the ATT&CK id. STIX lists (`platforms`, `aliases`, data components) are strings separated by `|`; split them with `split(x, '|')`. Analytics, data components, D3FEND's defensive-technique hierarchy and its weaknesses, sensors and platforms are left out. Mobile and ICS ATT&CK are out of scope.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Intrusion set`, `Course of action` or `Countermeasure` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Adversary | `Group`, `Campaign` | A node linked to the behaviours and tools it has been seen using, with a flag or list saying which adversaries matter to this organisation |
| Capability carrier | `Software` | An intermediary the adversary uses that itself links to behaviours, so a behaviour can be reached through it |
| Behaviour | `Technique` (with `Tactic`) | A shared catalogue of attack behaviours under stable ids, grouped by goal, that adversaries use and defences detect or counter |
| Detection in place | `Detection` | A per-behaviour detection with a deployed flag |
| Countermeasure | `DefensiveTechnique`, `Control` | A defensive capability linked to the behaviours it counters, and the organisation's implementations of it with a deployed flag |
| Shared target | `Artifact` with `SUBTYPE_OF` | A typed thing both attacks and defences act on, arranged from narrow to broad, so a defence on a broad type reaches the narrow ones |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit. Without `Artifact`, coverage falls back to detections and direct restrictions only; say so.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the ATT&CK or D3FEND sources, licensing, copyright or attribution, or exactly which parts of the standards were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.26 or later, or Aura: Campaign attribution chain uses `SHORTEST` with a quantified path pattern and Countermeasure leverage a `CALL (t) { … }` subquery. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$groupId` given for Group profile) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Keep one definition of covered across every query you write or adapt; if the user wants parent detections or mitigations to count, change it everywhere and say so.
- The `SUBTYPE_OF` walk is unbounded (`*0..`) because the artifact hierarchy is acyclic; keep every other variable-length pattern bounded. `USES*1..2` from a group stops at its software's techniques by design.
- Techniques reached through software are what that software can do, not confirmed use by the group. ATT&CK reports what has been published, so an absent link is not evidence of absence.
- Scope: infrastructure attack paths over hosts, identities and vulnerabilities belong to the Attack Path Analysis package; this package has no asset, vulnerability or CVE nodes. Point users there for those questions rather than adding them here.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
