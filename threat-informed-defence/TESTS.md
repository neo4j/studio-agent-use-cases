# Threat-Informed Defence: ATT&CK Techniques and D3FEND Coverage — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it. Every figure below was derived from the CSVs with a script (an independent oracle that reads only `sample-data/`) and agrees with the generator's own design check.

## How to run

1. Use a disposable Neo4j 5.26+ database (Aura or local). No APOC or GDS is needed. `SHORTEST` and `CALL (t) { … }` need 5.26 or later.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all twenty-four CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the ten node keys at the end of `QUERIES.cypher`, plus an existence constraint for `ACTS_ON.action` (flagged `must_exist` on the Technique → Artifact entry).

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
| `DefensiveTechnique` | 271 |
| `Artifact` | 340 |
| `Control` | 60 |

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
| `ACTS_ON` (Technique → Artifact) | 502 | `technique_artifacts.csv` |
| `ACTS_ON` (DefensiveTechnique → Artifact) | 257 | `defence_artifacts.csv` |
| `SUBTYPE_OF` | 380 | `artifact_subtypes.csv` |
| `RESTRICTS` | 1 | `restricts.csv` |
| `MAPS_TO` (Mitigation → DefensiveTechnique) | 89 | `mitigation_defences.csv` |
| `MAPS_TO` (Control → DefensiveTechnique) | 73 | `control_defences.csv` |

`technique_artifacts.csv` has 12 technique–artifact pairs with two actions each and `defence_artifacts.csv` has 1; the `ACTS_ON` mappings key on `action`, so each row is its own relationship. No other CSV repeats an endpoint pair. 479 techniques are sub-techniques; 747 software entries are malware and 95 tools; 25 campaigns are attributed (one of them, C0052, to two groups).

### Where the data comes from

The generator (`generate.py`, kept outside the package; seed `20261210`; standard library only) loads two public references as published and adds a synthetic layer for the organisation.

**Public reference content, loaded unedited.**

- MITRE ATT&CK Enterprise 20.1 (`enterprise-attack-20.1.json`, tag `v20.1` of `mitre-attack/attack-stix-data`): every tactic, technique, group, campaign, software entry, mitigation and detection strategy that is neither revoked nor deprecated, and the `uses`, `subtechnique-of`, `mitigates`, `detects` and `attributed-to` relationships between them. Lists (`platforms`, `aliases`, data component names) are joined with `|`; a detection strategy's platforms and data components are the union of its analytics'.
- MITRE D3FEND 1.6.0 (`d3fend-protege.ttl`, tag `1.6.0` of `d3fend/d3fend-ontology`): every defensive technique with a D3FEND id and exactly one defensive tactic (tactic inherited down the technique hierarchy); the digital artifacts that ATT&CK Enterprise techniques or defensive techniques act on, plus all their broader types; the action restrictions on both sides (`ACTS_ON`, with D3FEND's verb as `action`); the artifact subclass links; the one direct `restricts` link to an Enterprise technique; and the `related` links from ATT&CK mitigations to defensive techniques. One D3FEND id carries a leading space in the source (`D3-APCA`); it is trimmed. SPARTA and ATLAS content is excluded.

Scale against the entry's `data_scale`: the reference counts are what the standards publish. Detections are 706, not 900, because ATT&CK 20.1 publishes exactly one detection strategy per technique; artifacts are 340, not 400 (those any technique acts on plus their ancestors); groups 178, software 842 and campaigns 57 are slightly above the target.

**Synthetic, the organisation's own state.**

- `Group.priority` is true for four groups: PROMETHIUM (G0056), Volt Typhoon (G1017), UNC3886 (G1048) and NIMBUS MANTICORE (G1059). Their techniques, directly or through their software, number 225 ("priority techniques").
- 60 controls (`CTL-001`–`CTL-060`): 46 deployed, 14 planned, mapping to 73 defensive techniques in total. The deployed controls make 59 defensive techniques deployed. Session Termination (D3-ST), System Call Analysis (D3-SCA) and System Call Filtering (D3-SCF) are deliberately covered only by planned controls.
- `Detection.deployed`: 381 of 706 true. Designed gaps (below) are false. Of the other priority techniques, those with no D3FEND countermeasure at all are left undetected with probability 0.25 (0.5 under Reconnaissance and Resource Development), except PROMETHIUM's; those with a deployed countermeasure are detected with probability 0.6; the rest are detected. Every other technique is detected with probability 0.55.
- Result: 514 of 706 techniques are covered (381 by a deployed detection, 291 by a deployed countermeasure, 158 by both). Of the 225 priority techniques, 54 are uncovered.

### Seeded signals

| Id | Pattern | Detail |
| -- | ------- | ------ |
| S1 | Group-to-gap through one malware family | PROMETHIUM (G0056) reaches 31 techniques: 11 directly and 20 only through its software, StrongPity (S0491) and Truvasys (S0178). Exactly five are uncovered. Four, T1027.013 Encrypted/Encoded File, T1569.002 Service Execution, T1680 Local Storage Discovery and T1685 Disable or Modify Tools, are reachable only through StrongPity and have no D3FEND countermeasure. Their parents T1027 and T1569 are forced undetected, so none of the four is parent-detected. |
| S1n | Near miss: parent coverage | T1553.002 Code Signing, used by PROMETHIUM directly and through StrongPity: its own detection DET0230 is not deployed and nothing counters it, but its parent T1553 Subvert Trust Controls has a deployed detection (DET0452). Decision: parent coverage does not count, so it is a gap, flagged `parentDetected`. Every other PROMETHIUM technique is covered. |
| S2 | Countermeasure leverage | D3-ST Session Termination, mapped only by the planned control "Remote session idle timeout and forced logoff", acts on Session, the broad type above network, RDP and SSH sessions. It closes T1133 External Remote Services (Volt Typhoon; produces a Network Session), T1563.001 SSH Hijacking (UNC3886; accesses an SSH Session) and T1563.002 RDP Hijacking (NIMBUS MANTICORE; accesses an RDP Session): one gap for each of three priority groups. |
| S2n | Near miss: two groups | D3-SCA and D3-SCF (planned controls "Kernel system call auditing" and "Linux system call filtering profiles") close T1049, T1106 and T1113, used by Volt Typhoon and NIMBUS MANTICORE. The generator also left three gaps that each one priority group uses and that only undeployed defences counter, checking after each that D3-ST stayed the only three-group row: T1039 and T1213.002 (NIMBUS MANTICORE) and T1070.005 (Volt Typhoon), all closed by D3-DNR and D3-NRAM, which therefore also reach two groups. |
| S3 | Shared artifact, one covered and one not | T1021.001 Remote Desktop Protocol creates an RDP Session and produces Administrative Network Traffic; T1563.002 RDP Hijacking only accesses the RDP Session. Seven deployed network-traffic defences act on Network Traffic, one level above Administrative Network Traffic, so T1021.001 is covered (its own detection is not deployed). The only defence on the session chain is D3-ST, three levels up at Session, and it is not deployed, so T1563.002 is uncovered. |
| S4 | Campaign linked only through a rare tool | C0043 Indian Critical Infrastructure Intrusions is attributed to no group. It uses FRP (S1144), which three groups use, one of them Volt Typhoon, and ShadowPad (S0596), which eight use. With `maxGroups = 5` the only route to a priority group is C0043 → FRP ← Volt Typhoon. |
| S4n | Near miss: a commoner technique | C0043 also uses T1588.004 Digital Certificates, which seven groups use, including UNC3886. Excluded at 5, it appears at 8 as a second 2-hop route. |

S2 to S4 use real ATT&CK and D3FEND structure; the generator picked the priority groups, campaign and countermeasure where the public data already has the shape, then set the synthetic deployment state around them. Only the deployment flags, controls and priority flags are invented.

**Deliberate noise.** Volt Typhoon (125 techniques, 29 gaps) and NIMBUS MANTICORE (102, 29) carry many background gaps, most in Reconnaissance and Resource Development, where D3FEND has no countermeasure, so most priority gaps appear in no leverage row. 45 of the 54 priority gaps have no D3FEND countermeasure at all. Techniques covered only by a deployed countermeasure (T1021.001 is one) and techniques covered only by a detection both occur in quantity, so neither coverage route alone predicts the result.

## Group profile

- **Parameters:** `$groupId = 'G0056'`.
- **Invariant:** one row for PROMETHIUM with priority true, whose software is exactly StrongPity and Truvasys, and whose directTechniques plus softwareOnlyTechniques equals the number of distinct techniques it reaches directly or through that software.
- **Expected:** groupId G0056, name PROMETHIUM, aliases `StrongPity`, priority true, directTechniques 11, softwareOnlyTechniques 20, software `StrongPity (malware)`, `Truvasys (malware)`, campaigns `C0033`.
- **Sensitivity:** an unknown groupId returns no row.

## Technique coverage

- **Parameters:** `$techniqueId = 'T1553.002'`.
- **Invariant:** one row; covered is false and parentDetected is true (S1n): its own detection is not deployed and no counter is deployed, while its parent has a deployed detection.
- **Expected:** name Code Signing, tactics `Defense Impairment`, detections `DET0230 not deployed`, deployedCounters [], candidateCounters [], mitigations [], covered false, parentId T1553, parentDetected true.
- **Sensitivity:** `$techniqueId = 'T1021.001'` gives covered true with detections `DET0327 not deployed`, deployedCounters D3-CSPP, D3-NTCD, D3-NTF, D3-NTSA, D3-PHDURA, D3-PMAD, D3-UGLPA (any order), candidateCounters D3-APCA, D3-RTSD, D3-ST, eight mitigations, parentId T1021, parentDetected false. `$techniqueId = 'T1563.002'` gives covered false, candidateCounters D3-ST only, seven mitigations, parentDetected true.

## Tactic coverage

- **Parameters:** none.
- **Invariant:** one row per tactic served by a priority technique (all 15 here), ordered by coveredPct ascending then tacticId; for every row coveredCount ≤ techniques and the gaps list has techniques − coveredCount entries; every S1, S1n and S2 gap appears under each of its tactics.
- **Expected:** 15 rows (techniques, coveredCount, coveredPct, gaps):

  | tacticId | tactic | techniques | coveredCount | coveredPct | gaps |
  | -------- | ------ | ---------- | ------------ | ---------- | ---- |
  | TA0042 | Resource Development | 23 | 10 | 43.5 | T1583.001, T1583.003, T1584.008, T1587.001, T1587.004, T1588.002, T1588.003, T1588.006, T1588.007, T1608.005, T1608.006, T1683.001, T1683.002 |
  | TA0043 | Reconnaissance | 13 | 6 | 46.2 | T1589.002, T1590, T1590.004, T1590.006, T1591, T1596.005, T1598.001 |
  | TA0008 | Lateral Movement | 10 | 7 | 70.0 | T1550.002, T1563.001, T1563.002 |
  | TA0112 | Defense Impairment | 10 | 7 | 70.0 | T1553.002, T1553.004, T1685 |
  | TA0007 | Discovery | 31 | 22 | 71.0 | T1016.001, T1046, T1049, T1201, T1482, T1497.001, T1654, T1673, T1680 |
  | TA0002 | Execution | 21 | 15 | 71.4 | T1059.004, T1059.007, T1106, T1559, T1569.002, T1675 |
  | TA0005 | Stealth | 40 | 32 | 80.0 | T1006, T1027, T1027.013, T1070.005, T1205.002, T1497.001, T1564.011, T1684.001 |
  | TA0009 | Collection | 16 | 13 | 81.3 | T1039, T1113, T1213.002 |
  | TA0003 | Persistence | 28 | 25 | 89.3 | T1133, T1205.002, T1505.006 |
  | TA0001 | Initial Access | 11 | 10 | 90.9 | T1133 |
  | TA0011 | Command and Control | 21 | 20 | 95.2 | T1205.002 |
  | TA0006 | Credential Access | 24 | 23 | 95.8 | T1558.002 |
  | TA0004 | Privilege Escalation | 23 | 23 | 100.0 | (none) |
  | TA0010 | Exfiltration | 3 | 3 | 100.0 | (none) |
  | TA0040 | Impact | 1 | 1 | 100.0 | (none) |

  coveredPct is Cypher's `round()`, which rounds half up: 13 of 16 is 81.25, shown as 81.3. Gap lists are compared as sets. 225 distinct priority techniques, 54 of them uncovered; a technique under two tactics is counted under each.
- **Sensitivity:** coverage per tactic moves with the generator's detection probabilities, which are synthetic. The two weakest tactics, Resource Development and Reconnaissance, are weakest partly by design (background gaps there are drawn at twice the rate) and partly because D3FEND models no countermeasure for most pre-compromise techniques, so only a detection can cover them.

## Countermeasure leverage

- **Parameters:** `$limit = 10`.
- **Invariant:** D3-ST Session Termination is the first row and the only one with groupCount 3, its groups being NIMBUS MANTICORE, UNC3886 and Volt Typhoon and its techniques T1133, T1563.001 and T1563.002; no row has groupCount above 2 after it; no returned defensive technique has a deployed control (every plannedControls entry is a planned control); rows are ordered by groupCount desc, techniqueCount desc, d3fendId.
- **Expected:** 5 rows (lists compared as sets):

  | d3fendId | defence | tactic | groupCount | techniqueCount | techniques | plannedControls |
  | -------- | ------- | ------ | ---------- | -------------- | ---------- | --------------- |
  | D3-ST | Session Termination | Evict | 3 | 3 | T1133, T1563.001, T1563.002 | Remote session idle timeout and forced logoff |
  | D3-DNR | Decoy Network Resource | Deceive | 2 | 3 | T1039, T1070.005, T1213.002 | Decoy network shares |
  | D3-NRAM | Network Resource Access Mediation | Isolate | 2 | 3 | T1039, T1070.005, T1213.002 | File share access brokering |
  | D3-SCA | System Call Analysis | Detect | 2 | 3 | T1049, T1106, T1113 | Kernel system call auditing |
  | D3-SCF | System Call Filtering | Isolate | 2 | 3 | T1049, T1106, T1113 | Linux system call filtering profiles |

  The four 2-group rows all name NIMBUS MANTICORE and Volt Typhoon.
- **Sensitivity:** `$limit = 1` returns only D3-ST. Only 5 defensive techniques close any priority gap, so a larger limit adds nothing. The 45 priority gaps with no D3FEND countermeasure appear in no row.

## Group-to-gap path

- **Parameters:** `$groupId = 'G0056'`.
- **Invariant:** the rows cover exactly five techniques, T1027.013, T1553.002, T1569.002, T1680 and T1685, and no covered PROMETHIUM technique; T1027.013, T1569.002, T1680 and T1685 each have routeCount 1 with via StrongPity and a 2-hop path G0056 → S0491 → technique; T1553.002 has routeCount 2 (via direct, a 1-hop path, and via StrongPity) and is the only technique with parentDetected true.
- **Expected:** 6 rows, in this order:

  | techniqueId | technique | via | routeCount | parentDetected | p |
  | ----------- | --------- | --- | ---------- | -------------- | - |
  | T1027.013 | Encrypted/Encoded File | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1027.013 |
  | T1569.002 | Service Execution | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1569.002 |
  | T1680 | Local Storage Discovery | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1680 |
  | T1685 | Disable or Modify Tools | StrongPity | 1 | false | PROMETHIUM → StrongPity → T1685 |
  | T1553.002 | Code Signing | StrongPity | 2 | true | PROMETHIUM → StrongPity → T1553.002 |
  | T1553.002 | Code Signing | direct | 2 | true | PROMETHIUM → T1553.002 |

- **Sensitivity:** counting a parent's deployed detection as coverage would drop T1553.002 and leave 4 rows, all via StrongPity. Truvasys reaches no gap. `$groupId = 'G1017'` (Volt Typhoon) returns 35 rows for 29 uncovered techniques.

## Shared artifact exposure

- **Parameters:** `$techniqueId = 'T1021.001'`.
- **Invariant:** the RDP Session row comes first with overlap false, d3fendId D3-ST, deployed false, levelsUp 3 and othersOnArtifact exactly `T1563.002 uncovered`; every Administrative Network Traffic row has overlap true and deployed true; no row for Administrative Network Traffic names an undeployed defence.
- **Expected:** 8 rows. Row 1: artifact RDP Session, actions [creates], overlap false, D3-ST Session Termination, deployed false, levelsUp 3, othersOnArtifact [T1563.002 uncovered]; its path runs T1021.001 → RDP Session → Remote Session → Network Session → Session ← D3-ST. Rows 2–8: artifact Administrative Network Traffic, actions [produces], overlap true, deployed true, levelsUp 1 (the defence acts on Network Traffic), othersOnArtifact [T1021.004 covered, T1563 covered], d3fendId in order D3-CSPP, D3-NTCD, D3-NTF, D3-NTSA, D3-PHDURA, D3-PMAD, D3-UGLPA.
- **Sensitivity:** `$techniqueId = 'T1563.002'` returns 1 row: RDP Session, actions [accesses], overlap false, D3-ST not deployed, levelsUp 3, othersOnArtifact [T1021.001 covered]. Marking the planned session-timeout control deployed turns that row to overlap true and makes T1563.002 covered.

## Campaign attribution chain

- **Parameters:** `$campaignId = 'C0043'`, `$maxGroups = 5`.
- **Invariant:** exactly one route, of 2 hops, C0043 → FRP (S1144) ← Volt Typhoon (G1017); no route through ShadowPad or T1588.004, and no other priority group.
- **Expected:** 1 row: groupId G1017, group Volt Typhoon, hops 2, via [Indian Critical Infrastructure Intrusions, FRP, Volt Typhoon].
- **Sensitivity:** with `$maxGroups = 8`, UNC3886 (G1048) is added by C0043 → T1588.004 Digital Certificates ← UNC3886 (2 hops; 2 rows). At 10, Volt Typhoon gains a 3-hop route through ShadowPad and T1680 (3 rows). At 15, PROMETHIUM and NIMBUS MANTICORE appear at 3 hops and Volt Typhoon and UNC3886 each return three routes; which 3-hop routes are shown among ties is not fixed. The starting value of 5 has no data-derived justification in `QUERIES.cypher`; for the record, in ATT&CK 20.1 the median technique used by any group is used directly by 4 groups (90th percentile 19 over all techniques), so 5 admits only uncommon intermediaries. C0043 was chosen because the public data already has this shape; nothing was edited to make it.
