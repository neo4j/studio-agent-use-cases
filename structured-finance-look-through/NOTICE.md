# Source and license notice

The reference ontology in this package is adapted from the **pool-backed securities part of the Securities (SEC) domain of the Financial Industry Business Ontology (FIBO)**, developed by the EDM Council (Enterprise Data Management Council) and published at <https://github.com/edmcouncil/fibo> under the MIT License.

## What was taken from FIBO, and how it was changed

- **Taken:** the concepts the reference ontology is organised around (debt pool, pool constituent, pool-backed security, structured finance instrument, tranche, attachment point, detachment point, mortgage-backed security, asset-backed security, collateralized debt obligation, CDO squared, CDO portfolio manager, debt offering, the "is based on" link between a debt instrument and what backs it, security, bond coupon, loan, loan servicer, loan secured by real estate, business entity, Legal Entity Identifier and collective investment vehicle), their definitions, and FIBO's labels for pool types (mortgage pool, home equity line of credit pool, auto debt pool, credit card account pool, student loan pool, loan pool, bond pool, MBS pool, cash ABS pool, CDO pool) and for the kinds of pool-backed security used as deal types. Element descriptions paraphrase FIBO's definitions, and `reference` fields link to the FIBO concepts used. The `Security`, `Fund` and `HOLDS` elements are reused from this repository's securities-reference-data package, `LegalEntity` from business-entities, and `Loan` and `Property` from loans-and-mortgages, with those packages' descriptions.
- **Changed:** FIBO's OWL classes and properties were flattened into labelled nodes, relationships and typed properties. The deal, pool and security class hierarchies became coded properties (`dealType`, `poolType`, `securityType`) using FIBO's labels; FIBO's pool-constituent class became a `CONTAINS` relationship from a pool to a loan or to another deal's tranche; tranche membership became a `TRANCHE_OF` relationship to the deal; servicer, originator, trustee and collateral-manager roles became relationships to a single legal-entity node; FIBO's attachment and detachment points became percentages of the deal's collateral at closing. Properties and relationships FIBO does not define as such were added: a payment `priority` on `TRANCHE_OF`, `inclusionDate` and `removalDate` on `CONTAINS`, the `ORIGINATED_BY` and `TRUSTEE_OF` relationships, and a balance snapshot (current balance, as-of date and status) on loans as in loans-and-mortgages.
- **Not taken:** most of the pool-backed securities modules — agency and non-agency MBS pool and CMO structures and their tranche types (planned amortisation, support, floater, inverse floater, IO and PO), synthetic and hybrid CDOs and their credit default swaps, the managed and static CDO distinction, tranche ratings, credit enhancement, prepayment terms, and loan origination detail.

The result is a simplification for demonstration, not FIBO itself, and it is not endorsed by the EDM Council or the Object Management Group. FIBO's mortgage-backed securities and collateralized debt obligation modules are at Provisional maturity at the source revision used. The sample data is synthetic and contains nothing from FIBO.

## Copyright notices

The FIBO files this package drew on carry these notices, as of the source revision used: `edmcouncil/fibo` master at commit `33a92cd34285d532c158da97bb42add089f135d3` (27 October 2026).

| FIBO file | Notice |
| --------- | ------ |
| `SEC/Securities/Pools.rdf` | Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `SEC/Debt/PoolBackedSecurities.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Debt/MortgageBackedSecurities.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Debt/AssetBackedSecurities.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2023-2025 Object Management Group, Inc. |
| `SEC/Debt/CollateralizedDebtObligations.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Debt/DebtInstruments.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Debt/Bonds.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `FBC/DebtAndEquities/Debt.rdf` | Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `FBC/FinancialInstruments/FinancialInstruments.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `LOAN/LoansGeneral/Loans.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `LOAN/RealEstateLoans/Mortgages.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `BE/LegalEntities/LegalPersons.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `BE/LegalEntities/LEIEntities.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |

The FIBO repository as a whole carries: Copyright (c) 2020 Enterprise Data Management Council.

## MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
