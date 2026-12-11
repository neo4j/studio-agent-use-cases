# Benchmark Rates: Contract Dependency and Fallbacks — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all eight CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the six node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Rate.name`, `Rate.rateType`, `Rate.currency`, `Rate.status`, `Loan.currentBalance`, `Security.name`, `Security.securityType`, `Trade.productType`, `SwapLeg.legType`, `SwapLeg.payReceive`, and `FALLS_BACK_TO.fallbackProvision` and `FALLS_BACK_TO.fallbackOrder`; note whether Import creates existence constraints for them.
6. `fallback_steps.csv` repeats two endpoint pairs (RATE-010 to RATE-006 under FBP-04 and FBP-05; RATE-006 to RATE-004 under FBP-04 and FBP-14). The mapping keys `FALLS_BACK_TO` on `fallbackProvision`, so Import must create 22 relationships, not 20. If it creates 20, the relationship key was lost and Contracts stranded if a rate ceased will be wrong.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Rate` | 25: 19 active, 5 ceased, 1 non-representative; 13 USD, 6 EUR, 4 GBP, 2 JPY. By type: 8 interbank offered rates, 5 overnight rates, 4 term rates, 4 compounded averages, 2 compounded indices, 1 credit-sensitive rate, 1 base rate |
| `LegalEntity` | 8, all rate administrators |
| `Loan` | 1,000, all floating, all in US dollars; 385 carry a fallback provision |
| `Security` | 300 floating-rate debt securities (244 corporate bonds, 46 asset-backed securities, 10 government bonds; 143 USD, 75 EUR, 55 GBP, 27 JPY); 112 carry a fallback provision |
| `Trade` | 1,200: 604 interest rate swaps, 334 overnight index swaps, 133 cross-currency interest rate swaps, 129 basis swaps |
| `SwapLeg` | 2,400 (938 fixed, 1,462 floating); 462 floating legs carry a fallback provision |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `ADMINISTERED_BY` | 25 | `rates.csv` |
| `DERIVED_FROM` | 11 | `rate_derivations.csv` |
| `FALLS_BACK_TO` | 22 steps in 15 provisions (FBP-01 to FBP-15) | `fallback_steps.csv` |
| `HAS_LEG` | 2,400 | `swap_legs.csv` |
| `REFERENCES_RATE` | 2,762: 1,000 from loans, 300 from securities, 1,462 from floating legs | `loans.csv`, `securities.csv`, `swap_legs.csv` |
| `HEDGES` | 41: 28 to loans, 13 to securities | `trades.csv` |

Administrators: Castmoor Rate Administration Inc. (LE-001, the USD overnight rate RATE-001 and the index and averages built on it), Ellery Benchmark Administration Ltd (LE-002, term rates in three currencies), Brightwater Interbank Rates Ltd (LE-003, the USD and GBP interbank offered rates, all ceased or non-representative), Aubrac Euro Rate Services S.A. (LE-004), Vauden Money Markets Institute ASBL (LE-005), Ravensby Sterling Rates plc (LE-006), Kisaragi Rate Services K.K. (LE-007) and Tarrant Index Services LLC (LE-008, the USD fallback rates, a credit-sensitive rate and a base rate). Derivations: RATE-002 from RATE-001; RATE-003 from RATE-002 and from RATE-001; RATE-004, RATE-007 and RATE-008 from RATE-002; RATE-005 and RATE-006 from RATE-001; RATE-015 and RATE-016 from RATE-014; RATE-021 from RATE-020. Loan balances run from 2.0 to 322.2 million; every `balanceAsOfDate` is 2026-11-30; maturities run from 2027 to 2046.

### How the data was generated

A seeded, deterministic script (`generate.py`, kept outside the package with `build_ontology.py` and `expectations.py`, which derives the figures below from the CSVs; seed `20261211`) writes the administrators and rates, the derivations and the fallback provisions, then the seeded contracts, then background loans, securities and trades, and finally scales the balances of background USD loans on rates outside RATE-001's derivation tree so that tree carries 45% of USD amounts. All names are fictional. LEIs are synthetic and carry valid ISO 7064 check digits.

**Background**

- **Fallback provisions** are waterfalls written for one starting rate. Background contracts on a ceased or non-representative rate follow a provision that reaches an active rate: FBP-01 or FBP-03 on RATE-009, FBP-02 or FBP-04 on RATE-010, FBP-15 on RATE-011, FBP-08 on RATE-019, FBP-10 on RATE-022, FBP-11 on RATE-023. Contracts on four active rates carry a provision too: 365 of the 369 on RATE-006 follow FBP-14 (to RATE-004; the other 4 are seeded with none), all 37 on RATE-018 follow FBP-13 (to RATE-014), 79 of the 133 on RATE-017 follow FBP-09 and 38 of the 51 on RATE-025 follow FBP-12. Contracts on the other 15 active rates carry no provision.
- **Loans** are USD only and reference USD rates. **Securities** and **swap legs** reference rates in their own currency.
- **Matched hedges**: 34 interest rate swaps hedge a background loan or security with a floating leg on the item's own rate (T-00013 to T-00046).

**Seeded signals**

- **S1 — Blast radius of an overnight rate.** RATE-001 (Castmoor Dollar Overnight Rate) feeds a compounded index (RATE-002), two averages (RATE-003, also directly from RATE-001, and RATE-004), two term rates published by Ellery (RATE-005, RATE-006) and two fallback rates published by Tarrant (RATE-007, RATE-008). Near miss: RATE-012 and RATE-013 are USD rates not derived from it.
- **S2 — No working fallback.** 20 contracts on ceased rates have no provision: loans L-00001 to L-00006 (RATE-010) and L-00007 to L-00010 (RATE-009); securities SEC-00001 to SEC-00003 (RATE-022), SEC-00004 and SEC-00005 (RATE-011), SEC-00006 (RATE-019); legs T-00001-2 and T-00002-2 (RATE-010), T-00003-2 and T-00004-2 (RATE-022). Five securities SEC-00007 to SEC-00011 follow FBP-06, RATE-010 to RATE-011 to RATE-009, all ceased. Three more contracts on non-representative RATE-023 have no provision: SEC-00015, SEC-00016 and leg T-00005-2. Near miss: SEC-00012 to SEC-00014 follow FBP-07, RATE-010 to ceased RATE-009 and then to active RATE-006.
- **S3 — What-if cessation of RATE-006.** L-00011 to L-00016 follow FBP-05, a single step from RATE-010 to RATE-006; L-00023 to L-00026 reference RATE-006 with no provision; SEC-00012 to SEC-00014 (S2's near miss) land on RATE-006. Near miss: L-00017 to L-00022 follow FBP-04, RATE-010 to RATE-006 and then RATE-004.
- **S4 — Hedge basis mismatches.** T-00006 (leg on RATE-004) hedges L-00027 (RATE-006); T-00007 (RATE-006) hedges SEC-00017 (RATE-012); T-00008 (ceased RATE-010) hedges L-00028 (RATE-006); T-00009 (3M RATE-006) hedges L-00029 (1M RATE-005); T-00010 (6M RATE-018) hedges SEC-00018 (3M RATE-017); T-00011 (USD RATE-006) hedges SEC-00019 (GBP RATE-021). Near miss: T-00012, a basis swap with legs on RATE-004 and RATE-006, hedges L-00030 on RATE-006.
- **S5 — Administrator concentration.** Contracts depending on RATE-001, directly or through RATE-002 to RATE-008, carry 45.0% of USD amounts, though only 24.5% reference Castmoor's own rates.

## Rate overview

- **Parameters:** `$rateId = 'RATE-010'`
- **Invariant:** exactly one row for the rate; the counts equal the `REFERENCES_RATE` relationships into it by contract label; `fallbackStepsOut` lists every `FALLS_BACK_TO` leaving it.
- **Expected:** 1 row: Brightwater Dollar Interbank Offered Rate 3M, interbank offered rate, 3M, USD, ceased, cessationDate 2023-06-30, administrator Brightwater Interbank Rates Ltd, calculatedFrom and feedsRates empty, fallbackStepsOut `FBP-02 step 1 -> RATE-008`, `FBP-04 step 1 -> RATE-006`, `FBP-05 step 1 -> RATE-006`, `FBP-06 step 1 -> RATE-011`, `FBP-07 step 1 -> RATE-009` (any order), loans 144, securities 24, swapLegs 60, withoutFallbackProvision 8 (L-00001 to L-00006, T-00001-2, T-00002-2).
- **Sensitivity:** `$rateId = 'RATE-003'` shows the double derivation: calculatedFrom RATE-001 and RATE-002.

## Benchmark usage inventory

- **Parameters:** none
- **Invariant:** one row per rate (25); rates that are not active first, then active rates with a cessation date, then the rest by contracts descending; `contracts` = loans + securities + swapLegs.
- **Expected:** 25 rows. First seven: RATE-010 (228 contracts: 144 loans, 24 securities, 60 legs; 8 without provision), RATE-009 (133; 4), RATE-022 (54; 5), RATE-023 (non-representative, 29; 3), RATE-019 (15; 1), RATE-011 (4; 2), then RATE-025 (active, cessation 2027-12-31, 51; 13). Then RATE-006 (369; 4), RATE-001 (338; 338), RATE-012 (316), RATE-013 (251) and on down to RATE-015 (12).
- **Sensitivity:** ordering on contracts alone would bury the six unusable rates and RATE-025 below the active overnight and term rates.

## Benchmark blast radius

- **Parameters:** `$rateId = 'RATE-001'`
- **Invariant:** every row is a rate with a `DERIVED_FROM` route of at most three steps to the anchor, each rate once; `hops` = length of p; the anchor is the only row at hops 0.
- **Expected:** 8 rows: RATE-001 (hops 0; 14 loans, 17 securities, 307 legs), RATE-002 (1; 0, 21, 0), RATE-003 (1; 32, 25, 2), RATE-005 (1; 74, 0, 58), RATE-006 (1; 156, 15, 198), RATE-004 (2; 27, 0, 26), RATE-007 (2; 19, 2, 10), RATE-008 (2; 11, 5, 33). RATE-003's path is the direct step to RATE-001, not the two-step route through RATE-002.
- **Sensitivity:** enumerating every path instead of `SHORTEST 1` returns RATE-003 twice. A bound of one step drops RATE-004, RATE-007 and RATE-008. `$rateId = 'RATE-014'` returns 3 rows (RATE-014, RATE-015, RATE-016); `$rateId = 'RATE-012'` returns the anchor alone.

## Contract rate dependencies

- **Parameters:** `$contractId = 'T-00012'`
- **Invariant:** each row's path starts at a contract, takes one `REFERENCES_RATE` step and then at most three `DERIVED_FROM` steps; one row per (contract, upstream rate); a fixed leg contributes nothing.
- **Expected:** 5 rows: T-00012-1 with RATE-004 (hops 0, Castmoor Rate Administration Inc.), RATE-002 (1, Castmoor) and RATE-001 (2, Castmoor); T-00012-2 with RATE-006 (0, Ellery Benchmark Administration Ltd) and RATE-001 (1, Castmoor).
- **Sensitivity:** `$contractId = 'T-00012-2'` returns the last two rows only; `$contractId = 'L-00023'` (on RATE-006) returns RATE-006 and RATE-001; a loan on RATE-013 returns one row.

## Fallback waterfall for a contract

- **Parameters:** `$contractId = 'SEC-00012'`
- **Invariant:** every step after 0 is a `FALLS_BACK_TO` with the contract's own `fallbackProvision`; at most one row per contract has `appliesNow` true, and it is the first active rate in step order.
- **Expected:** 3 rows under FBP-07: step 0 RATE-010 (ceased, spread null, appliesNow false), step 1 RATE-009 (ceased, 0.0, false), step 2 RATE-006 (active, 25.75, true).
- **Sensitivity:** without the provision filter the walk from RATE-010 follows every provision's steps and mixes them (FBP-07's step to RATE-009 continues along FBP-01 and FBP-03): 21 rows, 10 of them marked as applying. `$contractId = 'SEC-00007'` (FBP-06) returns 3 rows with no `appliesNow` true; `$contractId = 'L-00001'` returns step 0 only.

## Contracts with no working fallback

- **Parameters:** none
- **Invariant:** every row references a ceased or non-representative rate, and no rate on its fallback walk (same provision, at most three steps) is active; contracts with no provision have a rate chain of one; no contract appears twice.
- **Expected:** 28 rows. Ceased RATE-009: L-00007 to L-00010. Ceased RATE-010: L-00001 to L-00006, SEC-00007 to SEC-00011 (FBP-06, rateChain RATE-010, RATE-011, RATE-009), legs T-00001-2 and T-00002-2. Ceased RATE-011: SEC-00004, SEC-00005. Ceased RATE-019: SEC-00006 (EUR). Ceased RATE-022: SEC-00001 to SEC-00003, legs T-00003-2 and T-00004-2 (GBP). Non-representative RATE-023: SEC-00015, SEC-00016, leg T-00005-2. 23 rows have reason `no fallback provision`, 5 `every fallback rate is ceased or non-representative`. SEC-00012 to SEC-00014 are absent.
- **Sensitivity:** limiting the anchor to `ceased` drops the 3 RATE-023 rows (25 rows). Removing the provision filter on the walk lets every contract follow other contracts' provisions to an active rate, and the result is empty.

## Contracts stranded if a rate ceased

- **Parameters:** `$rateId = 'RATE-006'`, `$limit = 50`
- **Invariant:** every row's walk touches the lost set (the rate and the rates derived from it within three steps), has an active rate today, and has no active rate outside the lost set; largest amounts first.
- **Expected:** 13 rows: SEC-00014 (540,000,000), SEC-00012 (510,000,000), SEC-00013 (450,000,000), all FBP-07 via ceased RATE-009; L-00011 to L-00016 (FBP-05); L-00023 to L-00026 (RATE-006, no provision). L-00017 to L-00022 (FBP-04) and the RATE-006 contracts on FBP-14 are absent: RATE-004 is outside the lost set.
- **Sensitivity:** `$rateId = 'RATE-004'` returns 55 rows: the 53 contracts on RATE-004 (none has a provision) and SEC-00058 and SEC-00088, on ceased RATE-011 with FBP-15, whose only step is to RATE-004; `$rateId = 'RATE-001'` loses the whole Castmoor tree and strands 1,398 contracts, so `$limit` caps it; `$rateId = 'RATE-002'` strands 323.

## Hedge basis mismatches

- **Parameters:** none
- **Invariant:** every row is a `HEDGES` relationship where no floating leg of the trade references the hedged item's rate; `mismatches` starts with `rate` and adds `tenor` and `currency` only when no hedge rate shares them.
- **Expected:** 6 rows: T-00009 (Loan L-00029, RATE-005 1M USD vs RATE-006 3M; rate, tenor), T-00010 (Security SEC-00018, RATE-017 3M EUR vs RATE-018 6M; rate, tenor), T-00011 (Security SEC-00019, RATE-021 3M GBP vs RATE-006 3M USD; rate, currency), T-00006 (L-00027, RATE-006 vs RATE-004; rate), T-00007 (SEC-00017, RATE-012 vs RATE-006; rate), T-00008 (L-00028, RATE-006 vs RATE-010, hedgeRatesNotActive RATE-010; rate). The other 35 hedges, T-00012 among them, are absent.
- **Sensitivity:** comparing only tenor and currency returns T-00009, T-00010 and T-00011 and misses the three rate-only mismatches, all 3M USD against 3M USD.

## Administrator dependency

- **Parameters:** none
- **Invariant:** one row per (administrator, currency) with at least one dependent contract; `contracts` ≥ `directContracts`; shares are percentages of the total contract amount in that currency (loans in USD).
- **Expected:** 11 rows: LE-007 JPY 100.0; LE-006 GBP 65.9 (192 contracts, 120 direct, 1 derived rate elsewhere); LE-005 EUR 54.9; LE-004 EUR 45.1; LE-001 USD 45.0 (1,052 contracts, 471 direct, amount 128,923,985,207.66, directAmount 70,097,294,562.19, derivedRatesElsewhere 4); LE-008 USD 36.2 (647); LE-003 GBP 34.1; LE-002 GBP 26.1; LE-003 USD 22.8 (365); LE-002 USD 16.6 (501); LE-002 EUR 2.7. USD total 286,497,744,905.93.
- **Sensitivity:** counting direct references only puts LE-001 at 24.5% of USD amounts, below LE-008; the concentration shows only through the derivation tree.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): card description — `SKILL.md` frontmatter `metadata.neo4j-card-description`: product to confirm demand before the card is published (the major IBOR cessations have mostly run their course).
- TODO(review): inferred description — `nodes.Rate.properties.rateType`: values beyond FIBO's labels (`term rate`, `compounded average`, `compounded index`, `credit-sensitive rate`) and their definitions are inferred.
- TODO(review): inferred description — `nodes.Rate.properties.tenor`: the encoding `ON`, `1M`, `3M`, empty for indices and base rates.
- TODO(review): inferred description — `nodes.Rate.properties.status`: three values, and `non-representative` treated as unusable (triggers fallback).
- TODO(review): inferred description — `nodes.Rate.properties.cessationDate`: one field for both the actual and the announced cessation date.
- TODO(review): inferred description — `relationships.fallsBackTo`: FIBO has no fallback concept; the model of a provision as a chain of rate-to-rate steps, selected by the contract's `fallbackProvision`, is the builder's.
- TODO(review): inferred description — `relationships.fallsBackTo.properties.spreadAdjustment`: basis points, stated against the rate the provision was written for.
- TODO(review): inferred description — `relationships.fallsBackTo.properties.fallbackProvision` and `relationships.fallsBackTo.properties.fallbackOrder`.
- TODO(review): inferred description — `relationships.legReferencesRate.properties.fallbackProvision`, `relationships.loanReferencesRate.properties.fallbackProvision`, `relationships.securityReferencesRate.properties.fallbackProvision`: empty means the contract has no fallback language.
- TODO(review): inferred description — `relationships.derivedFrom`: meaning (calculated from) and the claim that chains contain no cycles.
- TODO(review): inferred description — `relationships.hedgesLoan`, `relationships.hedgesSecurity`: a trade hedges at most one item; portfolio and macro hedges are not modelled.
- TODO(review): inferred description — `relationships.administeredBy`: exactly one administrator per rate.
- TODO(review): inferred description — `relationships.loanReferencesRate`, `relationships.securityReferencesRate`: referenced to FIBO's floating interest rate class rather than a property; FIBO has no property linking a debt instrument to its benchmark.
- The "working" test is `status = 'active'`. A contract whose provision names a rate with an announced cessation date counts as covered until the status changes; a reviewer may want announced cessations flagged too.
- Administrator dependency counts dependence through `DERIVED_FROM` only, not through fallback rates; and Loan amounts are counted as USD because the reused Loan description states US dollars.
