# Source and license notice

The reference ontology in this package is adapted from the **Financial Business and Commerce (FBC) domain of the Financial Industry Business Ontology (FIBO)** — its guaranty, credit event and credit rating ontologies — with terms from the Business Entities (BE) and Securities (SEC) domains, developed by the EDM Council (Enterprise Data Management Council) and published at <https://github.com/edmcouncil/fibo> under the MIT License.

## What was taken from FIBO, and how it was changed

- **Taken:** the concepts the reference ontology is organised around (guaranty, guarantor and is-guaranteed-by, letter of credit guaranty, insurance-backed guaranty, joint guaranty, priority level, credit event, entity-specific and obligation-specific credit event, credit rating, instrument credit rating, organization credit rating, credit rating agency, investment grade quality, credit watch upgrade and downgrade), their definitions, and FIBO's class labels for guaranty types (guaranty, letter of credit guaranty, insurance-backed guaranty, joint guaranty) and credit-event types (bankruptcy, filing for bankruptcy, moratorium, downgrade, failure to pay, failure to pay interest, failure to pay principal, obligation default, obligation acceleration, obligation restructuring, repudiation, maturity extension, write-down, distressed ratings downgrade). From Business Entities and Securities, through the packages that define them unchanged: business entity, legal entity identifier, direct consolidating parent, security, issuer, subordination and collective investment vehicle. Element descriptions paraphrase FIBO's definitions, and `reference` fields link to the FIBO concepts used.
- **Changed:** FIBO's OWL classes and properties were flattened into labelled nodes, relationships and typed properties. A guaranty became a `Guarantee` node joined to its guarantors by `GUARANTEED_BY` (FIBO's is-guaranteed-by) and to the one security it supports by `COVERS`; guaranty classes became a coded `guaranteeType`; FIBO's priority level became an integer `priorityLevel`. A credit rating became a `Rating` node joined by `RATES` to the security (instrument rating) or the legal entity (organization rating) it rates and by `ASSIGNED_BY` to the agency; investment grade quality became a boolean `investmentGrade`; FIBO's credit watch directions became a coded `watchStatus` with an added `none` value. Credit-event classes became a coded `eventType` on a `CreditEvent` node joined by `AFFECTS` to the entity or the security concerned. Guarantor, issuer, consolidating parent and rating agency are roles carried by relationships to one `LegalEntity` label. Properties and relationships added that FIBO does not define as such: `Guarantee.guaranteeType`, `Guarantee.coveragePct` (percentage of principal and interest covered), `Rating.ratingValue` (the agency's symbol), `Rating.investmentGrade`, `Rating.watchStatus`, `Rating.ratingDate`, `CreditEvent.eventType`, `CreditEvent.eventDate`, and the `COVERS`, `RATES`, `ASSIGNED_BY` and `AFFECTS` relationships. `LegalEntity`, `Security`, `Fund`, `ISSUED_BY`, `DIRECTLY_CONSOLIDATED_BY` and `HOLDS` (with its portfolio weight and market value) are reused as Business Entities: Ownership and Control and Securities: Reference Data and Look-through Exposure define them, including their own simplifications.
- **Not taken:** much of the FBC domain — guaranteed amounts and terms, negative pledges, collateral, insurance policies, insurers and policyholders as parties, credit enhancement agreements and borrower and lender roles, cross-default provisions, default interest, installment defaults, FIBO's hard and soft credit-event classes, credit reports and consumer credit scores, rating scales, rating scores and credit watch outlooks as structures, rating history, and every product and service ontology outside credit. From Securities, bond features such as coupons, schedules, call and put provisions and bond insurance contracts.

The result is a simplification for demonstration, not FIBO itself, and it is not endorsed by the EDM Council or the Object Management Group. The sample data is synthetic and contains nothing from FIBO.

## Copyright notices

The FIBO files this package drew on carry these notices in their license statements, as of the source revision used: `edmcouncil/fibo` master at commit `33a92cd34285d532c158da97bb42add089f135d3` (27 October 2026). `FBC/DebtAndEquities/CreditRatings.rdf` is at maturity level Provisional in that revision; the others are Release.

| FIBO file | Notice |
| --------- | ------ |
| `FBC/DebtAndEquities/Guaranty.rdf` | Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `FBC/DebtAndEquities/CreditEvents.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `FBC/DebtAndEquities/CreditRatings.rdf` | Copyright (c) 2018-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `FBC/DebtAndEquities/Debt.rdf` | Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `FBC/FinancialInstruments/FinancialInstruments.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Debt/DebtInstruments.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Debt/Bonds.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Securities/Pools.rdf` | Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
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
