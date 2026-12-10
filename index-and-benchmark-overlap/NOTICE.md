# Source and license notice

The reference ontology in this package is adapted from the **Indices and Indicators (IND) and Securities (SEC) domains of the Financial Industry Business Ontology (FIBO)**, developed by the EDM Council (Enterprise Data Management Council) and published at <https://github.com/edmcouncil/fibo> under the MIT License.

## What was taken from FIBO, and how it was changed

- **Taken:** the concepts the reference ontology is organised around — reference index (with its synonym benchmark), equity index, credit index, basket of equities, basket of securities and securities basket constituent, basket of indices ("market basket") and basket-of-indices constituent, capitalization-based weighting function and market capitalization, index name, fund and its fund types (mutual fund, exchange-traded fund, closed-end investment, hedge fund, fund of funds, pension fund), fund manager, collective investment vehicle, portfolio benchmark, share issuer, listed share and share class — and their definitions. Element descriptions paraphrase FIBO's definitions, and `reference` fields link to the FIBO concepts used. The `Security`, `LegalEntity` and `Fund` labels, their properties and the issuer, direct-consolidating-parent, holding and fund-manager relationships are reused unchanged from this repository's securities-reference-data package, which draws on FIBO's SEC, FBC and BE domains.
- **Changed:** FIBO's OWL classes and properties were flattened into labelled nodes, relationships and typed properties. The index class hierarchy (equity, credit, and a basket of indices for a blended benchmark) became an `indexType` property; FIBO's basket constituents became one `CONSTITUENT_OF` relationship, from a security or from another index, carrying a weight and dates; the index provider, tracking and benchmark roles became relationships to a single legal-entity node and to the index. These elements were added that FIBO does not define as such, and carry no `reference`: the constituent weight (`weightPct` on `CONSTITUENT_OF`) and the holding weight (`weightPct` on `HOLDS`), the membership dates (`fromDate` and `toDate` on `CONSTITUENT_OF`), the `TRACKS` and `BENCHMARKED_AGAINST` relationships from a fund to an index, the `PUBLISHED_BY` relationship from an index to its provider, and an index's `currency`, `weightingMethod` and `weightingDate`.
- **Not taken:** most of the IND domain — index values, divisors, release dates and periodicity; credit index terms (credit events, premiums, up-front fees, spread ranges, notional amounts and debt ranking); market capitalization figures, shares outstanding and free float; the Indicators module's market rates, quoted prices, spreads, volatilities and term structures; and economic indicators and interest-rate benchmarks. From SEC, fund portfolios, investment policies and strategies, benchmark weights and allowable deviations, mixed baskets of securities and indices, and share-class rights.

The result is a simplification for demonstration, not FIBO itself, and it is not endorsed by the EDM Council or the Object Management Group. The sample data is synthetic and contains nothing from FIBO.

## Copyright notices

The FIBO files this package drew on carry these notices in their license statements, as of the source revision used: `edmcouncil/fibo` master at commit `33a92cd34285d532c158da97bb42add089f135d3` (27 October 2026).

| FIBO file | Notice |
| --------- | ------ |
| `IND/MarketIndices/BasketIndices.rdf` | Copyright (c) 2014-2025 EDM Council, Inc.; Copyright (c) 2014-2025 Object Management Group, Inc. |
| `SEC/Securities/Baskets.rdf` | Copyright (c) 2016-2025 EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `SEC/Funds/Funds.rdf` | Copyright (c) 2018-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group |
| `SEC/Funds/CollectiveInvestmentVehicles.rdf` | Copyright (c) 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc. |
| `SEC/Equities/EquityInstruments.rdf` | Copyright (c) 2013-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2018-2025 Object Management Group, Inc. |
| `IND/MetadataIND.rdf` | Copyright (c) 2014-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2014-2026 Object Management Group |

The reused labels' `reference` links point to `FBC/FinancialInstruments/FinancialInstruments.rdf` (Copyright (c) 2015-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2015-2025 Object Management Group, Inc.), `SEC/Securities/Pools.rdf` (Copyright (c) 2016-2026 EDM Association dba EDM Council, Inc.; Copyright (c) 2016-2025 Object Management Group, Inc.) and `BE/LegalEntities/LEIEntities.rdf` (Copyright (c) 2013-2025 EDM Council, Inc.; Copyright (c) 2013-2025 Object Management Group, Inc.); no text was taken from those files beyond the concept names.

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
