# Indices and Benchmarks — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all eight CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the four node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `LegalEntity.name`, `Index.name`, `Index.indexType`, `Security.name`, `Security.securityType`, `Fund.name`, `CONSTITUENT_OF.weightPct`, `CONSTITUENT_OF.fromDate` and `HOLDS.weightPct`; note whether Import creates existence constraints for them.
6. Check that both `CONSTITUENT_OF` relationships of Yelveda Electric Ordinary Shares (SEC-00357) to IDX-001 survived the import (fromDate 2018-03-19 and 2026-06-22). They are the one parallel pair, kept apart by the mapping key `fromDate`.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `LegalEntity` | 389 (378 with an LEI; 2 index providers, 12 fund managers, 368 issuers and 7 intermediate holding companies that issue nothing) |
| `Security` | 488 (318 common shares, 170 corporate bonds) |
| `Index` | 5 (2 equity, 1 credit, 2 blended) |
| `Fund` | 30 (21 mutual funds, 4 exchange-traded funds, 3 hedge funds, 1 pension fund, 1 closed-end investment) |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `ISSUED_BY` | 488 | `securities.csv` |
| `DIRECTLY_CONSOLIDATED_BY` | 77 | `entity_parents.csv` |
| `CONSTITUENT_OF` (Security → Index) | 551 | `index_constituents.csv` |
| `CONSTITUENT_OF` (Index → Index) | 5 | `index_components.csv` |
| `PUBLISHED_BY` | 5 | `indices.csv` |
| `TRACKS` | 6 | `funds.csv` |
| `BENCHMARKED_AGAINST` | 20 | `funds.csv` |
| `HOLDS` | 3,613 | `holdings.csv` |
| `MANAGED_BY` | 30 | `funds.csv` |

Only `index_constituents.csv` repeats an endpoint pair: SEC-00357 → IDX-001 twice, told apart by `fromDate`. Every other relationship row becomes one relationship.

Index memberships on 2026-10-30 (the weighting date of every index and the reporting date of every fund):

| Index | Type | Constituents in force | Other rows |
| ----- | ---- | --------------------- | ---------- |
| IDX-001 Vantrell Global Equity Index (USD) | equity index | 260 securities, weights sum to 100 | 11 ended (2 at the June 2026 review, 8 between 2023 and 2025, 1 earlier spell of SEC-00357); 4 announced additions from 2026-12-21; 3 of the 260 end on 2026-12-21 |
| IDX-002 Vantrell Europe Equity Index (EUR) | equity index | 114 securities, weights sum to 100 | none |
| IDX-003 Quillmere Global Corporate Bond Index (USD) | credit index | 150 bonds, weights sum to 100 | 12 ended, monthly dates 2022–2025 |
| IDX-004 Vantrell Global Balanced 60/40 Index (USD) | blended index | IDX-001 60, IDX-003 40 (since 2019-12-31) | none |
| IDX-005 Vantrell Cautious Balanced 50/50 Index (EUR) | blended index | IDX-002 50 (since 2026-07-01), IDX-003 50 | IDX-001 50 from 2019-12-31 to 2026-07-01 |

Group depth reaches three levels of `DIRECTLY_CONSOLIDATED_BY` (Vornell Software Ordinary Shares, SEC-00267, an IDX-002 constituent). Funds are invested at about 95.8% to 99.8% of net assets; the rest is cash.

### How the data was generated

A seeded, deterministic script (`generate.py`, kept outside the package with the batch build's generators; seed `20261210`) builds a background and then adds each seeded pattern explicitly. All names are fictional. LEIs are random 18-character prefixes with valid ISO 7064 check digits; there are no ISINs or other market identifiers. Every date is midnight UTC.

**Background**

- **298 corporate groups** (2 seeded, 296 background) across 13 countries, mostly the US, GB, NL, JP and CA. Each has a parent whose common share is its main listing; 8 background companies have Class A and Class B shares, and 8 background groups have a listed subsidiary one to three levels below the parent, through intermediate holding companies (`… Holdings B.V.`, `… Beteiligungen GmbH`, `… International Holdings Ltd`) that issue nothing. Bonds are issued by the parent or by a financing subsidiary (`… Finance B.V.`, `… Capital LLC`, `… Funding plc`), 170 in all; 11 financing subsidiaries have no LEI.
- **Indices.** IDX-001 holds the largest background shares by a capitalization measure, with the background lines capped at 2.6% and the excess spread pro rata; its quarterly reviews take effect on the Monday after the third Friday of March, June, September and December (rows from 2016 to June 2026, then the announced December 2026 review). IDX-002 holds the 88 European members of IDX-001 plus 26 Europe-only names, weighted on the same measure. IDX-003 holds 150 of the 170 bonds, weighted by amount outstanding; the 12 that left did so on the first of a month. The blended indices are fixed-weight combinations described in the table above.
- **30 funds**, every one reporting on 2026-10-30. Six track an index at index weight: three IDX-001 funds (Selvique World Equity Tracker ETF, FND-002, holds only the 241 largest names plus the three December deletions), one each for IDX-002 and IDX-003 (FND-005 holds the 120 largest bonds), and FND-006, which tracks IDX-004 through IDX-001 and the 120 largest bonds. Twenty are active, benchmarked against IDX-001 (8), IDX-002 (4), IDX-003 (3), IDX-004 (3) and IDX-005 (2); the background active funds hold 38–140 names, mixing benchmark names biased to the largest with conviction weights, and reach an overlap of about 25–46% with their benchmark. Four funds have neither link: three hedge funds and a closed-end investment trust with concentrated books.
- **Off-index holdings.** Shares and bonds outside every index are held by up to three funds each, drawn from the active and unbenchmarked funds, so off-benchmark positions are common but not crowded.

**Seeded signals**

- **S1 — Issuer group above 10% of an index.** Bostavia Aerospace Inc. (LE-0015, US): Class A Common Stock (SEC-00001) 4.6 and Class B Common Stock (SEC-00002) 3.1 in IDX-001, issued by the parent, plus Bostavia Networks Common Stock (SEC-00003) 2.9, issued by Bostavia Networks Ltd. (CA), which reports Bostavia Holdings B.V. (NL) as its parent, which reports Bostavia Aerospace Inc.: **10.6%** of IDX-001, though no line exceeds 4.6. Two Bostavia Finance B.V. bonds (SEC-00004, SEC-00005) are IDX-003 constituents at 0.516 each, so in IDX-004 the group is 0.6 × 10.6 + 0.4 × 1.032 = **6.7728%** across five lines.
- **S2 — Issuer-group near miss.** Nolvundra Industries K.K. (LE-0019, JP): its Ordinary Shares (SEC-00006) 4.4, Nolvundra Electric Ordinary Shares (SEC-00007, one level down) 2.8 and Nolvundra Logistics Ordinary Shares (SEC-00008, two levels down through Nolvundra Holdings K.K.) 1.8: **9.0%** of IDX-001. No other group in IDX-001 exceeds 2.6001 (Morvery Steel Inc., one line).
- **S3 — Fund close to its benchmark.** Weskando Global Core Equity Fund (FND-007, benchmark IDX-001) holds 228 IDX-001 members and nothing else: overlap **85.0**, active share 15.0. It holds all three December deletions. Near miss: Vornayne Global Quality Equity Fund (FND-008, IDX-001) at **60.0**, with 161 of its 166 holdings in the index. Every other active fund is between 21.06 and 45.41.
- **S4 — Two funds with different benchmarks holding the same names.** Delveda Global Leaders Equity Fund (FND-009, Delveda Investment Management Ltd, benchmark IDX-001) and Delvith European Opportunities Fund (FND-015, Delvith Kapitalverwaltung AG, benchmark IDX-002) both hold the same 40 mid-sized European shares, at 70.0% and 70.4% of their assets with small differences per line: shared weight **69.57**. FND-009's other 28% is in 60 non-European IDX-001 names; FND-015's is in 35 other IDX-002 names. Neither benchmark contains the other.
- **S5 — December rebalance of IDX-001, effective 2026-12-21**, announced after the weighting date. Four additions with pro-forma weights: Tarvique Robotics Ordinary Shares (SEC-00370) 0.421 and Corvilde Shipping Ordinary Shares (SEC-00324) 0.3075, both already IDX-002 constituents; Ilmando Foods Common Stock (SEC-00111) 0.184 and Pyrnonic Chemicals Common Stock (SEC-00171) 0.116, in no index today and held by Holventh Global Opportunities Fund (FND-010; FND-027 also holds SEC-00111). Three deletions, the three smallest non-European members: Elskolis Logistics Common Stock (SEC-00343) 0.0155, Lornolis Aerospace Common Stock (SEC-00294) 0.0132 and Weskundra Instruments Common Stock (SEC-00347) 0.0108. The change reaches the 11 funds linked to IDX-001 directly and the 4 linked to IDX-004, which holds IDX-001 at 60%. **Near miss:** Weskando Cautious Managed Fund (FND-025) and Delvith Defensive Allocation Fund (FND-026) are benchmarked against IDX-005, which held IDX-001 until 2026-07-01 and has held IDX-002 since, so the December change does not reach them.
- **S5a — June 2026 review of IDX-001, effective 2026-06-22.** Additions: Yelveda Electric Ordinary Shares (SEC-00357, rejoining after an earlier spell from 2018-03-19 to 2024-06-24), Brelundra Utilities Common Stock (SEC-00134) and Erstenth Media Common Stock (SEC-00135). Deletions: Dravundra Materials Common Stock (SEC-00059) and Haskister Motors Common Stock (SEC-00061). On that date IDX-005 still held IDX-001, so this review reaches FND-025 and FND-026 as well. IDX-002 also added two names on 2026-06-22 (SEC-00011, SEC-00240).
- **S6 — Crowded off-benchmark positions.** Haskoro Robotics Common Stock (SEC-00024) is held by 9 funds (FND-008, FND-010, FND-011, FND-012, FND-013, FND-022, FND-027, FND-028, FND-029) and Brelayne Instruments Common Stock (SEC-00072) by 8 (FND-010, FND-011, FND-014, FND-023, FND-024, FND-027, FND-028, FND-030); neither has ever been in an index. Near miss: Gorvane Materials Common Stock (SEC-00142), held by 5. Every other security outside every index on 2026-10-30 is held by at most 3 funds.

## Index constituents at a date

- **Parameters:** `$indexId = 'IDX-001'`, `$asOf = '2026-10-30'`, `$limit = 25`
- **Invariant:** returns at most `$limit` rows, all for the Vantrell Global Equity Index, published by Vantrell Index Services Ltd; every row carries the same members and totalWeightPct; ordered by weightPct descending; no announced addition (fromDate 2026-12-21) and no ended membership appears.
- **Expected:** 25 rows; members 260, totalWeightPct 100.0. The first ten, each constituentType `common share` and memberSince 2015-12-31: SEC-00001 Bostavia Aerospace Class A Common Stock 4.6, SEC-00006 Nolvundra Industries Ordinary Shares 4.4, SEC-00002 Bostavia Aerospace Class B Common Stock 3.1, SEC-00003 Bostavia Networks Common Stock 2.9 (issuer Bostavia Networks Ltd.), SEC-00007 Nolvundra Electric Ordinary Shares 2.8, SEC-00265 Morvery Steel Common Stock 2.6001, SEC-00151 Holvister Retail Ordinary Shares 2.6, SEC-00371 Korvane Energy Common Stock 1.9349, SEC-00008 Nolvundra Logistics Ordinary Shares 1.8, SEC-00093 Abroro Foods Common Stock 1.6318. All 25 rows have constituentType `common share`; 22 have memberSince 2015-12-31, the exceptions being SEC-00041 (2025-03-24), SEC-00238 (2025-06-23) and SEC-00356 (2021-06-21).
- **Sensitivity:** `$indexId = 'IDX-005'` with `$asOf = '2026-10-30'` returns 2 rows, IDX-002 and IDX-003 at 50.0 each (constituentType `index`, no issuer); with `$asOf = '2026-03-31'` it returns IDX-001 and IDX-003 instead. `$indexId = 'IDX-001'`, `$asOf = '2026-12-21'` gives members 261 and totalWeightPct 100.989: the four additions join and the three deletions leave, and the total is no longer 100 because the additions carry pro-forma weights.

## Fund versus benchmark overlap

- **Parameters:** `$minOverlapPct = 40`
- **Invariant:** returns only funds with a `BENCHMARKED_AGAINST` relationship (never FND-001 to FND-006, which track, nor FND-027 to FND-030, which have neither); FND-007 is first and FND-008 is returned; activeSharePct equals 100 − overlapPct on every row; ordered by overlapPct descending.
- **Expected:** 4 rows — FND-007 Weskando Global Core Equity Fund, Vantrell Global Equity Index, overlapPct 85.0, activeSharePct 15.0, heldMembers 228, holdings 228, indexMembers 260; FND-008 Vornayne Global Quality Equity Fund, 60.0, 40.0, 161, 166, 260; FND-021 Falqique Investment Grade Credit Fund, Quillmere Global Corporate Bond Index, 45.41, 54.59, 80, 82, 150; FND-019 Vornayne Global Credit Fund, same benchmark, 42.13, 57.87, 70, 73, 150.
- **Sensitivity:** `$minOverlapPct = 59` returns FND-007 and FND-008; `61` returns FND-007 alone, so the near miss separates between 60 and 85. `0` returns all 20 benchmarked funds; the lowest is FND-009 at 21.06, and the blended-benchmark funds show the look-through: FND-022 Delveda Balanced Fund has indexMembers 410 (260 + 150) and FND-025 Weskando Cautious Managed Fund 264 (114 + 150, because IDX-005 held IDX-002 on the reporting date). Three background funds sit just under the starting value (FND-016 39.91, FND-020 39.77, FND-014 39.63). The starting value of 40 comes from the closet-indexing literature (active share below 60%), not from the data; the generator's background targets of 18–42% keep ordinary active funds below it.

## Overlap between funds

- **Parameters:** `$fundId = 'FND-009'`, `$minSharedPct = 50`
- **Invariant:** never returns the anchor; never returns a fund whose tracked or benchmark index is IDX-001 (the anchor's benchmark) or IDX-004 (a blend that holds IDX-001); returns FND-015; ordered by sharedPct descending.
- **Expected:** 1 row — fund Delveda Global Leaders Equity Fund, manager Delveda Investment Management Ltd, reference Vantrell Global Equity Index; otherFundId FND-015, Delvith European Opportunities Fund, Delvith Kapitalverwaltung AG, otherReference Vantrell Europe Equity Index, sharedPct 69.57, sharedNames 40, sameManager false.
- **Sensitivity:** `$minSharedPct = 20` returns 5 rows: FND-015 69.57, FND-018 Quorvundra Europe Select Equity Fund 26.27, FND-016 Weskando Europe Equity Fund 25.55, FND-004 Delvane Europe Equity Index ETF 22.75, FND-030 Falqique Global Investment Trust 21.25 (no reference). The filter is visible there: FND-014 Ruskora Global Equity Fund shares 31.65 and FND-008 26.03, but both are benchmarked against IDX-001 and are left out. With `$fundId = 'FND-006'` (tracks IDX-004) and `$minSharedPct = 20`, only FND-025 (IDX-005) at 23.51 is returned: every IDX-001, IDX-003 and IDX-004 fund is excluded as related, and IDX-005 is not related because it is not a component of IDX-004. The starting value of 50 has no strong prior behind it; on this data the seeded pair is the only one above 32 once related benchmarks are excluded.

## Crowded off-benchmark positions

- **Parameters:** `$asOf = '2026-10-30'`, `$minFunds = 6`
- **Invariant:** every row is a security with no `CONSTITUENT_OF` in force on 2026-10-30, and holders ≥ `$minFunds`; SEC-00024 and SEC-00072 are returned and SEC-00142 is not; ordered by holders descending; fundIds are sorted and their count equals holders.
- **Expected:** 2 rows — SEC-00024 Haskoro Robotics Common Stock, common share, Haskoro Robotics Corp., holders 9, avgWeightPct 0.8511, maxWeightPct 2.3506, fundIds FND-008, FND-010, FND-011, FND-012, FND-013, FND-022, FND-027, FND-028, FND-029; SEC-00072 Brelayne Instruments Common Stock, Brelayne Instruments Corp., holders 8, avgWeightPct 0.9135, maxWeightPct 2.7028, fundIds FND-010, FND-011, FND-014, FND-023, FND-024, FND-027, FND-028, FND-030.
- **Sensitivity:** `$minFunds = 5` adds the near miss SEC-00142 Gorvane Materials Common Stock (5 holders); `3` returns 9 rows, adding six background securities with 3 holders each (SEC-00071, SEC-00158, SEC-00197, SEC-00275, SEC-00291, SEC-00377). With `$asOf = '2026-12-21'` the three December deletions leave IDX-001 and appear as off-index positions of the funds that still hold them (SEC-00294 and SEC-00343 with 6 holders each, SEC-00347 with 5), while SEC-00111 and SEC-00171 join the index and drop out. The starting value is a fifth of the 30 funds, rounded up; it is a starting point with no strong prior, and the background design (at most 3 holders for an unseeded name) is what makes 6 separate cleanly.

## Issuer-group concentration inside an index

- **Parameters:** `$indexId = 'IDX-001'`, `$asOf = '2026-10-30'`, `$capPct = 10`
- **Invariant:** returns exactly the three Bostavia Aerospace Inc. lines, each with groupWeightPct 10.6 and groupLines 3; no Nolvundra line; every `p` starts at Bostavia Aerospace Inc., passes the line's security and ends at the Vantrell Global Equity Index; the sum of weightPct over the rows equals groupWeightPct.
- **Expected:** 3 rows — SEC-00001 Bostavia Aerospace Class A Common Stock 4.6, issuerChain [Bostavia Aerospace Inc.]; SEC-00002 Bostavia Aerospace Class B Common Stock 3.1, [Bostavia Aerospace Inc.]; SEC-00003 Bostavia Networks Common Stock 2.9, [Bostavia Networks Ltd., Bostavia Holdings B.V., Bostavia Aerospace Inc.]. The third `p` is Bostavia Aerospace Inc. ← Bostavia Holdings B.V. ← Bostavia Networks Ltd. ← SEC-00003 → IDX-001 (two `DIRECTLY_CONSOLIDATED_BY`, one `ISSUED_BY`, one `CONSTITUENT_OF`); the first two are Bostavia Aerospace Inc. ← SEC-0000x → IDX-001.
- **Sensitivity:** `$capPct = 8.5` adds the near miss: three Nolvundra Industries K.K. lines at 9.0 (SEC-00006 4.4, SEC-00007 2.8, SEC-00008 1.8 with issuerChain Nolvundra Logistics K.K., Nolvundra Holdings K.K., Nolvundra Industries K.K.), 6 rows in all. `$indexId = 'IDX-004'`, `$capPct = 6` returns the five Bostavia lines at 6.7728 through the blend: the three shares at 2.76, 1.86 and 1.74 by way of IDX-001, and the two Bostavia Finance B.V. bonds at 0.2064 each by way of IDX-003, with issuerChain Bostavia Finance B.V., Bostavia Aerospace Inc. **Bound:** with `DIRECTLY_CONSOLIDATED_BY*0..1` (and `levels = 1`) the group splits — at `$capPct = 2.5` Bostavia Aerospace Inc. shows 7.7 over two lines and Bostavia Holdings B.V. appears as a separate 2.9 group — so at the starting cap of 10 nothing is returned. The starting value of 10 is the UCITS single-issuer limit, chosen before the data; the seeded groups were then built at 10.6 and 9.0 to sit either side of it.

## Rebalance impact

- **Parameters:** `$indexId = 'IDX-001'`, `$effectiveDate = '2026-12-21'`
- **Invariant:** every row has additions 4 and deletions 3; returns every fund whose reference is IDX-001 (FND-001, FND-002, FND-003, FND-007 to FND-014) with indexShareOfReferencePct 100.0, and every fund whose reference is IDX-004 (FND-006, FND-022, FND-023, FND-024) with 60.0; never FND-025 or FND-026; every `p` starts at IDX-001 and ends at the row's fund, through IDX-004 for the 60.0 rows; additionsHeld and deletionsHeld only name securities from the seeded lists.
- **Expected:** 15 rows. FND-014 Ruskora Global Equity Fund deletionsHeld [SEC-00294] 0.3444; FND-008 [SEC-00343] 0.2946; FND-007 [SEC-00294, SEC-00343, SEC-00347] 0.2223; the three IDX-001 trackers FND-002 0.0396, FND-001 0.0395, FND-003 0.0391, each holding all three deletions; FND-010 additionsHeld [SEC-00111, SEC-00171]; FND-009, FND-011, FND-012, FND-013 hold no changed security; additionWeightInReferencePct 1.0285 on the 100.0 rows. Then FND-006 (TRACKS IDX-004) deletionsHeld all three, 0.0235, and FND-022, FND-023, FND-024 holding none; additionWeightInReferencePct 0.6171 on the 60.0 rows. No returned fund holds SEC-00324 or SEC-00370.
- **Sensitivity:** `$effectiveDate = '2026-06-22'` (the June review: 3 additions, 2 deletions) returns 17 rows, the same 15 funds plus FND-025 and FND-026 at 50.0 through IDX-005, which still held IDX-001 that day; that is the near miss the December date separates. `$effectiveDate = '2026-12-22'` returns no rows (no membership starts or ends that day). `$indexId = 'IDX-002'`, `$effectiveDate = '2026-06-22'` returns the 5 IDX-002 funds (FND-004, FND-015 to FND-018) for 2 additions and 0 deletions; FND-025 and FND-026 are not reached, because IDX-002 only became a component of IDX-005 on 2026-07-01.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Index.properties.indexType`. Maps a corporate bond index to FIBO's credit index, whose definition centres on credit events (credit default swap indices); a reviewer should confirm that "credit index" is acceptable for cash corporate bond benchmarks or propose "bond index". The open value set (equity index, credit index, blended index) is a stipulation.
- TODO(review): inferred description — `nodes.Index.properties.weightingMethod`. The values (free-float market capitalization, market value, equal, fixed) are market vocabulary, not FIBO; FIBO defines only the capitalization-based weighting function. Deliberately no `one_of`.
- TODO(review): inferred description — `nodes.Index.properties.weightingDate`. A property this package adds to record which snapshot the CONSTITUENT_OF weights describe.
- TODO(review): inferred description — `relationships.securityConstituentOf.properties.weightPct`. The reading of the weight on an ended membership (last weight before it left) and on an announced addition (pro-forma weight) is a stipulation; providers publish these differently.
- TODO(review): inferred description — `relationships.indexConstituentOf`. Blended benchmarks are modelled as a CONSTITUENT_OF from one index to another, after FIBO's basket of indices; confirm that fixed weights restored at each rebalance match the blends the audience uses.
- TODO(review): inferred description — `relationships.tracks` and `relationships.benchmarkedAgainst` (`max_count` 1 each, and a fund having at most one of the two). Some funds state a primary and a secondary benchmark.
- TODO(review): `SEC/Funds/CollectiveInvestmentVehicles.rdf`, where FIBO's portfolio benchmark and "assessed against" concepts live, is at maturity Provisional at the pinned commit. `BENCHMARKED_AGAINST` carries no `reference` (it is an added relationship), so nothing in the package depends on it; confirm whether a reference should be added once the module is released.
- TODO(review): the 40% starting value in "Fund versus benchmark overlap" cites the closet-indexing literature and supervisors' screens (active share below 60%); confirm the framing with a product-governance owner. Supervisors also use tracking error, which this package does not hold.
- TODO(review): the 10% starting value in "Issuer-group concentration inside an index" cites the UCITS single-issuer limit and capped index methodologies; confirm with an index or ETF owner.
- TODO(review): domain reviewer not yet assigned for this package.
