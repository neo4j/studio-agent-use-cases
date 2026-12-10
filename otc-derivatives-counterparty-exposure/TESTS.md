# OTC Derivatives: Counterparty Exposure and Documentation — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all nine CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the six node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Trade.productType`, `Trade.isCleared`, `SwapLeg.legType`, `SwapLeg.payReceive` and `CreditSupportAgreement.marginType`; note whether Import creates existence constraints for them.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Trade` | 3,000: 2,763 bilateral, 232 cleared through the three clearing houses, and 5 flagged as cleared but facing dealers |
| `SwapLeg` | 3,140 (1,436 fixed, 1,704 floating) on the 1,570 interest rate, overnight index and cross-currency swaps |
| `MasterAgreement` | 60 (57 with enforceable netting) |
| `CreditSupportAgreement` | 40 (37 variation margin, 3 initial margin) under 37 agreements; 23 agreements have none |
| `LegalEntity` | 80: the user's 3 booking entities, 3 clearing houses, and counterparties, their group companies and reference entities; 53 entities sit in 15 corporate groups (the user's among them) and 27 stand alone (the clearing houses among them) |
| `Jurisdiction` | 17 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `WITH_COUNTERPARTY` | 3,000 | `trades.csv` |
| `BOOKED_BY` | 3,000 (Brenmoor Bank plc 1,378, Brenmoor Securities Inc. 849, Brenmoor Bank Europe AG 773) | `trades.csv` |
| `GOVERNED_BY` | 2,764 (every trade with a dealer or client except the 4 orphans) | `trades.csv` |
| `REFERENCES_ENTITY` | 358 (the single name credit default swaps) | `trades.csv` |
| `HAS_LEG` | 3,140 | `swap_legs.csv` |
| `HAS_PARTY` | 120 | `agreement_parties.csv` |
| `COVERS` | 4 | `covered_affiliates.csv` |
| `SUPPORTED_BY` | 40 | `credit_support_agreements.csv` |
| `DIRECTLY_CONSOLIDATED_BY` | 38 | `direct_parents.csv` |
| `INCORPORATED_IN` | 80 | `legal_entities.csv` |

No relationship CSV repeats an endpoint pair, so every row becomes one relationship. Products: 1,091 interest rate swaps, 364 forwards, 358 single name and 135 index credit default swaps, 262 overnight index swaps, 252 interest rate options, 217 cross-currency interest rate swaps, 212 equity options, 62 equity forwards, 47 forward rate agreements. Notional currencies are mostly USD, GBP and EUR. Every trade's `valuationDate` is 2026-11-30; trade dates run from 2017 to 2026 and every maturity is after the valuation date. 67 entities carry a credit limit. The deepest group (Corvane) has four levels, so the deepest member is 3 levels below its top parent. Agreements MA-036, MA-055 and MA-058 are the three with netting not enforceable.

### How the data was generated

A seeded, deterministic script (`generate.py`, kept outside the package with `build_ontology.py` and `expectations.py`, which derives the figures below from the CSVs; seed `20261210`) builds the entities and groups, then the agreements, the seeded trades, the background trades and the cleared trades, then sets mark-to-market values so each netting set reaches a designed total, and finally sets credit limits from the resulting exposure. All names are fictional. LEIs are synthetic and carry valid ISO 7064 check digits; each UTI starts with the LEI of the entity that generated it (the user's booking entity, or the clearing house for a cleared trade).

**Background**

- **The user** is the Brenmoor group: Brenmoor Bank plc (GB), Brenmoor Securities Inc. (US-DE) and Brenmoor Bank Europe AG (DE). Dealers often have two master agreements, with two different Brenmoor entities.
- **Counterparties**: dealer banks (Ostrevan, Wyndrake, Kestrelmont, Harrowgate, Valdane, Tsukihara and two standalone banks), insurers, funds and corporates. Dealers trade every product; funds lean to credit default swaps, options and forwards; corporates to swaps, forwards and interest rate options.
- **Collateral**: every dealer, insurer and fund agreement has a variation margin CSA with a zero threshold, except six insurer and fund agreements left uncollateralised; three dealer agreements also have an initial margin CSA. Corporate agreements are uncollateralised except Corvane's six, whose thresholds run from 0 to 5,000,000.
- **Exposure**: each enforceable netting set is shifted to a designed net value (dealers between about -25 and +32 million, others smaller); non-enforceable agreements are given a designed gross positive and net value.
- **Credit limits**: background limits are set so utilisation stays below 0.9, and no limit exceeds that of a group parent above it.
- **Credit default swaps** that the user bought from a background seller never reference an entity in the seller's group.

**Seeded signals**

- **S1 — Group over its limit, members inside theirs.** Corvane Holdings plc (LE-007, group limit 120,000,000) sits above Corvane Finance Ltd and Corvane Industries Inc., which hold six trading subsidiaries two or three levels below the top: Corvane Capital Markets Ltd (24m exposure, own limit 30m), Corvane Treasury B.V. (21m / 25m), Corvane Funding S.A. (19m / 25m), Corvane Energy Trading LLC (LE-015, 26m / 35m, under Corvane Energy LLC, 3 levels down), Corvane Logistics Inc. (22m / 30m) and Corvane Chemicals GmbH (18m / 25m). Group total 130,000,000. Near miss: Corvane Holdings Ltd (LE-018, KY), a near-identical name with no reported parent or subsidiary, 15m against its own 40m limit.
- **S1b — Limit pressure elsewhere.** Kestrelmont International plc (LE-036) is at 52m against its own 50m limit while Kestrelmont Group AG is well inside its group limit. Harrowgate Financial Holdings Inc. (LE-037) is at 95m against a 100m group limit (Harrowgate Bank Inc. 55m, Harrowgate Markets Ltd 40m): a near miss at a threshold of 1.0.
- **S2 — Undocumented trades.** Four trades have no master agreement: T-00005 and T-00006 with Fenwick Hollow Partners LP (which has no agreement at all), T-00007 with Merrowfield Foods plc and T-00008 with Kestrelmont Bank AG (both of which have agreements, but not cited by these trades). Two Pellmar subsidiaries trade under their parent's MA-044 without being covered: T-00009 (Pellmar Retail Ltd, 1 level below Pellmar Group plc) and T-00010 (Pellmar Retail Europe B.V., LE-031, 2 levels below). T-00011 with Harrowgate Bank Inc. is booked by Brenmoor Bank plc under MA-013, which Brenmoor Securities Inc. signed. Near miss: Pellmar Property Ltd (LE-032) is a covered affiliate of MA-044 and its 4 trades must not flag; likewise the covered Aldmoor and Tavistrand affiliates.
- **S3 — Wrong-way protection.** T-00001: the user bought protection on Ostrevan Bank Finance B.V. from Ostrevan Securities Inc. (Ostrevan Securities → Ostrevan Banking Group plc ← Ostrevan Bank plc ← Ostrevan Bank Finance, 3 hops). T-00002: protection on Lindmarck Industrie GmbH bought from Lindmarck Re AG (2 hops through Lindmarck Holding AG). Near misses: T-00003, protection on Ostrevan Bank plc bought from Wyndrake Bank plc (both commercial banks, different groups); T-00004, protection on Ostrevan Bank plc sold to Ostrevan Securities Inc. (same group, but the user is the seller).
- **S4 — Uncollateralised agreements with large exposure.** MA-045 (Aldmoor Energy plc, covering Aldmoor Trading Ltd and Aldmoor Energy Netherlands B.V.) 41,000,000; MA-047 (Sorrenby Motor Credit Inc.) 28,000,000; MA-058 (Montclare Hotels Inc., netting not enforceable) 26,000,000 gross with a net of only 8,000,000. Near misses: MA-051 (Merrowfield Foods plc) at 18,000,000 and MA-048 (Tavistrand Utilities SpA, covering Tavistrand Energia SpA) at 16,000,000 after netting, with 33.2m of positive values before netting.
- **S5 — Clearing flag mismatches.** T-00012 and T-00013 (Ostrevan Bank plc), T-00014 (Wyndrake Capital Markets LLC), T-00015 (Tsukihara Securities Europe Ltd) and T-00016 (Valdane Markets SA) are flagged as cleared, still face the dealer under its master agreement, and carry a UTI generated by the Brenmoor booking entity. All 232 trades facing clearing houses are flagged as cleared and carry the clearing house's LEI in their UTI.

## Trade overview

- **Parameters:** `$tradeId = 'T-00021'`
- **Invariant:** exactly one row for the trade; legs lists every `SwapLeg` of the trade and no other, and a trade's legs run in opposite pay/receive directions; creditSupport lists the margin types of the CSAs under the trade's own agreement.
- **Expected:** 1 row: interest rate swap, assetClass `interest rate`, buySell null, notional 50,000,000 GBP, tradeDate 2018-04-01, maturityDate 2040-03-26, mtmValue 1,642,917.31, valuationDate 2026-11-30, isCleared false, counterparty Ostrevan Bank plc (`commercial bank`), bookingEntity Brenmoor Bank plc, masterAgreement MA-001, nettingEnforceable true, creditSupport `initial margin` and `variation margin` (in any order), referenceEntity null, and 2 legs: T-00021-1 pay fixed 0.5 on 50,000,000 GBP and T-00021-2 receive floating (fixedRate null) on 50,000,000 GBP.
- **Sensitivity:** `$tradeId = 'T-00001'` returns a single name credit default swap, buySell `buy`, referenceEntity Ostrevan Bank Finance B.V., and an empty legs list. `$tradeId = 'T-00010'` returns Pellmar Retail Europe B.V.'s swap under MA-044 with an empty creditSupport list. `$tradeId = 'T-99999'` returns no rows.

## Counterparty exposure by netting set

- **Parameters:** `$entityId = 'LE-034'`
- **Invariant:** one row per netting set of Kestrelmont Bank AG's bilateral trades: one per agreement with enforceable netting, one per trade otherwise or with no agreement; exposure is netMtm floored at zero; no cleared trade and no trade with another Kestrelmont entity is counted.
- **Expected:** 3 rows, creditLimit 125,000,000 on each: MA-009 (nettingEnforceable true, creditSupport `variation margin`, bookedBy Brenmoor Bank plc, 85 trades, netMtm and exposure 18,000,000); MA-010 (true, `variation margin`, Brenmoor Bank Europe AG, 55 trades, 12,000,000); T-00008 (masterAgreement null, creditSupport empty, Brenmoor Bank plc, 1 trade, 1,200,000). Total 31,200,000.
- **Sensitivity:** `$entityId = 'LE-065'` (Fenwick Hollow Partners LP) returns 2 rows, T-00005 at 310,000 and T-00006 with netMtm -180,000 and exposure 0. `$entityId = 'LE-073'` (Montclare Hotels Inc., netting not enforceable) returns 16 rows, one per trade, whose exposures sum to 26,000,000 although their netMtm sums to 8,000,000. `$entityId = 'LE-007'` (Corvane Holdings plc, which does not trade itself) returns no rows.

## Clearing status mismatches

- **Parameters:** none
- **Invariant:** returns exactly the five S5 trades, all with issue `flagged cleared, counterparty is not a clearing house` and utiGeneratedBy a Brenmoor booking entity; no trade facing a clearing house appears, because all of them are flagged as cleared.
- **Expected:** 5 rows, largest absolute mtmValue first: T-00012 (interest rate swap, Ostrevan Bank plc, `commercial bank`, MA-001, Brenmoor Bank plc, 4,250,000); T-00015 (interest rate swap, Tsukihara Securities Europe Ltd, `brokerage firm`, MA-020, Brenmoor Bank plc, 3,400,000); T-00013 (interest rate swap, Ostrevan Bank plc, MA-001, 2,600,000); T-00014 (overnight index swap, Wyndrake Capital Markets LLC, `investment bank`, MA-007, Brenmoor Securities Inc., 1,850,000); T-00016 (index credit default swap, Valdane Markets SA, `investment bank`, MA-016, Brenmoor Bank plc, 950,000). bookingEntity equals utiGeneratedBy on every row.
- **Sensitivity:** these five trades leave 6,850,000 of positive value with Ostrevan Bank plc, and smaller amounts with the other three dealers, out of every exposure query; flipping their `isCleared` to false would raise those dealers' netting-set exposures by the same amounts.

## Undocumented trades

- **Parameters:** none
- **Invariant:** returns the seven S2 trades and nothing else; never a trade of Pellmar Property Ltd or of the Aldmoor and Tavistrand covered affiliates, never a trade facing a clearing house, and never one of the S5 trades (each is governed by an agreement both its parties signed).
- **Expected:** 7 rows in issue order: `booking entity not a party` — T-00011 (interest rate swap, Harrowgate Bank Inc., booked by Brenmoor Bank plc, MA-013, agreementParties Harrowgate Bank Inc. and Brenmoor Securities Inc.); `counterparty not a party or covered affiliate` — T-00009 (forward, Pellmar Retail Ltd) and T-00010 (interest rate swap, Pellmar Retail Europe B.V.), both booked by Brenmoor Bank plc under MA-044, agreementParties Pellmar Group plc and Brenmoor Bank plc, coveredAffiliates Pellmar Property Ltd; `no master agreement` — T-00005 (forward) and T-00006 (equity option) with Fenwick Hollow Partners LP booked by Brenmoor Securities Inc., T-00007 (interest rate swap) with Merrowfield Foods plc and T-00008 (forward) with Kestrelmont Bank AG, both booked by Brenmoor Bank plc; agreementParties and coveredAffiliates empty on these four.
- **Sensitivity:** replacing `HAS_PARTY|COVERS` with `HAS_PARTY` in the third test adds the 30 covered-affiliate trades (Pellmar Property Ltd 4, Aldmoor Trading Ltd 9, Aldmoor Energy Netherlands B.V. 9, Tavistrand Energia SpA 8) as false positives, which is the point of `COVERS`. Removing the clearing-house filter adds all 232 trades facing clearing houses as 'no master agreement', which is why the filter is there.

## Uncollateralised agreements

- **Parameters:** `$minExposure = 20000000`
- **Invariant:** returns only agreements with no `SUPPORTED_BY`, each at or above the threshold; the three S4 agreements, never the Tavistrand or Merrowfield near misses; on an agreement with netting not enforceable, exposure equals grossPositiveMtm.
- **Expected:** 3 rows: MA-045 (nettingEnforceable true, parties Aldmoor Energy plc and Brenmoor Bank plc, counterparties Aldmoor Energy plc, Aldmoor Trading Ltd and Aldmoor Energy Netherlands B.V., 36 trades, exposure 41,000,000, grossPositiveMtm 64,094,476.97); MA-047 (true, Sorrenby Motor Credit Inc. and Brenmoor Securities Inc., 24 trades, 28,000,000, 45,048,958.83); MA-058 (false, Montclare Hotels Inc. and Brenmoor Securities Inc., 16 trades, 26,000,000, 26,000,000).
- **Sensitivity:** `$minExposure = 10000000` returns 7 rows, adding MA-051 (Merrowfield Foods plc, 18,000,000), MA-048 (Tavistrand Utilities SpA with covered Tavistrand Energia SpA, 16,000,000 after netting against 33,212,369.24 gross), MA-055 (Haverleigh Retail Inc., netting not enforceable, 12,000,000) and MA-028 (Cantwell Life Insurance Company, 10,792,599.43). If MA-048's netting were not enforceable it would rise above 20,000,000.

## Credit limit breaches

- **Parameters:** `$minUtilisation = 1.0`
- **Invariant:** each row's exposure is the sum of the netting-set exposures of the entity and every entity below it with bilateral trades; Corvane Holdings plc appears although none of its six trading subsidiaries is at its own limit; Corvane Holdings Ltd never appears.
- **Expected:** 2 rows: LE-007 Corvane Holdings plc (isTopParent true, creditLimit 120,000,000, exposure 130,000,000, utilisation 1.083, tradingEntities 6); LE-036 Kestrelmont International plc (false, 50,000,000, 52,000,000, 1.04, 1).
- **Sensitivity:** `$minUtilisation = 0.9` adds LE-037 Harrowgate Financial Holdings Inc. (true, 100,000,000, 95,000,000, 0.95, 2). `$minUtilisation = 0.8` further adds Corvane Treasury B.V. (0.84) and Corvane Capital Markets Ltd (0.8). Reducing the walk bound from `*0..6` to `*0..1` drops Corvane Holdings plc, whose trading subsidiaries are two and three levels down.

## Group exposure for a counterparty

- **Parameters:** `$entityId = 'LE-015'`
- **Invariant:** every row has topParent Corvane Holdings plc and the same groupExposure, equal to the sum of memberExposure over the rows; every member is reached by walking `DIRECTLY_CONSOLIDATED_BY` from it to the top parent; no member's memberExposure exceeds its memberLimit; Corvane Holdings Ltd is not a member.
- **Expected:** 6 rows, groupLimit 120,000,000, groupExposure 130,000,000, groupUtilisation 1.083, largest member first: Corvane Energy Trading LLC (3 levels, limit 35,000,000, 26,000,000, chain Corvane Energy Trading LLC → Corvane Energy LLC → Corvane Industries Inc. → Corvane Holdings plc); Corvane Capital Markets Ltd (2, 30,000,000, 24,000,000, via Corvane Finance Ltd); Corvane Logistics Inc. (2, 30,000,000, 22,000,000, via Corvane Industries Inc.); Corvane Treasury B.V. (3, 25,000,000, 21,000,000, via Corvane Treasury Services Ltd and Corvane Finance Ltd); Corvane Funding S.A. (3, 25,000,000, 19,000,000, same route); Corvane Chemicals GmbH (2, 25,000,000, 18,000,000, via Corvane Industries Inc.). Each row's p has levelsBelowTop relationships.
- **Sensitivity:** any other Corvane `entityId` (LE-007 to LE-017) returns the same 6 rows. `$entityId = 'LE-018'` (Corvane Holdings Ltd, the near-identical name) returns 1 row: itself as its own top parent, levelsBelowTop 0, 15,000,000 against 40,000,000. `$entityId = 'LE-038'` (Harrowgate Bank Inc.) returns 2 rows under Harrowgate Financial Holdings Inc., group 95,000,000 against 100,000,000: Harrowgate Bank Inc. 55,000,000 and Harrowgate Markets Ltd 40,000,000, each 1 level down.

## Agreements in a counterparty's group

- **Parameters:** `$entityId = 'LE-031'`
- **Invariant:** every row's agreement is signed by the entity or by an entity on its walk up `DIRECTLY_CONSOLIDATED_BY`; ourParty is the other signatory; coversEntity is true only when the entity signed the agreement or is a covered affiliate of it.
- **Expected:** 1 row: entity Pellmar Retail Europe B.V., MA-044, signedBy Pellmar Group plc, levelsUp 2, ourParty Brenmoor Bank plc, coversEntity false, entityTrades 1, nettingEnforceable true, creditSupport empty; p runs Pellmar Retail Europe B.V. → Pellmar Retail Ltd → Pellmar Group plc ← MA-044.
- **Sensitivity:** `$entityId = 'LE-032'` (Pellmar Property Ltd, the covered near miss) returns MA-044 at levelsUp 1 with coversEntity true and entityTrades 4. `$entityId = 'LE-036'` (Kestrelmont International plc) returns 3 rows: its own MA-012 (levelsUp 0, coversEntity true, 140 trades, variation and initial margin), then MA-009 and MA-010 signed by Kestrelmont Bank AG (levelsUp 1, coversEntity false, 0 trades). `$entityId = 'LE-065'` (Fenwick Hollow Partners LP, no parent and no agreement) returns no rows.

## Wrong-way credit protection

- **Parameters:** none
- **Invariant:** returns exactly the two S3 trades; every row is a bought single name credit default swap whose seller and reference entity share a top parent along `DIRECTLY_CONSOLIDATED_BY`; never T-00003 (different groups, same sector) or T-00004 (protection sold, not bought).
- **Expected:** 2 rows, fewest hops first: T-00002 (15,000,000 EUR, mtmValue -310,641.38, protectionSeller Lindmarck Re AG, referenceEntity Lindmarck Industrie GmbH, commonParent Lindmarck Holding AG, hops 2, chain Lindmarck Re AG → Lindmarck Holding AG ← Lindmarck Industrie GmbH); T-00001 (25,000,000 USD, -488,528.80, Ostrevan Securities Inc., Ostrevan Bank Finance B.V., Ostrevan Banking Group plc, hops 3, chain Ostrevan Securities Inc. → Ostrevan Banking Group plc ← Ostrevan Bank plc ← Ostrevan Bank Finance B.V.).
- **Sensitivity:** removing `WHERE t.buySell = 'buy'` adds T-00004 (Ostrevan Securities Inc. on Ostrevan Bank plc, 2 hops), which is the user selling protection and not wrong-way for the user. Matching seller and reference entity on `entityType` instead of the group walk would return 29 bought trades in the same sector, T-00003 among them, and miss both seeded trades (an investment bank selling protection on a finance company, and an insurer on an industrial company, each in its own group).

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Trade.properties.mtmValue`: sign convention (positive means the counterparty owes the user), one reporting currency (US dollars), and use as replacement cost without collateral.
- TODO(review): inferred description — `nodes.Trade.properties.buySell`: `buy` means bought option, bought credit protection or agreed to buy forward; empty for swaps other than credit default swaps.
- TODO(review): inferred description — `nodes.Trade.properties.isCleared`: a cleared trade is expected to face a clearing house and to carry no bilateral exposure.
- TODO(review): inferred description — `nodes.Trade.properties.uti`: the pattern assumes an LEI prefix followed by up to 32 alphanumeric characters (CPMI-IOSCO UTI); legacy USIs with a CFTC namespace prefix do not match it.
- TODO(review): inferred description — `nodes.LegalEntity.properties.creditLimit`: one limit field covering the entity and everything it consolidates; many institutions keep separate entity and group limits, often per product or tenor.
- TODO(review): inferred description — `nodes.LegalEntity.properties.entityType`: FIBO functional-entity labels plus the added catch-all `non-financial company`, which is not a FIBO label.
- TODO(review): inferred description — `nodes.MasterAgreement.properties.isNettingEnforceable`: a single flag per agreement summarising the netting opinion for the counterparty's jurisdiction.
- TODO(review): inferred description — `nodes.CreditSupportAgreement.properties.thresholdAmount`: for an initial margin CSA the figure is read as the initial margin threshold; confirm the wording covers both margin types.
- TODO(review): inferred description — `nodes.CreditSupportAgreement.properties.marginType`: two values only; a CSA covering both variation and initial margin would need two nodes.
- TODO(review): inferred description — `relationships.covers`: covered affiliates modelled as a relationship from the agreement; real agreements extend coverage through amendments or multi-entity schedules.
- TODO(review): inferred description — `relationships.governedBy` and `relationships.referencesEntity`: no FIBO property was found for either; descriptions are inferred.
- Exposure in these queries treats each (agreement, counterparty) pair as one netting set when netting is enforceable, so a covered affiliate forms its own netting set under its parent's agreement; some agreements net across the parties they cover. Confirm the convention with the credit risk team.
- The wrong-way query matches on a shared top parent; a reviewer may prefer the lowest common parent, which gives shorter routes but the same rows.
