---
name: threat-informed-defence
description: Threat-informed defence for security operations, detection engineering, threat intelligence, security architecture and CISO risk teams. Joins MITRE ATT&CK Enterprise (tactics, techniques and sub-techniques, threat groups, campaigns, malware and tools, mitigations, detection strategies) to the organisation's own security controls, the ATT&CK mitigations they implement and the detections it runs, as a connected graph. Provides a reference ontology, bundled sample data and Cypher to profile a group, explain why a technique is or is not covered, find a priority group's uncovered techniques and the software they arrive through, rank the planned control that would close the most gaps across priority groups, report coverage by tactic, and trace the shortest links from a campaign to a tracked group through rare shared tools.
metadata:
  neo4j-card-title: "Threat-Informed Defence: ATT&CK Techniques and Control Coverage"
  neo4j-card-category: Cybersecurity
  neo4j-card-description: Adversary groups, campaigns and software linked to the ATT&CK techniques they use, and to the mitigations, detections and security controls an organisation has, or has not, deployed against them.
---

# Threat-Informed Defence: ATT&CK Techniques and Control Coverage

Use this skill for security operations and detection engineering, threat intelligence teams, security architects and CISOs' risk teams who want to measure their defences against the adversaries they actually face: which techniques a threat group can use that nothing deployed detects or mitigates, which planned control to deploy next, and how new activity connects to groups they already track.

Source references:

- <https://attack.mitre.org/> — MITRE ATT&CK, the knowledge base of adversary tactics and techniques
- <https://neo4j.com/developer/industry-use-cases/cybersecurity/attack-path-analysis/> — Neo4j's cybersecurity use cases (infrastructure attack paths are a separate package; see Operational Constraints)

Disclaimer: the ATT&CK content is public reference data; the organisation's controls, detection deployment and priority groups in the bundled sample are synthetic. Coverage here is a mapping exercise, not a test: a technique marked covered can still evade a real detection or get past a real control, and a route between a campaign and a group is a lead for an analyst, never an attribution.

## Source standard and licence

The reference ontology adapts MITRE ATT&CK Enterprise, published by The MITRE Corporation and used under the ATT&CK Terms of Use. `reference` fields in `ONTOLOGY.json` point to MITRE's published ATT&CK object definitions for each element taken from ATT&CK; elements without one are the organisation's own. Credit ATT&CK when explaining the reference ontology; it is a simplification for a graph demo, not endorsed by MITRE. `NOTICE.md` carries the copyright notice, the licence text, and exactly what was taken, changed and left out.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: ATT&CK describes what adversaries do, and for each technique the mitigations that blunt it and the detection strategies that spot it. Joined to the organisation's own controls and the detections it runs, the graph shows which of a specific group's techniques are uncovered, whether they come in only through one piece of malware, and which planned control closes gaps against several groups at once.
- The sample data is real ATT&CK Enterprise content, plus a synthetic organisation — its controls, deployed detections and priority groups — that deliberately seeds the gaps and links the bundled queries look for.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Adversaries: `Group {attackId, name, aliases, priority}` and `Campaign {attackId, name, firstSeen, lastSeen}`, with `(Campaign)-[:ATTRIBUTED_TO]->(Group)`. `Software {attackId, name, kind, aliases, platforms}` is malware or a tool (`kind`).
- Behaviour: `Technique {attackId, name, isSubtechnique, platforms}` `-[:ACHIEVES]->` `Tactic {attackId, name, shortname}`; a sub-technique `-[:SUBTECHNIQUE_OF]->` its one parent. `USES` runs Group → Technique, Group → Software, Campaign → Technique, Campaign → Software and Software → Technique.
- Defence from ATT&CK: `(Mitigation {attackId, name})-[:MITIGATES]->(Technique)` and `(Detection {attackId, name, platforms, dataComponents, deployed})-[:DETECTS]->(Technique)`; a `Detection` is an ATT&CK detection strategy.
- The organisation: `Control {controlId, name, category, deployed}` `-[:IMPLEMENTS]->` the ATT&CK mitigations it puts into practice. `Group.priority`, `Detection.deployed`, `Control` and `IMPLEMENTS` are the organisation's own data, not ATT&CK.
- **Covered**: a technique is covered when a deployed detection `DETECTS` it, or a deployed control `IMPLEMENTS` a mitigation that `MITIGATES` it. A planned control never counts. A parent technique's detection does not cover its sub-techniques: the queries flag it as `parentDetected`. ATT&CK mitigations are broad categories, such as auditing or account management, so one deployed control implementing a mitigation covers every technique that mitigation mitigates; that is an optimistic reading, and Technique coverage shows which control a technique's coverage rests on.
- How it departs from ATT&CK: STIX objects are flattened into labelled nodes and typed properties. STIX lists (`platforms`, `aliases`, data components) are strings separated by `|`; split them with `split(x, '|')`. A technique's kill-chain phases become `ACHIEVES`. Analytics and data components are folded into their detection strategy rather than kept as nodes. Mobile and ICS ATT&CK are out of scope.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Intrusion set`, `Course of action` or `Security control` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Adversary | `Group`, `Campaign` | A node linked to the behaviours and tools it has been seen using, with a flag or list saying which adversaries matter to this organisation |
| Capability carrier | `Software` | An intermediary the adversary uses that itself links to behaviours, so a behaviour can be reached through it |
| Behaviour | `Technique` (with `Tactic`) | A shared catalogue of attack behaviours under stable ids, grouped by goal, that adversaries use and defences detect or mitigate |
| Detection in place | `Detection` | A per-behaviour detection with a deployed flag |
| Mitigation | `Mitigation` | A catalogue of defensive measures, each linked to the behaviours it blunts |
| Control in place | `Control` | The organisation's own implementations of those measures, with a deployed flag |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit. Without `Control`, coverage falls back to detections only, and Planned control leverage has no analogue; say so.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the ATT&CK source, licensing, copyright or attribution, or exactly which parts of ATT&CK were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.26 or later, or Aura: Campaign attribution chain uses `SHORTEST` with a quantified path pattern. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$groupId` given for Group profile) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Keep one definition of covered across every query you write or adapt; if the user wants parent detections or planned controls to count, change it everywhere and say so.
- Keep every variable-length pattern bounded. `USES*1..2` from a group stops at its software's techniques by design.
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
