# Structured Finance: Pool and Tranche Look-through — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all ten CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the seven node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Deal.name`, `Deal.dealType`, `Pool.poolType`, `Security.name`, `Security.securityType`, `Loan.principalAmount`, `Loan.currentBalance`, `Loan.status`, `Fund.name`, `TRANCHE_OF.priority`, `CONTAINS.inclusionDate` and `HOLDS.weightPct`; note whether Import creates existence constraints for them.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Deal` | 12 (7 RMBS, 1 auto ABS, 1 CLO, 2 ABS CDOs, 1 CDO squared) |
| `Pool` | 25 (18 mortgage pools, 2 auto debt pools, 2 loan pools, 1 cash ABS pool, 1 MBS pool, 1 CDO pool) |
| `Security` | 60 tranches, 4 to 7 per deal |
| `Loan` | 3,000 (2,450 mortgage loans, 400 auto loans, 150 corporate loans) |
| `Property` | 2,450, one per mortgage loan, in 21 states |
| `LegalEntity` | 17 (6 originators, 2 CLO arrangers, 4 servicers, 2 trustees, 3 collateral managers) |
| `Fund` | 15 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `TRANCHE_OF` | 60 | `securities.csv` |
| `BACKED_BY` | 25 | `pools.csv` |
| `CONTAINS` (`Pool` → `Loan`) | 3,004 (2,957 live, 47 with a removal date) | `pool_loans.csv` |
| `CONTAINS` (`Pool` → `Security`) | 10 (9 live, 1 sold) | `pool_securities.csv` |
| `SECURED_BY` | 2,450 | `loans.csv` |
| `SERVICED_BY` | 3,000 | `loans.csv` |
| `ORIGINATED_BY` | 3,000 | `loans.csv` |
| `HOLDS` | 38 | `holdings.csv` |
| `MANAGED_BY` | 4 (the CLO and the three CDOs) | `deals.csv` |
| `TRUSTEE_OF` | 12 | `deals.csv` |

No relationship CSV repeats an endpoint pair, so every row becomes one relationship. Loan statuses: 2,761 current, 151 delinquent, 43 in default, 45 paid in full. Every loan's snapshot (`balanceAsOfDate`) and every fund's holdings date (`reportingDate`) is 2026-09-30. All tranches and funds are in USD. The three CDO pools hold tranches only; every other pool holds loans only.

### How the data was generated

A seeded, deterministic script (`generate.py`, kept outside the package with `build_ontology.py` and `expectations.py`, which derives the figures below from the CSVs; seed `20261210`) builds the deals, then their pools and loans, then the CDO layers and fund holdings. All names are fictional. LEIs are synthetic, start `Z9` and carry valid ISO 7064 check digits.

**Background**

- **Seven RMBS deals** (2020 to 2023 closings), each with one to three mortgage pools of about 125 to 160 loans. Each pool draws its properties from three to five states; the 19 background states exclude AZ and NV. About 70% of a deal's loans come from its sponsoring originator, the rest from the other mortgage originators. Each deal has its own servicer mix across four servicers.
- **One auto ABS** (Cardewell Auto Receivables Trust 2023-A, two auto debt pools, 400 loans, serviced 58% by its originator and 42% by Northfen Loan Servicing LLC) and **one CLO** (Veldmoor CLO 2022-1, two loan pools, 150 corporate loans of 3 to 24 million, serviced by their arrangers as administrative agents). Auto and corporate loans have no property.
- **Tranche templates.** RMBS: six (A, M-1, M-2, M-3, B, CE), five (A, M-1, M-2, B, CE) or four (A, M-1, M-2, CE) classes; auto ABS A to E; CLO A to F plus Subordinated Notes; each CDO A, B, C plus Income Notes. Each tranche's detachment point equals the attachment point of the class above it, and the top class detaches at 100. Residual and equity classes carry no coupon. RMBS tranches are `mortgage-backed security`, every other tranche `asset-backed security`.
- **Loan statuses** in background pools: about 94% current, 4.5% delinquent, 1.5% in default. About 2% of background loans have paid in full: balance 0, status `paid in full`, and a removal date on their pool membership.
- **Funds.** Fifteen funds (mutual, exchange-traded, closed-end, hedge and pension) with one to five tranche holdings each, 38 in all.

**Seeded signals**

- **S1 — CDO squared two layers deep.** Corvane CDO Squared 2022-1 (DL-12, CDO pool POOL-25) holds Tamsworth Mezzanine CDO 2021-2 (DL-11) Class B and Class C; that CDO's MBS pool (POOL-24) holds Silverpine Mortgage Trust 2020-1 (DL-07) Class M-1 and Class M-2; Silverpine's only pool (POOL-18) holds 160 mortgage loans, all in NV (158 live, 2 paid off). So every DL-12 tranche resolves through four routes to one regional pool. Pelliton Structured Credit Opportunities Fund holds DL-12 Class A; Quarrendon Credit Income Fund holds Class B; Hollinmere Total Return Fund holds DL-11 Class A.
- **S2 — ABS CDO with a sold constituent.** Tamsworth ABS CDO 2022-1 (DL-10, cash ABS pool POOL-23) holds live: Quillfield Residential Mortgage Trust 2021-1 M-2 (SEC-0003), Harrowmere Mortgage Trust 2021-2 M-1 (SEC-0008), Penwarden Home Loan Trust 2022-1 M-1 (SEC-0014), Quillfield Residential Mortgage Trust 2023-1 M-2 (SEC-0024, added 2023-08-03) and Cardewell Auto Receivables Trust 2023-A B (SEC-0038, added 2023-12-14). Near miss: it also held Silverpine M-2 (SEC-0034) from 2022-06-29 until it sold it on 2024-02-22. Gorsefield Structured Credit Fund holds DL-10 Class A; Hollinmere Total Return Fund holds Class B.
- **S3 — Double-pledged loans.** LN-02932, LN-02933 and LN-02934, all originated by Bexmoor Residential Funding LLC and serviced by Kestrelmoor Servicing Corp., are live in both Bexmoor Residential Trust 2022-1 Group 1 (POOL-10, DL-04, since 2022-05-19) and Bexmoor Residential Trust 2023-2 Group 1 (POOL-16, DL-06, since 2023-09-14). Near miss: LN-02935, same originator, was removed from Bexmoor Residential Trust 2022-1 Group 2 (POOL-11) on 2023-05-11 (a repurchase) and is live in Bexmoor Residential Trust 2023-2 Group 2 (POOL-17).
- **S4 — Regional delinquency in AZ.** Harrowmere Mortgage Trust 2021-2 Group 2 (POOL-05) has 22 AZ loans, 6 delinquent and 2 in default; Quillfield Residential Mortgage Trust 2023-1 Group 1 (POOL-13) has 26 AZ loans, 5 delinquent and 1 in default. Caldermoor Senior ABS ETF holds Harrowmere Class A (senior); Brisemont Mortgage Opportunities Fund holds Quillfield 2023-1 Class M-1 (mezzanine); both pools also reach DL-10 through the S2 tranches. Near misses: Penwarden Home Loan Trust 2022-1 Group 1 (POOL-07) has 18 AZ loans, all current; Bexmoor Residential Trust 2022-1 Group 3 (POOL-12) held one delinquent AZ loan (LN-01562), removed in 2023. No other AZ property exists.
- **S5 — Servicer concentration.** Northfen Loan Servicing LLC services most loans in Quillfield 2021-1, Penwarden 2022-1, both Bexmoor deals and 42% of the Cardewell auto loans. Kilnworth Diversified ABS Fund (FND-09) holds senior tranches of five different deals (Quillfield 2021-1 A, Penwarden 2022-1 M-1, Bexmoor 2022-1 A, Bexmoor 2023-2 A, Cardewell 2023-A A), and Northfen services 43.2% of the distinct live loans beneath them. Across all 3,000 loans Northfen services 901 (30%).
- **S6 — Capital structures.** Twelve deals with 4 to 7 tranches (DL-09 has 7; DL-03, DL-06, DL-10, DL-11 and DL-12 have 4). Nine tranches are live in a CDO pool: the five S2 tranches, Silverpine M-1 and M-2 (both in POOL-24; M-2 was also in POOL-23 until its sale), and Tamsworth Mezzanine CDO 2021-2 B and C (POOL-25).

## Capital structure of a deal

- **Parameters:** `$dealId = 'DL-07'`
- **Invariant:** returns every tranche of Silverpine Mortgage Trust 2020-1 and no other deal's, most senior first; each row's thicknessPct is detachmentPct minus attachmentPct; meetsTrancheAbove is true on every row; liveInCdoPools counts only CDO pools holding the tranche with no removal date, so the sold S2 holding of M-2 is not counted.
- **Expected:** 5 rows, all with dealType `RMBS`, trustee Greystair Trust Company, manager null, securityType `mortgage-backed security`: priority 1 Class A, 12.0–100.0, thickness 88.0, face 68,276,000, coupon 4.4, liveInCdoPools 0, fundsHolding 2; priority 2 Class M-1, 7.0–12.0, 5.0, 3,879,000, 5.35, 1, 0; priority 3 Class M-2, 3.5–7.0, 3.5, 2,716,000, 6.2, 1, 0; priority 4 Class B, 1.0–3.5, 2.5, 1,940,000, 7.9, 0, 1; priority 5 Class CE, 0.0–1.0, 1.0, 776,000, coupon null, 0, 0.
- **Sensitivity:** `$dealId = 'DL-09'` returns 7 rows (CLO, manager Veldmoor Credit Partners LLC, Class A 37.0–100.0 down to Subordinated Notes 0.0–6.0 with no coupon). `$dealId = 'DL-12'` returns 4 rows (CDO squared, manager Corvane Asset Management LLC). Every deal returns between 4 and 7 rows, and meetsTrancheAbove is true throughout the sample; it turns false only when a stack has a gap or an overlap.

## Double-pledged collateral

- **Parameters:** none
- **Invariant:** returns exactly the three S3 loans, each with livePools 2 and liveDeals 2, and never the near-miss LN-02935, which has one live pool and one removed membership.
- **Expected:** 3 rows, largest balance first — LN-02933 (664,236.90), LN-02932 (605,676.29), LN-02934 (258,407.68); each originator Bexmoor Residential Funding LLC, servicer Kestrelmoor Servicing Corp., status `current`, pledges `["Bexmoor Residential Trust 2022-1 Group 1 since 2022-05-19", "Bexmoor Residential Trust 2023-2 Group 1 since 2023-09-14"]`.
- **Sensitivity:** dropping `WHERE c.removalDate IS NULL` adds LN-02935 (Group 2 of each deal) as a false positive, which is the point of the removal date.

## Tranche look-through to collateral

- **Parameters:** `$securityId = 'SEC-0057'`
- **Invariant:** every row ends at Silverpine Mortgage Trust 2020-1 Group 1 at cdoLayers 2, with trancheChain starting at Corvane CDO Squared 2022-1 Class A, passing through Tamsworth Mezzanine CDO 2021-2 Class B or C, then Silverpine Class M-1 or M-2; states is `["NV"]`; the four rows are the four distinct routes.
- **Expected:** 4 rows, dealTypes `["CDO squared", "ABS CDO", "RMBS"]`, poolType `mortgage pool`, liveLoans 158, liveBalance 63,932,565.24, poolFactor 0.824, ordered by trancheChain: B then M-1, B then M-2, C then M-1, C then M-2.
- **Sensitivity:** `$securityId = 'SEC-0049'` (Tamsworth ABS CDO 2022-1 Class A) returns 14 rows at cdoLayers 1: the three pools each of Quillfield 2021-1, Harrowmere 2021-2, Penwarden 2022-1 and Quillfield 2023-1, and both Cardewell auto pools (states empty); no Silverpine row, because SEC-0034 was sold from its pool on 2024-02-22. Removing the `WHERE c.removalDate IS NULL` inside the quantified pattern adds a 15th row for Silverpine. `$securityId = 'SEC-0032'` (Silverpine Class A) returns 1 row at cdoLayers 0 with the same pool figures. `$securityId = 'SEC-0042'` (Veldmoor CLO 2022-1 Class A) returns 2 rows, both `loan pool`, states empty. Reducing the bound from `{0,4}` to `{0,1}` makes SEC-0057 return nothing, which is the too-small-bound symptom `@usage` warns about.

## Hidden regional delinquency exposure

- **Parameters:** `$state = 'AZ'`, `$statuses = ['delinquent', 'in default']`
- **Invariant:** returns the S4 funds only: Caldermoor Senior ABS ETF and Brisemont Mortgage Opportunities Fund directly (cdoLayers 0), Gorsefield Structured Credit Fund and Hollinmere Total Return Fund through Tamsworth ABS CDO 2022-1 (cdoLayers 1), and every row's collateralPool is Harrowmere Mortgage Trust 2021-2 Group 2 or Quillfield Residential Mortgage Trust 2023-1 Group 1. Never a Penwarden 2022-1 or Bexmoor 2022-1 route.
- **Expected:** 6 rows — Brisemont Mortgage Opportunities Fund, hedge fund, Quillfield Residential Mortgage Trust 2023-1 Class M-1, heldAttachmentPct 10.0, weightPct 1.42, cdoLayers 0, Quillfield 2023-1 Group 1, troubledLoans 6, troubledBalance 1,667,558.20; Caldermoor Senior ABS ETF, exchange-traded fund, Harrowmere Mortgage Trust 2021-2 Class A, 15.0, 1.21, 0, Harrowmere 2021-2 Group 2, 8, 3,239,922.17; Gorsefield Structured Credit Fund, closed-end investment, Tamsworth ABS CDO 2022-1 Class A, 30.0, 0.88, 1, once through each pool (via Harrowmere M-1 and via Quillfield 2023-1 M-2); Hollinmere Total Return Fund, hedge fund, Tamsworth ABS CDO 2022-1 Class B, 18.0, 5.85, 1, once through each pool.
- **Sensitivity:** `$statuses = ['delinquent', 'in default', 'current']` returns 12 rows: the Penwarden 2022-1 Group 1 near miss now appears, adding Dunmarrow Pension Credit Sleeve and Saltcote Global Credit Pension Fund (Class A), Kilnworth Diversified ABS Fund (M-1) and Rushmere Strategic Income Fund (M-2) directly, and a third route each for Gorsefield and Hollinmere; Bexmoor 2022-1 still never appears, because its AZ loan was removed. `$state = 'NV'` returns 13 rows from the S1 chain: Alderwick Core Securitised Income Fund and Lathebrook Pension Fund (Silverpine Class A) and Brisemont (Class B) at cdoLayers 0, Hollinmere through Tamsworth Mezzanine CDO 2021-2 Class A (2 routes, cdoLayers 1), Pelliton and Quarrendon through the CDO squared (4 routes each, cdoLayers 2), all with 9 troubled loans and 3,562,154.11; no Tamsworth ABS CDO route, because it sold its Silverpine tranche.

## Servicer concentration beneath a fund

- **Parameters:** `$fundId = 'FND-09'`, `$limit = 10`
- **Invariant:** Northfen Loan Servicing LLC ranks first with loanSharePct between 40 and 45 and deals 5; loanSharePct sums to 100 over all rows; each of the three S3 loans counts once though it sits in two held deals' pools.
- **Expected:** 8 rows from 1,856 distinct live loans — Northfen Loan Servicing LLC 801 loans, 43.2% of loans, 42.9% of balance, 5 deals; Kestrelmoor Servicing Corp. 288, 15.5%, 19.6%, 4; Cardewell Auto Finance LLC 219, 11.8%, 0.6%, 1; Larchgrove Mortgage Services LLC 192, 10.3%, 12.6%, 4; Wrenhollow Servicing LLC 154, 8.3%, 11.3%, 4; Bexmoor Residential Funding LLC 82, 4.4%, 5.4%, 2; Quillfield Home Lending LLC 62, 3.3%, 3.8%, 1; Penwarden Savings Bank 58, 3.1%, 3.8%, 1.
- **Sensitivity:** `$fundId = 'FND-12'` (holds only the CDO-squared Class A) returns 5 rows over Silverpine's 158 live loans, with Kestrelmoor Servicing Corp. first at 32.9% and Northfen last at 7.6%: a concentration check reaches through two CDO layers. `$fundId = 'FND-05'` (CLO tranches only) returns 2 rows, the arrangers acting as agents: Ostlake Capital Markets LLC 55.2% and Thursby Leveraged Finance LLC 44.8%. `$limit = 3` keeps the first three rows of FND-09 unchanged.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `Deal.dealType` `one_of`. The eleven values follow FIBO's pool-backed security classes; market practice also uses CMBS sub-types, esoteric ABS and agency CMO, which a user mapping such data would need added.
- TODO(review): inferred description — `Pool.poolType` `one_of` uses FIBO debt-pool labels; FIBO's agency/non-agency MBS pool split is not represented.
- TODO(review): inferred description — `Security.attachmentPoint` and `detachmentPoint` are percentages of the deal's collateral balance at closing. Some reporting uses current balance, which changes the figures as the pool amortises.
- TODO(review): inferred description — `TRANCHE_OF.priority`: 1 is most senior, pari passu tranches share a number. Real waterfalls can rank interest and principal differently.
- TODO(review): inferred description — `CONTAINS.inclusionDate` and `removalDate` semantics (cut-off date, repurchase, substitution, sale).
- TODO(review): inferred description — `SERVICED_BY` for CLO loans points to the administrative agent; confirm that is the reading CLO investors want.
- TODO(review): inferred description — `ORIGINATED_BY` and `TRUSTEE_OF` are not FIBO properties.
- Pool factor in Tranche look-through to collateral divides the live balance by the original principal of every loan ever in the pool, a loan-level approximation of the reported pool factor; a loan moved between pools counts in both.
