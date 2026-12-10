# Threat-Informed Defence: ATT&CK Techniques and Control Coverage — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it. Every figure below was derived from the CSVs with a script (an independent oracle that reads only `sample-data/`) and agrees with the generator's own design check.

## How to run

1. Use a disposable Neo4j 5.26+ database (Aura or local). No APOC or GDS is needed. `SHORTEST` needs 5.26 or later.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all seventeen CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the eight node keys at the end of `QUERIES.cypher`.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Tactic` | 15 |
| `Technique` | 706 |
| `Group` | 178 |
| `Campaign` | 57 |
| `Software` | 842 |
| `Mitigation` | 44 |
| `Detection` | 706 |
| `Control` | 44 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `ACHIEVES` | 881 | `technique_tactics.csv` |
| `SUBTECHNIQUE_OF` | 479 | `techniques.csv` (rows with a `parentId`) |
| `USES` (Group → Technique) | 4,815 | `group_techniques.csv` |
| `USES` (Group → Software) | 1,166 | `group_software.csv` |
| `USES` (Campaign → Technique) | 1,213 | `campaign_techniques.csv` |
| `USES` (Campaign → Software) | 173 | `campaign_software.csv` |
| `USES` (Software → Technique) | 11,608 | `software_techniques.csv` |
| `ATTRIBUTED_TO` | 26 | `campaign_attributions.csv` |
| `MITIGATES` | 1,477 | `mitigates.csv` |
| `DETECTS` | 706 | `detections.csv` |
| `IMPLEMENTS` | 46 | `control_mitigations.csv` |

No CSV repeats an endpoint pair. 479 techniques are sub-techniques; 747 software entries are malware and 95 tools; 25 campaigns are attributed (one of them, C0052, to two groups). 111 techniques have no ATT&CK mitigation.

### Where the data comes from

The generator (`generate.py`, kept outside the package; seed `20261210`; standard library only) loads one public reference as published and adds a synthetic layer for the organisation.

**Public reference content, loaded unedited.** MITRE ATT&CK Enterprise 20.1 (`enterprise-attack-20.1.json`, tag `v20.1` of `mitre-attack/attack-stix-data`): every tactic, technique, group, campaign, software entry, mitigation and detection strategy that is neither revoked nor deprecated, and the `uses`, `subtechnique-of`, `mitigates`, `detects` and `attributed-to` relationships between them. Lists (`platforms`, `aliases`, data component names) are joined with `|`; a detection strategy's platforms and data components are the union of its analytics'.

Scale against the entry's `data_scale`: the reference counts are what ATT&CK publishes. Detections are 706, not 900, because ATT&CK 20.1 publishes exactly one detection strategy per technique; groups 178, software 842 and campaigns 57 are slightly above the target, and mitigations 44 slightly below. Controls are 44, not 60: one control per distinct kind of measure the organisation runs or plans, each tied to the ATT&CK mitigations it implements.

**Synthetic, the organisation's own state.**

- `Group.priority` is true for four groups: PROMETHIUM (G0056), Volt Typhoon (G1017), UNC3886 (G1048) and NIMBUS MANTICORE (G1059). Their techniques, directly or through their software, number 225 ("priority techniques").
- 44 controls (`CTL-001`–`CTL-044`): 35 deployed and 9 planned, with 46 `IMPLEMENTS` links. Deployed controls implement 32 of the 44 mitigations. Eight mitigations have only planned controls (M1020, M1025, M1028, M1034, M1043, M1044, M1057, M1060) and four have none (M1013, M1039, M1055, M1056).
- `Detection.deployed`: 384 of 706 true. Designed gaps (below) are false, and so are T1027.013 and the parents T1070 and T1560 of two designed gaps. Of the other priority techniques: those a deployed control already mitigates are detected with probability 0.6; those only a planned control could close are left undetected with probability 0.5, each kept only if the leverage design below still holds (one was: T1547.005); those with no mitigation, or only mitigations no control implements, are left undetected with probability 0.25 (0.5 under Reconnaissance and Resource Development), except PROMETHIUM's; the rest are detected. Every other technique is detected with probability 0.55.
- Result: 609 of 706 techniques are covered (384 by a deployed detection, 484 through a deployed control's mitigation, 259 by both). Of the 225 priority techniques, 39 are uncovered.

### Seeded signals

| Id | Pattern | Detail |
| -- | ------- | ------ |
| S1 | Group-to-gap through one malware family | PROMETHIUM (G0056) reaches 31 techniques: 11 directly and 20 only through its software, StrongPity (S0491) and Truvasys (S0178). Exactly five are uncovered. Four, T1020 Automated Exfiltration, T1070.004 File Deletion, T1560.003 Archive via Custom Method and T1680 Local Storage Discovery, are reachable only through StrongPity, have no ATT&CK mitigation, and have no deployed detection. The parents T1070 and T1560 are forced undetected, so none of the four is parent-detected. |
| S1n | Near miss: parent coverage | T1553.002 Code Signing, used by PROMETHIUM directly and through StrongPity: its own detection DET0230 is not deployed and ATT&CK lists no mitigation for it, but its parent T1553 Subvert Trust Controls has a deployed detection (DET0452). Decision: parent coverage does not count, so it is a gap, flagged `parentDetected`. |
| S1c | Near miss: covered by controls, not by a detection | T1027.013 Encrypted/Encoded File is also reachable from PROMETHIUM only through StrongPity, and its detection DET0087 is not deployed. Deployed controls implement both its mitigations (CTL-001 for M1040; CTL-002 and CTL-015 for M1049), so it is covered and does not appear. Every other PROMETHIUM technique is covered. |
| S2 | Planned control leverage | CTL-036 Endpoint and email data loss prevention is planned and implements M1057 Data Loss Prevention, the only mitigation ATT&CK lists for T1005 Data from Local System. T1005's detection DET0380 is not deployed, and Volt Typhoon uses it directly and UNC3886 and NIMBUS MANTICORE through their software: one gap, three groups. |
| S2n | Near miss: two groups | CTL-037 Workstation and server hardening baseline is planned and implements M1028 Operating System Configuration, the only mitigation for T1087.001 Local Account, T1087.002 Domain Account (both used by Volt Typhoon and NIMBUS MANTICORE) and T1135 Network Share Discovery (Volt Typhoon, through software). It closes three gaps, more than CTL-036, but for two groups. The generator also left T1547.005 Security Support Provider (Volt Typhoon, through software) closable only by planned CTL-039 Credential isolation on workstations (M1025), and checked that CTL-036 stayed the only three-group row. |
| S2i | Near miss: planned but redundant | CTL-043 Laptop full-disk encryption (M1041) and CTL-044 Hardware security keys for administrators (M1032) are planned, but deployed CTL-031 and CTL-024 already implement those mitigations, so every technique they mitigate is already covered and neither control has a row. |
| S3 | Campaign linked only through a rare tool | C0043 Indian Critical Infrastructure Intrusions is attributed to no group. It uses FRP (S1144), which three groups use, one of them Volt Typhoon, and ShadowPad (S0596), which eight use. With `maxGroups = 5` the only route to a priority group is C0043 → FRP ← Volt Typhoon. |
| S3n | Near miss: a commoner technique | C0043 also uses T1588.004 Digital Certificates, which seven groups use, including UNC3886. Excluded at 5, it appears at 8 as a second 2-hop route. |

S1 to S3 use real ATT&CK structure; the generator picked the priority groups, campaign and planned controls where the public data already has the shape, then set the synthetic deployment state around them. Only the deployment flags, controls and priority flags are invented.

**Deliberate noise.** Volt Typhoon (125 techniques, 20 gaps) and NIMBUS MANTICORE (102, 21) carry many background gaps, most in Reconnaissance and Resource Development, where ATT&CK's only mitigation is M1056 Pre-compromise, which no control implements. 34 of the 39 priority gaps have no mitigation any control implements (13 with no mitigation at all), so they appear in no leverage row. 56 priority techniques are covered only through a control and 51 only by a detection, so neither coverage route alone predicts the result.

## Group profile

- **Parameters:** `$groupId = 'G0056'`.
- **Invariant:** one row for PROMETHIUM with priority true, whose software is exactly StrongPity and Truvasys, and whose directTechniques plus softwareOnlyTechniques equals the number of distinct techniques it reaches directly or through that software.
- **Expected:** groupId G0056, name PROMETHIUM, aliases `StrongPity`, priority true, directTechniques 11, softwareOnlyTechniques 20, software `StrongPity (malware)`, `Truvasys (malware)`, campaigns `C0033`.
- **Sensitivity:** an unknown groupId returns no row.

## Technique coverage

- **Parameters:** `$techniqueId = 'T1005'`.
- **Invariant:** one row; covered is false (S2): its detection is not deployed and the only control implementing its one mitigation is planned, so deployedControls is empty and plannedControls is not.
- **Expected:** name Data from Local System, tactics `Collection`, detections `DET0380 not deployed`, mitigations `M1057 Data Loss Prevention`, deployedControls [], plannedControls `CTL-036 Endpoint and email data loss prevention (M1057)`, covered false, parentId null, parentDetected false.
- **Sensitivity:** `$techniqueId = 'T1027.013'` (S1c) gives covered true with detections `DET0087 not deployed`, mitigations `M1040 Behavior Prevention on Endpoint`, `M1049 Antivirus/Antimalware`, deployedControls `CTL-001 Endpoint detection and response sensor (M1040)`, `CTL-002 Endpoint anti-malware file scanning (M1049)`, `CTL-015 Email attachment detonation sandbox (M1049)`, plannedControls [], parentId T1027, parentDetected false. `$techniqueId = 'T1553.002'` (S1n) gives covered false, detections `DET0230 not deployed`, no mitigations and no controls, parentId T1553, parentDetected true.

## Tactic coverage

- **Parameters:** none.
- **Invariant:** one row per tactic served by a priority technique (all 15 here), ordered by coveredPct ascending then tacticId; for every row coveredCount ≤ techniques and the gaps list has techniques − coveredCount entries; every S1, S1n, S2 and S2n gap appears under each of its tactics, and T1027.013 (S1c) under none.
- **Expected:** 15 rows (techniques, coveredCount, coveredPct, gaps):

  | tacticId | tactic | techniques | coveredCount | coveredPct | gaps |
  | -------- | ------ | ---------- | ------------ | ---------- | ---- |
  | TA0042 | Resource Development | 23 | 6 | 26.1 | T1583.001, T1583.003, T1583.006, T1584.003, T1584.004, T1584.005, T1585.001, T1587.001, T1588.001, T1588.003, T1588.004, T1588.006, T1588.007, T1608.005, T1608.006, T1683.001, T1683.002 |
  | TA0010 | Exfiltration | 3 | 2 | 66.7 | T1020 |
  | TA0043 | Reconnaissance | 13 | 9 | 69.2 | T1589.002, T1590.004, T1590.006, T1596.005 |
  | TA0007 | Discovery | 31 | 22 | 71.0 | T1007, T1012, T1049, T1069.001, T1087.001, T1087.002, T1135, T1673, T1680 |
  | TA0009 | Collection | 16 | 14 | 87.5 | T1005, T1560.003 |
  | TA0008 | Lateral Movement | 10 | 9 | 90.0 | T1534 |
  | TA0112 | Defense Impairment | 10 | 9 | 90.0 | T1553.002 |
  | TA0004 | Privilege Escalation | 23 | 21 | 91.3 | T1546.007, T1547.005 |
  | TA0003 | Persistence | 28 | 26 | 92.9 | T1546.007, T1547.005 |
  | TA0002 | Execution | 21 | 20 | 95.2 | T1059.012 |
  | TA0005 | Stealth | 40 | 39 | 97.5 | T1070.004 |
  | TA0001 | Initial Access | 11 | 11 | 100.0 | (none) |
  | TA0006 | Credential Access | 24 | 24 | 100.0 | (none) |
  | TA0011 | Command and Control | 21 | 21 | 100.0 | (none) |
  | TA0040 | Impact | 1 | 1 | 100.0 | (none) |

  coveredPct is Cypher's `round()`, which rounds half up; none of these values sits on a half. Gap lists are compared as sets. 225 distinct priority techniques, 39 of them uncovered; a technique under two tactics is counted under each.
- **Sensitivity:** coverage per tactic moves with the generator's detection probabilities, which are synthetic. Resource Development and Reconnaissance are weakest partly by design (background gaps there are drawn at twice the rate) and partly because ATT&CK's only mitigation for most pre-compromise techniques is the Pre-compromise category, which no control implements, so only a detection can cover them.

## Planned control leverage

- **Parameters:** `$limit = 10`.
- **Invariant:** CTL-036 Endpoint and email data loss prevention is the first row and the only one with groupCount 3, its groups being NIMBUS MANTICORE, UNC3886 and Volt Typhoon and its techniques exactly T1005; no row has groupCount above 2 after it; every returned control has deployed false; CTL-043 and CTL-044 (S2i) do not appear; rows are ordered by groupCount desc, techniqueCount desc, controlId.
- **Expected:** 3 rows (lists compared as sets):

  | controlId | control | category | mitigations | groupCount | techniqueCount | groups | techniques |
  | --------- | ------- | -------- | ----------- | ---------- | -------------- | ------ | ---------- |
  | CTL-036 | Endpoint and email data loss prevention | Data | M1057 | 3 | 1 | NIMBUS MANTICORE, UNC3886, Volt Typhoon | T1005 |
  | CTL-037 | Workstation and server hardening baseline | Endpoint | M1028 | 2 | 3 | NIMBUS MANTICORE, Volt Typhoon | T1087.001, T1087.002, T1135 |
  | CTL-039 | Credential isolation on workstations | Identity | M1025 | 1 | 1 | Volt Typhoon | T1547.005 |

- **Sensitivity:** `$limit = 1` returns only CTL-036. Only 3 planned controls close any priority gap, so a larger limit adds nothing. Ranking by techniqueCount first would put CTL-037 on top. Marking CTL-036 deployed makes T1005 covered and removes its row.

## Group-to-gap path

- **Parameters:** `$groupId = 'G0056'`.
- **Invariant:** the rows cover exactly five techniques, T1020, T1070.004, T1553.002, T1560.003 and T1680, and no covered PROMETHIUM technique (T1027.013 in particular, S1c); T1020, T1070.004, T1560.003 and T1680 each have routeCount 1 with via StrongPity and a 2-hop path G0056 → S0491 → technique; T1553.002 has routeCount 2 (via direct, a 1-hop path, and via StrongPity) and is the only technique with parentDetected true.
- **Expected:** 6 rows, in this order:

  | techniqueId | technique | via | routeCount | parentDetected | p |
  | ----------- | --------- | --- | ---------- | -------------- | - |
  | T1020 | Automated Exfiltration | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1020 |
  | T1070.004 | File Deletion | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1070.004 |
  | T1560.003 | Archive via Custom Method | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1560.003 |
  | T1680 | Local Storage Discovery | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1680 |
  | T1553.002 | Code Signing | StrongPity | 2 | true | PROMETHIUM → StrongPity → T1553.002 |
  | T1553.002 | Code Signing | direct | 2 | true | PROMETHIUM → T1553.002 |

- **Sensitivity:** counting a parent's deployed detection as coverage would drop T1553.002 and leave 4 rows, all via StrongPity. Counting only detections, not controls, would add the seven PROMETHIUM techniques covered only through a control: T1027.013 (S1c), T1105, T1119, T1189, T1204.002, T1205.001 and T1571. Truvasys reaches no gap. `$groupId = 'G1017'` (Volt Typhoon) returns 32 rows for 20 uncovered techniques.

## Campaign attribution chain

- **Parameters:** `$campaignId = 'C0043'`, `$maxGroups = 5`.
- **Invariant:** exactly one route, of 2 hops, C0043 → FRP (S1144) ← Volt Typhoon (G1017); no route through ShadowPad or T1588.004, and no other priority group.
- **Expected:** 1 row: groupId G1017, group Volt Typhoon, hops 2, via [Indian Critical Infrastructure Intrusions, FRP, Volt Typhoon].
- **Sensitivity:** with `$maxGroups = 8`, UNC3886 (G1048) is added by C0043 → T1588.004 Digital Certificates ← UNC3886 (2 hops; 2 rows). At 10, Volt Typhoon gains a 3-hop route through ShadowPad and T1680 (3 rows). At 15, PROMETHIUM and NIMBUS MANTICORE appear at 3 hops and Volt Typhoon and UNC3886 each return three routes; which 3-hop routes are shown among ties is not fixed. The starting value of 5 has no data-derived justification in `QUERIES.cypher`; for the record, in ATT&CK 20.1 the median technique used by any group is used directly by 4 groups (90th percentile 19 over all techniques), so 5 admits only uncommon intermediaries. C0043 was chosen because the public data already has this shape; nothing was edited to make it.

## Review items

Descriptions in `ONTOLOGY.json` that are this package's own stipulations rather than ATT&CK's, to confirm with a domain owner:

- TODO(review): inferred description — `nodes.Group.properties.priority`
- TODO(review): inferred description — `nodes.Detection.properties.deployed`
- TODO(review): inferred description — `nodes.Control`
- TODO(review): inferred description — `nodes.Control.properties.category`
- TODO(review): inferred description — `nodes.Control.properties.deployed`
- TODO(review): inferred description — `relationships.implements`
