# Source and license notice

The reference ontology in this package is adapted from the **Derivatives (DER) domain of the Financial Industry Business Ontology (FIBO)**, with supporting concepts from FIBO's Business Entities (BE), Financial Business and Commerce (FBC) and Foundations (FND) domains. FIBO is developed by the EDM Council (Enterprise Data Management Council) and published at <https://github.com/edmcouncil/fibo> under the MIT License.

## What was taken from FIBO, and how it was changed

- **Taken:** the concepts the reference ontology is organised around (over-the-counter derivative instrument, derivative master agreement, derivative credit support agreement, swap, swap leg and the link from a swap to its legs, unique transaction identifier and unique swap identifier, counterparty, principal party and contract party, the primary contract a subordinate contract depends on, execution date, notional amount and currency, central counterparty clearing house, business entity, legal entity identifier, direct consolidating parent, jurisdiction of incorporation), their definitions, and FIBO's class labels for derivative products (interest rate swap, overnight index swap, cross-currency interest rate swap, single name credit default swap, index credit default swap, interest rate option, equity option, forward, forward rate agreement, equity forward) and for kinds of financial and other business (commercial bank, investment bank, bank holding company, brokerage firm, central counterparty clearing house, insurance company, investment company, holding company, finance company). Element descriptions paraphrase FIBO's definitions, and `reference` fields link to the FIBO concepts used. `LegalEntity`, `Jurisdiction`, `DIRECTLY_CONSOLIDATED_BY` and `INCORPORATED_IN` are shared with this collection's Business Entities package and keep its wording.
- **Changed:** FIBO's OWL classes and properties were flattened into labelled nodes, relationships and typed properties. Party roles (counterparty, booking entity, swap paying and receiving party, protection buyer and seller, reference entity, covered affiliate) became relationships or a direction property, not classes; derivative product classes became the coded `productType` property; FIBO's functional-entity classes became the coded `entityType` property, with `non-financial company` added for every other business; the paying and receiving party of a swap leg became the `payReceive` property from the user's side. The following are not defined by FIBO in this form and were added for the use case: the `GOVERNED_BY`, `REFERENCES_ENTITY` and `COVERS` relationships; and the properties `assetClass`, `buySell`, `maturityDate`, `mtmValue`, `valuationDate` and `isCleared` on trades, `legType`, `payReceive` and `fixedRate` on swap legs, `isNettingEnforceable` on master agreements, `marginType` and `thresholdAmount` on credit support agreements, and `entityType` and `creditLimit` on legal entities.
- **Not taken:** much of the DER domain — swap terms and lifecycle events, swap confirmations, swap data repositories, early termination rights and other master-agreement provisions, credit events and credit event notices, settlement terms, option and futures terms, schedules, and the full product class hierarchies — and FIBO's account of derivative valuation and margin. Netting sets and current exposure are defined by this package's queries, not taken from FIBO.

The result is a simplification for demonstration, not FIBO itself, and it is not endorsed by the EDM Council or the Object Management Group. The sample data is synthetic and contains nothing from FIBO.

## Copyright notices

The FIBO files this package drew on carry these notices, as of the source revision used: `edmcouncil/fibo` master at commit `33a92cd34285d532c158da97bb42add089f135d3` (27 October 2026).

| FIBO file | Notice |
| --------- | ------ |
| `DER/DerivativesContracts/DerivativesBasics.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `DER/DerivativesContracts/DerivativesMasterAgreements.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `DER/DerivativesContracts/Swaps.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `DER/DerivativesContracts/Options.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `DER/DerivativesContracts/FuturesAndForwards.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `DER/RateDerivatives/IRSwaps.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `DER/CreditDerivatives/CreditDefaultSwaps.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `FBC/FunctionalEntities/FinancialServicesEntities.rdf` | Copyright (c) 2015-2026 EDM Council, Inc.; Copyright (c) 2015-2026 Object Management Group, Inc. |
| `FBC/ProductsAndServices/FinancialProductsAndServices.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `FND/Agreements/Contracts.rdf` | Copyright (c) 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `FND/Accounting/CurrencyAmount.rdf` | 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. (as written in the file) |
| `BE/LegalEntities/LegalPersons.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `BE/LegalEntities/LEIEntities.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `BE/LegalEntities/CorporateBodies.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |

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
