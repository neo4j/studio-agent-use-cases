# Source and license notice

The reference ontology in this package is adapted from the interest rate benchmark concepts of the **Indices and Indicators (IND) domain of the Financial Industry Business Ontology (FIBO)**, with supporting concepts from FIBO's Derivatives (DER), Financial Business and Commerce (FBC), Securities (SEC), Loans (LOAN), Business Entities (BE) and Foundations (FND) domains. FIBO is developed by the EDM Council (Enterprise Data Management Council) and published at <https://github.com/edmcouncil/fibo> under the MIT License.

## What was taken from FIBO, and how it was changed

- **Taken:** the concepts the reference ontology is organised around (reference interest rate, its tenor and its reference currency, interest rate benchmark, a rate being produced by its publisher, floating interest rate, swap leg and the link from a swap to its legs, the underlier of a derivative, over-the-counter derivative instrument, loan, security, notional amount and currency, business entity, legal entity identifier), their definitions, and FIBO's class labels for kinds of interest rate (overnight rate, interbank offered rate, base rate), for interest rate derivatives (interest rate swap, overnight index swap, cross-currency interest rate swap, basis swap) and for kinds of security (common share, preferred share, depositary receipt, corporate bond, government bond, municipal bond, convertible bond, asset-backed security, mortgage-backed security, money market instrument, fund unit). Element descriptions paraphrase FIBO's definitions, and `reference` fields link to the FIBO concepts used. `Trade`, `SwapLeg`, `HAS_LEG` and `LegalEntity` keep the wording of this collection's OTC Derivatives: Counterparty Exposure and Documentation package, `Loan` that of its Loans and Mortgages package, and `Security` that of its Securities: Reference Data and Look-through Exposure package.
- **Changed:** FIBO's OWL classes and properties were flattened into labelled nodes, relationships and typed properties. FIBO's interest rate classes became the coded `rateType` property, with `term rate`, `compounded average`, `compounded index` and `credit-sensitive rate` added for kinds FIBO does not name; the rate's publisher became a legal entity reached through `ADMINISTERED_BY`; a contract's dependence on a rate became one `REFERENCES_RATE` relationship from the loan, security or floating swap leg; derivative product classes became the coded `productType` property. The following are not defined by FIBO in this form and were added for the use case: the `status` and `cessationDate` properties on rates; the `DERIVED_FROM` relationship between rates; the `FALLS_BACK_TO` relationship between rates and its properties `fallbackProvision`, `fallbackOrder` and `spreadAdjustment` (FIBO has no fallback concept); the `fallbackProvision` property on `REFERENCES_RATE`; and the `HEDGES` relationship from a trade to a loan or security. The properties carried over from the packages named above were added there, as their own notices record.
- **Not taken:** most of the IND domain — economic indicators, market indices and their constituents, rate reset times, rate fixings and other time series — and the named individuals for real-world benchmark administrators and market data providers. The interest rate derivatives module's classes are deprecated at the source revision used, and none was taken. Swap terms, schedules and lifecycle events, loan and security terms beyond identifier, amount and maturity, and FIBO's accounts of valuation and hedge accounting were not taken. Fallback waterfalls, derived-rate dependence and administrator concentration are defined by this package's relationships and queries, not taken from FIBO.

The result is a simplification for demonstration, not FIBO itself, and it is not endorsed by the EDM Council or the Object Management Group. The sample data is synthetic and contains nothing from FIBO: every rate, administrator and contract in it is fictional.

## Copyright notices

The FIBO files this package drew on carry these notices, as of the source revision used: `edmcouncil/fibo` master at commit `33a92cd34285d532c158da97bb42add089f135d3` (27 October 2026). Every file is at Release maturity at that revision except `SEC/Debt/MortgageBackedSecurities.rdf`, which is Provisional and supplies only the `mortgage-backed security` label.

| FIBO file | Notice |
| --------- | ------ |
| `IND/InterestRates/InterestRates.rdf` | Copyright (c) 2014-2025 EDM Council, Inc.; Copyright (c) 2014-2025 Object Management Group, Inc. |
| `DER/DerivativesContracts/DerivativesBasics.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `DER/DerivativesContracts/Swaps.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `DER/RateDerivatives/IRSwaps.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `FBC/DebtAndEquities/Debt.rdf` | Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `FBC/FinancialInstruments/FinancialInstruments.rdf` | Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Equities/EquityInstruments.rdf` | Copyright (c) 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Equities/DepositaryReceipts.rdf` | Copyright (c) 2013-2024 EDM Council, Inc.; Copyright (c) 2013-2024 Object Management Group, Inc. |
| `SEC/Debt/Bonds.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Debt/PoolBackedSecurities.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Debt/MortgageBackedSecurities.rdf` | Copyright (c) 2015-2025 EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc. |
| `SEC/Debt/TradedShortTermDebt.rdf` | Copyright (c) 2018-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Funds/Funds.rdf` | Copyright (c) 2018-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group |
| `LOAN/LoansGeneral/Loans.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc. |
| `BE/LegalEntities/LegalPersons.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `BE/LegalEntities/LEIEntities.rdf` | Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `FND/Relations/Relations.rdf` | Copyright (c) 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `FND/Accounting/CurrencyAmount.rdf` | 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. (as written in the file) |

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
