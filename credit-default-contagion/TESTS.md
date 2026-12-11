# Credit Risk: Guarantees, Ratings and Default Contagion — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all nine CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand. `ratings.csv` and `credit_events.csv` leave one endpoint column empty on every row (a rating rates a security or an entity, an event affects a security or an entity), so each row creates exactly one `RATES` or `AFFECTS` relationship.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed; every figure below was derived from the CSVs by the generator's companion script and matches a Relate run.
5. `SHOW CONSTRAINTS` should list the six node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Security.name`, `Security.securityType`, `Fund.name`, `Guarantee.guaranteeType`, `Rating.ratingValue`, `Rating.investmentGrade`, `CreditEvent.eventType`, `CreditEvent.eventDate` and `HOLDS.weightPct`; note whether Import creates existence constraints for them.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `LegalEntity` | 200: 3 rating agencies, 5 bank holding companies and their 5 banks, 3 bond insurers, 13 municipal issuers, 3 joint ventures and 168 members of corporate groups. 192 carry an LEI; 121 report a direct parent, at most three levels deep |
| `Security` | 600: 494 corporate bonds, 63 municipal bonds, 43 common shares; 481 USD, 96 EUR, 23 GBP |
| `Guarantee` | 150: 103 guaranty, 24 letter of credit guaranty, 18 insurance-backed guaranty, 5 joint guaranty; 6 at priority 2, 9 covering less than 100% |
| `Rating` | 1,554: 1,301 instrument ratings of 556 securities and 253 issuer ratings of 113 entities; 1,007 investment grade; watch status 1,426 none, 93 credit watch downgrade, 35 credit watch upgrade |
| `CreditEvent` | 40, dated 2023-02-01 to 2026-10-15: 15 downgrade, 8 filing for bankruptcy, 7 failure to pay principal, 4 distressed ratings downgrade, 2 failure to pay interest, 1 each of bankruptcy, moratorium, obligation acceleration and write-down |
| `Fund` | 10, all reporting in USD at 2026-11-30 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `ISSUED_BY` | 600 | `securities.csv` |
| `DIRECTLY_CONSOLIDATED_BY` | 121 | `entity_parents.csv` |
| `GUARANTEED_BY` | 155 (each joint guaranty has two guarantors) | `guarantors.csv` |
| `COVERS` | 150, onto 144 securities | `guarantees.csv` |
| `RATES` (`Rating` → `Security`) | 1,301 | `ratings.csv` |
| `RATES` (`Rating` → `LegalEntity`) | 253 | `ratings.csv` |
| `ASSIGNED_BY` | 1,554: Priross Ratings Ltd 622, Hialvow Credit Rating Agency S.A. 490, Dothence Credit Assessment Inc. 442 | `ratings.csv` |
| `AFFECTS` (`CreditEvent` → `LegalEntity`) | 25 | `credit_events.csv` |
| `AFFECTS` (`CreditEvent` → `Security`) | 15 | `credit_events.csv` |
| `HOLDS` | 2,528 | `holdings.csv` |

No relationship CSV repeats an endpoint pair, so every row becomes one relationship. Holdings per fund: FND-01 272, FND-02 400, FND-03 163, FND-04 63, FND-05 360, FND-06 300, FND-07 36, FND-08 330, FND-09 274, FND-10 330; each fund's weights sum to between 93.7 and 98.6.

### How the data was generated

A seeded, deterministic script (`generate.py`, kept outside the package with `build_ontology.py` and `expectations.py`, which derives the figures below from the CSVs; seed `20261211`) builds the entities and their groups, then securities, guarantees, ratings, credit events and fund holdings. All names are coined. LEIs are synthetic, with valid ISO 7064 MOD 97-10 check digits; every entity that reports a parent, and every parent, has one. Entity, security and guarantee identifiers are assigned after a shuffle, so they carry no signal.

**Background**

- **Corporate groups.** Parents with up to five subsidiaries and a few second-level subsidiaries (45 entities in all, banks included, have at least one consolidated subsidiary; 79 report no parent). Financing subsidiaries (Finance B.V., Capital LLC, Funding plc) issue senior notes, most of them guaranteed downstream by the group's top parent or their direct parent; some operating-subsidiary bonds are guaranteed the same way. Parents are rated from AA to CCC, about 60% investment grade.
- **Banks and insurers.** Five bank groups write 18 letters of credit on municipal bonds (some at 50% coverage), 2 second-priority letters behind insurer wraps, and 4 partial second-priority letters behind parent guarantees on finance-subsidiary bonds. Two investment-grade bond insurers write 14 wraps on municipal bonds.
- **Joint ventures.** Three joint ventures, each with its bonds jointly guaranteed by two investment-grade background parents.
- **Ratings.** Three agencies: two on a letter scale (AAA to D), one on an alphanumeric scale (Aaa to C). Each rates a security or entity with its own probability; background agencies differ by up to one notch but never across the investment-grade line. About 10% of background instrument ratings are on watch. Background guarantors are never on credit watch downgrade, and a background bond guaranteed by a guarantor below investment grade is rated below investment grade too, so neither produces a stray weakened-guarantor finding.
- **Credit events.** 36 background events on high-yield and distressed issuers: entity downgrades and distressed ratings downgrades dated 2023 to 2026, payment, restructuring and write-down events dated 2023 to April 2026, and moratoriums and bankruptcy filings dated 2023 to 2025. So the window from 2026-06-01 holds only downgrades in the background.
- **Funds.** Ten funds with universes by type: an investment-grade corporate bond ETF and a short-duration bond ETF (investment-grade corporate bonds), three credit funds (all bonds), a high-yield fund (sub-investment-grade corporate bonds), a municipal fund, an equity income fund (shares) and two pension funds (everything). Securities of seeded issuers are held only where seeded below, so seeded exposures are exact.

**Seeded signals**

- **S1 — Default blast radius.** Lirvent Holdings plc (LE-0147) > Senayne Group AG (LE-0055) > Senayne Finance B.V. (LE-0109) > Senayne Networks Inc. (LE-0189); Senayne Group AG > Senayne Energy GmbH (LE-0022). Senayne Group AG guarantees one bond each of Senayne Finance B.V. (SEC-0317, GTY-0082), Senayne Energy GmbH (SEC-0314, GTY-0048) and Senayne Ziaskoss Infrastructure S.A. (LE-0126, SEC-0576, GTY-0093), which reports no parent: the guarantee is its only link to the group. Near misses: Bamayne Chemicals S.A. (LE-0149) is Senayne Group AG's sister under Lirvent Holdings plc, and its bond SEC-0022 is guaranteed by Lirvent Holdings plc (GTY-0065), not by Senayne Group AG; Senayne Ziaskoss Infrastructure S.A.'s second bond is not guaranteed. Holdings: SEC-0434 by FND-02 and FND-05, SEC-0596 by FND-10, the Senayne Group AG ordinary shares (SEC-0474) by FND-05 and FND-07, SEC-0317 by FND-03 and FND-06, SEC-0496 by FND-02, SEC-0314 by FND-03, SEC-0221 by FND-08, SEC-0576 by FND-03 and FND-06, SEC-0375 by FND-02, SEC-0022 by FND-01 and FND-02, SEC-0171 (Lirvent Holdings plc) by FND-05.
- **S2 — Circular guarantees.** Stulvane Corp. (LE-0023) guarantees Hilvell Holdings Inc. 2.631% Sr Notes 2044 (SEC-0380); Hilvell Holdings Inc. (LE-0120) guarantees Houlvere S.A. 2.987% Sr Notes 2033 (SEC-0527); Houlvere S.A. (LE-0083) guarantees Stulvane Corp. 3.865% Sr Notes 2041 (SEC-0514). All three are rated below investment grade (BB or BB-, Ba2 or Ba3) and belong to no corporate group. Near miss: Neirvere Group AG (LE-0127) guarantees a Vaervayne K.K. bond and Vaervayne K.K. (LE-0195) a Diross K.K. bond, but Diross K.K. (LE-0176) guarantees nothing, so the chain does not close. The generator asserts that the guarantor-to-obligor graph has exactly this one cycle of two to five entities.
- **S3 — Connected counterparties.** Quendell Holdings plc (LE-0066) with Quendell Retail Ltd (LE-0158), Quendell Energy GmbH (LE-0157) and Quendell Services B.V. (LE-0058); Proundane Group AG (LE-0074) with Proundane Infrastructure S.A. (LE-0125) and Proundane Networks Inc. (LE-0012). The two groups share no parent: Quendell Holdings plc's guaranty of Proundane Infrastructure S.A. 6.658% Sr Notes 2035 (SEC-0346, GTY-0078) is their only link. Near miss: Bounence S.A. (LE-0006) and Bounence Chemicals S.A. (LE-0143) touch the Quendell group only through bond insurer Niasketh Assurance Corp. (LE-0173), which wraps a Quendell Energy GmbH bond (GTY-0062) and a Bounence S.A. bond (GTY-0089).
- **S4 — Weakened guarantors.** Relund K.K. (LE-0003) is rated BBB by Hialvow Credit Rating Agency S.A. and BBB on credit watch downgrade by Priross Ratings Ltd (dated 2026-11-12). It guarantees four senior bonds of its unrated subsidiaries Relund Finance B.V. (LE-0114) and Relund Manufacturing LLC (LE-0072) — SEC-0107, SEC-0550, SEC-0039, SEC-0096 — each rated BBB/Baa2 on the strength of the guarantee. Goskent Guaranty Insurance Co. (LE-0026), a bond insurer rated BB+ by two agencies and Ba1 by the third after a downgrade event on 2026-03-09, wraps two bonds of the unrated Pomane Hospital District (LE-0111, no LEI), SEC-0198 and SEC-0243, still rated A by Priross Ratings Ltd from 2025-06-18. Near misses: Relund K.K.'s 50% guaranty of Relund Manufacturing LLC 5.545% Sub Notes 2045 (SEC-0094, GTY-0055), rated BB-, which is below investment grade already; Kerell K.K. (LE-0200), on credit watch upgrade at Hialvow, guaranteeing two investment-grade Kerell Networks Inc. bonds (SEC-0099, SEC-0533).
- **S5 — Credit events.** Griastane SE (LE-0180) files for bankruptcy on 2026-09-14 and is declared bankrupt on 2026-10-02; it guarantees all three bonds of its subsidiaries Griastane Retail Ltd (LE-0077) and Griastane Energy GmbH (LE-0135). Nidova Corp. (LE-0009) fails to pay interest on one of its bonds on 2026-08-17. Holdings: FND-03 holds a Griastane SE bond, a Griastane Retail Ltd bond and a Nidova Corp. bond; FND-06 a Griastane SE bond and a Nidova Corp. bond; FND-08 a Griastane Retail Ltd bond; FND-02 the Griastane Energy GmbH bond.
- **S6 — Split ratings.** Six unguaranteed senior bonds of background issuers rated BBB- or Baa3 by one agency and BB+ or Ba1 by another (a third, where present, on either side): SEC-0338, SEC-0036, SEC-0342, SEC-0273, SEC-0187, SEC-0568. The generator asserts no other security is split. Near misses: SEC-0476 and SEC-0335 rated at the bottom of investment grade by two agencies, SEC-0410 and SEC-0258 at the top of speculative grade by two.

## Entity credit profile

- **Parameters:** `$entityId = 'LE-0003'`
- **Invariant:** exactly one row; issuerRatings lists one entry per agency that rates the entity and marks any watch; guaranteesGiven counts `GUARANTEED_BY` relationships to the entity, and obligorsGuaranteed names the issuers of the securities those guarantees cover; creditEvents lists entity events and events on securities the entity issued.
- **Expected:** 1 row — Relund K.K., lei `517300X4EAA88S2PZV85`, directParent and ultimateParent null, issuerRatings `["Hialvow Credit Rating Agency S.A.: BBB", "Priross Ratings Ltd: BBB (credit watch downgrade)"]`, securitiesIssued 3, ownIssuesGuaranteed 0, guaranteesGiven 5, obligorsGuaranteed `["Relund Finance B.V.", "Relund Manufacturing LLC"]`, creditEvents empty.
- **Sensitivity:** `$entityId = 'LE-0180'` (Griastane SE) gives issuerRatings C, D and D, securitiesIssued 4, guaranteesGiven 3 and creditEvents `["filing for bankruptcy 2026-09-14", "bankruptcy 2026-10-02"]`. `$entityId = 'LE-0109'` (Senayne Finance B.V.) gives directParent Senayne Group AG, ultimateParent Lirvent Holdings plc, no ratings, securitiesIssued 3, ownIssuesGuaranteed 1. `$entityId = 'LE-0049'` (Priross Ratings Ltd, an agency) returns one row of zeros and empty lists: an agency's ratings are what it assigns, not what it carries.

## Split ratings

- **Parameters:** none
- **Invariant:** returns the six S6 bonds and no other security; never the four near misses SEC-0476, SEC-0335, SEC-0410, SEC-0258; every row has at least one entry in both investmentGradeAt and speculativeGradeAt.
- **Expected:** 6 rows, largest holding first — SEC-0338 Braelvoss Group AG 3.979% Sr Notes 2037 (Priross Ratings Ltd: BBB- / Dothence Credit Assessment Inc.: Ba1), 6 funds, 164,400,000.00; SEC-0036 Prathund Corp. 7.631% Sr Notes 2030 (Hialvow: BBB- / Dothence: Ba1, Priross: BB+), 7, 106,930,000.00; SEC-0342 Gronence Funding plc 7.546% Sr Notes 2033 (Dothence: Baa3 / Priross: BB+), 7, 85,970,000.00; SEC-0273 Peimane Holdings Inc. 4.757% Sr Notes 2042 (Dothence: Baa3, Hialvow: BBB- / Priross: BB+), 5, 73,220,000.00; SEC-0187 Diavell S.A. 2.081% Sr Notes 2029 (Priross: BBB- / Dothence: Ba1), 5, 69,600,000.00; SEC-0568 Prathund Funding plc 4.952% Sr Notes 2031 (Hialvow: BBB- / Dothence: Ba1), 5, 67,510,000.00. All senior unsecured.
- **Sensitivity:** no parameters. 56 securities rated by two or more agencies sit at BBB-/Baa3 throughout or at BB+/Ba1 throughout, and none is returned; comparing `ratingValue` text instead of `investmentGrade` would misread the alphanumeric scale.

## Rating relies on a weakened guarantor

- **Parameters:** none
- **Invariant:** returns the four S4 Relund bonds guaranteed by Relund K.K. and the two Pomane Hospital District bonds wrapped by Goskent Guaranty Insurance Co., and nothing else; never SEC-0094 (rated below investment grade) and never the Kerell Networks Inc. bonds (guarantor on credit watch upgrade); every row's issuerRatings is empty.
- **Expected:** 6 rows, largest holding first — SEC-0039 Relund Manufacturing LLC 3.139% Sr Notes 2035, 33,040,000.00; SEC-0107 Relund Finance B.V. 5.106% Sr Notes 2030, 28,140,000.00; SEC-0243 Pomane Hospital District 5.38% Revenue Bonds 2038, 13,860,000.00; SEC-0198 Pomane Hospital District 4.14% General Obligation Bonds 2036, 11,760,000.00; SEC-0096 Relund Manufacturing LLC 6.959% Sr Notes 2045, 7,150,000.00; SEC-0550 Relund Finance B.V. 6.421% Sr Notes 2033, 6,760,000.00. Each is held by one fund. The Relund rows show guaranteeType `guaranty`, coveragePct 100.0, guarantorRatings `["Hialvow Credit Rating Agency S.A.: BBB", "Priross Ratings Ltd: BBB (credit watch downgrade)"]`; the Pomane rows show `insurance-backed guaranty`, 100.0, `["Dothence Credit Assessment Inc.: Ba1", "Hialvow Credit Rating Agency S.A.: BB+", "Priross Ratings Ltd: BB+"]` and investmentGradeRatings `["Priross Ratings Ltd: A"]`.
- **Sensitivity:** no parameters. Treating credit watch upgrade as a weakening too would add 9 investment-grade securities, including the two Kerell Networks Inc. bonds, which is why only a downgrade watch counts.

## Funds exposed to recent credit events

- **Parameters:** `$since = '2026-06-01'`, `$eventTypes = ['bankruptcy', 'filing for bankruptcy', 'moratorium', 'failure to pay', 'failure to pay interest', 'failure to pay principal', 'obligation default', 'obligation acceleration', 'repudiation']`
- **Invariant:** the obligors are exactly Griastane SE and Nidova Corp. (S5); every Griastane Retail Ltd and Griastane Energy GmbH bond is counted against Griastane SE through its guarantee (viaGuaranteeOnly); no background downgrade appears.
- **Expected:** 6 rows — FND-03 Griastane SE, 2 securities (1 via guarantee only), 3.11%, 65,310,000.00; FND-03 Nidova Corp., 1, 1.07%, 22,470,000.00; FND-02 Griastane SE, 1 (via guarantee), 0.14%, 9,100,000.00; FND-08 Griastane SE, 1 (via guarantee), 0.41%, 4,920,000.00; FND-06 Griastane SE, 1, 0.46%, 4,140,000.00; FND-06 Nidova Corp., 1, 0.31%, 2,790,000.00. Griastane SE rows list `["filing for bankruptcy 2026-09-14", "bankruptcy 2026-10-02"]`, Nidova Corp. rows `["failure to pay interest 2026-08-17"]`.
- **Sensitivity:** adding `'obligation restructuring'`, `'downgrade'` and `'distressed ratings downgrade'` returns 30 rows for 6 obligors: four background issuers with a downgrade or distressed ratings downgrade between 2026-07-05 and 2026-10-15 join. `$since = '2026-01-01'` with the default types returns 25 rows for 5 obligors, adding three background issuers that failed to pay principal in January and February 2026.

## Default blast radius

- **Parameters:** `$entityId = 'LE-0055'`
- **Invariant:** every row's via is Senayne Group AG or an entity consolidated beneath it; the guaranteed-by-group rows are exactly the three S1 guarantees, including SEC-0576 of Senayne Ziaskoss Infrastructure S.A., outside the group; nothing issued by Lirvent Holdings plc or Bamayne Chemicals S.A. appears, and SEC-0022 never appears; each p starts at Senayne Group AG.
- **Expected:** 13 rows for 11 securities. Issued in group (10): Senayne Group AG at levelsBelow 0 — SEC-0153 (held by none), SEC-0434 (FND-02, FND-05; 65,710,000.00), SEC-0474 ordinary shares (FND-05, FND-07; 39,390,000.00), SEC-0596 (FND-10; 9,240,000.00); level 1 — SEC-0047 Senayne Finance B.V. (none), SEC-0221 Senayne Energy GmbH (FND-08; 1,800,000.00), SEC-0314 Senayne Energy GmbH (FND-03; 17,850,000.00), SEC-0317 Senayne Finance B.V. (FND-03, FND-06; 27,930,000.00), SEC-0496 Senayne Finance B.V. (FND-02; 4,550,000.00); level 2 — SEC-0375 Senayne Networks Inc. 4.258% Sr Secured Notes 2045 (FND-02; 13,000,000.00). Guaranteed by group (3), via Senayne Group AG at level 0: SEC-0314, SEC-0317, SEC-0576 Senayne Ziaskoss Infrastructure S.A. 3.505% Sr Notes 2031 (FND-03, FND-06; 31,860,000.00).
- **Sensitivity:** `$entityId = 'LE-0147'` (Lirvent Holdings plc) returns 19 rows for 16 securities: the 13 above one level deeper, plus Lirvent's own and Bamayne Chemicals S.A.'s securities and SEC-0022 through Lirvent's guarantee. `$entityId = 'LE-0149'` (Bamayne Chemicals S.A.) returns 2 rows, its own bonds: a sister's default does not reach Senayne. `$entityId = 'LE-0109'` (Senayne Finance B.V.) returns 4 rows: its 3 bonds and Senayne Networks Inc.'s. `$entityId = 'LE-0180'` (Griastane SE) returns 10 rows for 7 securities. Lowering the bound from `{0,4}` to `{0,1}` drops SEC-0375, two levels below.

## Funds hit by a default

- **Parameters:** `$entityId = 'LE-0055'`
- **Invariant:** each fund appears once and each security once per fund, even where two routes reach it (SEC-0314, SEC-0317); outsideGroupMarketValue is non-zero only for funds holding SEC-0576.
- **Expected:** 7 rows — FND-03, 3 securities `["SEC-0314", "SEC-0317", "SEC-0576"]`, 3.38%, 70,980,000.00, outside group 28,980,000.00; FND-05, 2 `["SEC-0434", "SEC-0474"]`, 0.50%, 59,000,000.00, 0.0; FND-02, 3 `["SEC-0375", "SEC-0434", "SEC-0496"]`, 0.70%, 45,500,000.00, 0.0; FND-07, 1 `["SEC-0474"]`, 0.55%, 18,150,000.00, 0.0; FND-10, 1 `["SEC-0596"]`, 0.11%, 9,240,000.00, 0.0; FND-06, 2 `["SEC-0317", "SEC-0576"]`, 0.74%, 6,660,000.00, outside group 2,880,000.00; FND-08, 1 `["SEC-0221"]`, 0.15%, 1,800,000.00, 0.0. baseCurrency `USD` throughout.
- **Sensitivity:** `$entityId = 'LE-0147'` returns 8 rows, led by FND-05 (3 securities, 89,680,000.00) and adding FND-01 through SEC-0022; outsideGroupMarketValue stays 28,980,000.00 for FND-03, because Bamayne Chemicals S.A. is inside Lirvent's group. `$entityId = 'LE-0180'` returns 4 rows: FND-03 65,310,000.00, FND-02 9,100,000.00, FND-08 4,920,000.00, FND-06 4,140,000.00.

## Circular guarantees

- **Parameters:** none
- **Invariant:** returns the S2 cycle once, starting from its lowest entityId (LE-0023), and never the S2 near-miss chain; p closes on the entity it starts from.
- **Expected:** 1 row — cycle `["Stulvane Corp.", "Hilvell Holdings Inc.", "Houlvere S.A."]`, entities 3, links `["Stulvane Corp. guarantees Hilvell Holdings Inc. 2.631% Sr Notes 2044 (guaranty, 100.0%)", "Hilvell Holdings Inc. guarantees Houlvere S.A. 2.987% Sr Notes 2033 (guaranty, 100.0%)", "Houlvere S.A. guarantees Stulvane Corp. 3.865% Sr Notes 2041 (guaranty, 100.0%)"]`, p of 9 relationships.
- **Sensitivity:** no parameters. Narrowing the bound to `{2,2}` returns nothing, which is the too-small-bound symptom. Background guarantees all run from a parent down to its own subsidiaries, from banks and insurers to obligors, or from joint-venture partners to the venture, so none closes a loop.

## Connected-counterparty group

- **Parameters:** `$entityId = 'LE-0158'`, `$guaranteeTypes = ['guaranty', 'joint guaranty']`
- **Invariant:** the group is the Quendell group and the Proundane group, joined only by GTY-0078; Niasketh Assurance Corp. and the Bounence entities are not members; every Proundane member has guaranteeLinks 1 and every Quendell member 0; groupExposure is the sum of the memberExposure column.
- **Expected:** 7 rows — Quendell Retail Ltd (anchor, 24,050,000.00); control: Quendell Energy GmbH (26,880,000.00), Quendell Holdings plc (21,580,000.00), Quendell Services B.V. (2,600,000.00); guarantee: Proundane Group AG (44,520,000.00), Proundane Infrastructure S.A. (22,680,000.00), Proundane Networks Inc. (12,220,000.00). groupSize 7, groupExposure 154,530,000.00. The p for Proundane Networks Inc. runs Quendell Retail Ltd → Quendell Holdings plc → guarantee → SEC-0346 → Proundane Infrastructure S.A. → Proundane Group AG → Proundane Networks Inc., 6 relationships.
- **Sensitivity:** adding `'insurance-backed guaranty'` returns 16 rows (groupExposure 2,500,370,000.00): Niasketh Assurance Corp., the Bounence pair, five municipal issuers it wraps and the other bond insurer, Kerross Assurance Corp., through a municipal issuer both wrap. All four types return 28 rows (5,787,640,000.00) as the letter-of-credit banks pull in every municipal issuer they support: the reason the default leaves both out. `['guaranty']` alone returns the same 7 rows. `$entityId = 'LE-0154'` (Pialow Mudane Joint Venture LLC) returns 7 rows, both partner groups through the joint guaranty, and 1 row (the anchor alone) with `['guaranty']`. `$entityId = 'LE-0006'` (Bounence S.A.) returns 2 rows.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Guarantee.properties.guaranteeType`: check the four `one_of` values against the guaranty subclasses in FIBO `FBC/DebtAndEquities/Guaranty.rdf` at the pin and against the user's guarantee data; pass = every guarantee type in scope maps to one value, or the missing FIBO label is added.
- TODO(review): inferred description — `nodes.Guarantee.properties.coveragePct`: confirm a percentage of scheduled principal and interest is how coverage is recorded (FIBO's `hasGuaranteedAmount` is a monetary amount); pass = the definition matches the user's guarantee records, or the property becomes an amount.
- TODO(review): inferred description — `nodes.Guarantee.properties.priorityLevel`: FIBO's priority level is a class; here an integer with 1 called first. Pass = a domain owner agrees 1-first ranking within one security is the convention.
- TODO(review): inferred description — `nodes.Guarantee.aliases`: confirm "Credit enhancement" is acceptable as an alias (it is broader than a guarantee); pass = kept or removed by a domain owner.
- TODO(review): inferred description — `nodes.Rating.properties.ratingValue`: confirm the scale wording (letter AAA–D, alphanumeric Aaa–C, modifiers); pass = matches the agencies the user subscribes to.
- TODO(review): inferred description — `nodes.Rating.properties.investmentGrade`: confirm the BBB-/Baa3 boundary and that defaulted ratings are false; pass = a credit risk reviewer signs off.
- TODO(review): inferred description — `nodes.Rating.properties.watchStatus`: FIBO's credit watch directions are upgrade and downgrade; `none` is added and outlooks (positive, negative, developing) are not modelled. Pass = a reviewer confirms watch without outlook is enough for the weakened-guarantor screen.
- TODO(review): inferred description — `nodes.Rating.properties.ratingDate`: confirm "last assigned, affirmed or placed on watch" is the date the user's feed carries; pass = matches the feed definition.
- TODO(review): inferred description — `nodes.Rating` description: one node per agency per rated entity or security, current rating only, no history. Pass = acceptable for the snapshot use cases (rating-migration analysis is out of scope).
- TODO(review): inferred description — `nodes.CreditEvent.properties.eventType`: the list and the split between defaults and weaker signals are this package's reading of FIBO's credit-event classes (FIBO's own hard/soft split differs). Pass = a reviewer agrees with the default list in Funds exposed to recent credit events.
- TODO(review): inferred description — `nodes.CreditEvent.properties.eventDate`: "as announced or determined" — confirm which date the user's event source records; pass = one date definition agreed.
- TODO(review): inferred description — `relationships.covers`: no FIBO property links a guaranty to the guaranteed obligation directly; check `Guaranty.rdf` for one before merge; pass = a reference is added if FIBO has one, or none is confirmed.
- TODO(review): inferred description — `relationships.guaranteedBy`: multiplicity (one or more guarantors, two or more for joint guaranty). Pass = consistent with how the user's data records co-guarantors.
- TODO(review): inferred description — `relationships.ratesSecurity`, `relationships.ratesEntity`, `relationships.affectsEntity`, `relationships.affectsSecurity`: their `reference` points to FIBO classes (instrument and organization credit rating, entity- and obligation-specific credit event), not to object properties. Pass = a reviewer accepts class references on relationships, as other FIBO packages do where FIBO has no property.
- TODO(review): inferred description — `relationships.assignedBy`: `reference` is `CreditRatingAgency` although the entry lists the rating's agency under added concepts. Pass = the reference is kept (the agency is a FIBO concept) or removed.
- TODO(review): inferred description — `nodes.LegalEntity.aliases`: "Obligor" and "Counterparty" added to business-entities' aliases. Pass = acceptable for a shared label.
- TODO(review): inferred description — `nodes.LegalEntity`, `nodes.Security`, `nodes.Fund` node descriptions are written for this package; every reused property description is verbatim from business-entities or securities-reference-data. Pass = a reviewer accepts package-specific node descriptions on shared labels.
- `nodes.Security.properties.securityId` is verbatim from securities-reference-data and mentions separate `Identifier` nodes, which this package does not carry. Pass = accepted as the shared definition, or both packages reword it together.
- FIBO `FBC/DebtAndEquities/CreditRatings.rdf` is at maturity Provisional at the pin. Its IRIs are the `reference` of `nodes.Rating`, `nodes.Rating.properties.investmentGrade`, `relationships.ratesSecurity`, `relationships.ratesEntity` and `relationships.assignedBy`. Pass = each IRI still resolves on <https://spec.edmcouncil.org/fibo/ontology/> before merge.
- Connected-counterparty group default `$guaranteeTypes` (corporate and joint guaranties only) reads the Basel large-exposures guarantee criterion (LEX10.16) as excluding bank letters of credit and insurer wraps. Pass = a large-exposures reviewer agrees, or the default changes.
- Rating relies on a weakened guarantor treats a guarantor as weakened when any agency has it on credit watch downgrade or below investment grade, and a rating as resting on the guarantee when the issuer has no investment-grade rating of its own. Pass = a credit risk reviewer agrees with both tests.
- Default blast radius counts every security of every entity consolidated below the defaulter as reached. Pass = a reviewer agrees that is the intended blast radius (some users would count only guaranteed debt).
- Exposure sums across funds (Split ratings, Rating relies on a weakened guarantor, Connected-counterparty group) assume one base currency; every bundled fund reports in USD. Pass = the SKILL.md caveat is judged sufficient.
- `human_description.md` needs a read by a person in credit risk for tone and accuracy.
- Domain reviewer: TODO(review) — no named domain reviewer yet.
