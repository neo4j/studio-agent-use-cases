# Threat-Informed Defence: ATT&CK Techniques and Control Coverage

Measure your defences against the adversaries you actually face: which of a threat group's techniques nothing you run detects or mitigates, which planned control would close the most of those gaps, and how new activity links back to groups you already track.

## Overview

### The industry

Security operations, detection engineering and threat intelligence teams defend against adversaries whose behaviour is well documented. MITRE ATT&CK catalogues what attackers do: tactics (their goals), techniques (how they reach them), and the groups, campaigns and malware seen using each one. For every technique it also lists the mitigations that can blunt it and the detection strategies that can spot it.

The hard part is joining that catalogue to the organisation's own estate:

- Coverage lives in many places: detection rules in the security monitoring platform, controls in endpoint, network and identity tools, mitigations in configuration and process.
- A group's reported technique list is incomplete. Much of what it can do arrives through its malware and tools.
- Budgets are finite, so the question is not "what is missing" but "which single investment closes the most gaps against the groups that matter".
- New campaigns appear unattributed, and analysts need to know quickly whether they connect to a known adversary.

### What it helps with

The reference ontology follows ATT&CK closely and adds a thin layer for the organisation: which groups are priorities, which detections run in production, and which of its security controls implement which ATT&CK mitigations.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| "Which techniques of this group are we blind to?" | Follows the group to its techniques, directly and through its software, and keeps those that no deployed detection or control covers, showing the route to each |
| "This technique is only detected at the parent level. Does that count?" | Sub-techniques link to their parent technique, so a gap covered only by a broader detection is flagged rather than hidden |
| "Why is this technique covered, or not?" | Lists its detection strategies and whether they run, its mitigations, and which deployed or planned controls implement each |
| "What should we deploy next?" | Ranks planned controls by how many priority groups, then how many uncovered techniques, each would close |
| "How are we doing against our threat model, by tactic?" | Reports the covered share of the priority groups' techniques under every tactic |
| "Is this new campaign linked to a group we track?" | Finds the shortest routes from a campaign to tracked groups through shared tools and techniques, ignoring those so common they link everyone |

Coverage is a mapping, not a test result. A technique counted as covered can still evade a real detection or get past a real control, and a link between a campaign and a group is a lead, not an attribution.

## Ontology

The reference ontology has two layers. ATT&CK supplies adversaries (groups, campaigns and their software), the techniques they use and the tactics those serve, with the mitigations and detection strategies for each technique. The organisation's own layer marks priority groups and deployed detections, and records its security controls and the ATT&CK mitigations each implements. A technique counts as covered when a deployed detection detects it, or a deployed control implements a mitigation that mitigates it.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Tactic` | An ATT&CK tactic: the adversary's goal, such as initial access or lateral movement |
| `Technique` | An ATT&CK technique or sub-technique: one way of achieving a tactic |
| `Group` | An ATT&CK group: related intrusion activity tracked under one name, also called an intrusion set or threat actor |
| `Campaign` | An ATT&CK campaign: intrusion activity over a defined period with common targets and objectives, attributed to a group or not |
| `Software` | Malware or a legitimate tool that adversaries use |
| `Mitigation` | An ATT&CK mitigation: a kind of security measure or technology that can stop a technique working or blunt it |
| `Detection` | An ATT&CK detection strategy for one technique, and whether the organisation runs it |
| `Control` | One of the organisation's security controls, in production or planned |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Tactic` | `attackId` | String | ATT&CK identifier: TA and four digits |
| `Tactic` | `name` | String | Tactic name |
| `Tactic` | `shortname` | String | Lower-case, hyphenated tactic name, as ATT&CK uses it on techniques |
| `Technique` | `attackId` | String | ATT&CK identifier: T and four digits, plus a dot and three digits for a sub-technique |
| `Technique` | `name` | String | Technique name; a sub-technique's name does not repeat its parent's |
| `Technique` | `isSubtechnique` | Boolean | Whether it is a sub-technique of another technique |
| `Technique` | `platforms` | String | ATT&CK platforms it applies to, separated by a vertical bar |
| `Group` | `attackId` | String | ATT&CK identifier: G and four digits |
| `Group` | `name` | String | Name ATT&CK tracks the group under |
| `Group` | `aliases` | String | Other names for the group, separated by a vertical bar |
| `Group` | `priority` | Boolean | Whether the organisation treats the group as a priority threat; set by the organisation |
| `Campaign` | `attackId` | String | ATT&CK identifier: C and four digits |
| `Campaign` | `name` | String | Campaign name |
| `Campaign` | `firstSeen` | Zoned date-time | When activity was first seen, in UTC, meaningful to the month |
| `Campaign` | `lastSeen` | Zoned date-time | When activity was last seen, in UTC, meaningful to the month |
| `Software` | `attackId` | String | ATT&CK identifier: S and four digits |
| `Software` | `name` | String | Software name |
| `Software` | `kind` | String | `malware` or `tool` |
| `Software` | `aliases` | String | Other names for the software, separated by a vertical bar |
| `Software` | `platforms` | String | ATT&CK platforms it runs on, separated by a vertical bar |
| `Mitigation` | `attackId` | String | ATT&CK identifier: M and four digits |
| `Mitigation` | `name` | String | Mitigation name |
| `Detection` | `attackId` | String | ATT&CK identifier: DET and four digits |
| `Detection` | `name` | String | Detection strategy name |
| `Detection` | `platforms` | String | Platforms its analytics cover, separated by a vertical bar |
| `Detection` | `dataComponents` | String | ATT&CK data components (kinds of telemetry) its analytics read, separated by a vertical bar |
| `Detection` | `deployed` | Boolean | Whether the organisation runs it in production, so the technique counts as covered |
| `Control` | `controlId` | String | The organisation's identifier for the control |
| `Control` | `name` | String | Control name |
| `Control` | `category` | String | The organisation's grouping by security domain, such as endpoint, network, identity or email |
| `Control` | `deployed` | Boolean | Whether the control is in production rather than planned; only deployed controls count |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `ACHIEVES` | `Technique` → `Tactic` | The technique serves the tactic's goal; every technique serves at least one tactic |
| `SUBTECHNIQUE_OF` | `Technique` → `Technique` | A sub-technique belongs to its one parent technique |
| `USES` | `Group` → `Technique` | The group has been reported using the technique itself |
| `USES` | `Group` → `Software` | The group has been reported using the software |
| `USES` | `Campaign` → `Technique` | The technique was used in the campaign |
| `USES` | `Campaign` → `Software` | The software was used in the campaign |
| `USES` | `Software` → `Technique` | The software can carry out the technique, so a group using the software can use the technique through it |
| `ATTRIBUTED_TO` | `Campaign` → `Group` | The campaign is attributed to the group; a campaign has none, one or occasionally several |
| `MITIGATES` | `Mitigation` → `Technique` | The mitigation can stop the technique working or limit its effect |
| `DETECTS` | `Detection` → `Technique` | The detection strategy detects the technique; a parent's detection does not cover its sub-techniques |
| `IMPLEMENTS` | `Control` → `Mitigation` | The organisation's control puts the mitigation into practice; once a deployed control does, every technique the mitigation mitigates counts as covered |
