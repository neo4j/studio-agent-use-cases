# Indices and Benchmarks: Constituents and Fund Overlap

A connected view of market indices, their constituents and the funds that follow them, so asset managers can see how much of a fund is really its benchmark or another fund, how much of an index one corporate group is, and which funds an index change reaches.

## Overview

### The industry

Asset managers build and run portfolios against market indices. A passive fund, such as an index fund or exchange-traded fund (ETF), replicates an index and must trade whenever the index provider adds or removes a security. An active fund is measured against a benchmark index and is paid to depart from it. Index providers publish the indices, set their methodology and rebalance them on fixed review dates, announcing the changes in advance.

The people who depend on this are portfolio managers, investment risk teams, product-governance committees that check whether a fund delivers what its fees promise, and index and ETF teams who apply capping rules and prepare for each rebalance.

What makes the work hard is that the answers sit across several sources. Index constituent files, fund holdings, issuer hierarchies and blended benchmarks (for example 60% equities and 40% bonds) are usually kept apart, so questions that cut across them — how close is this fund to its benchmark, does one company group exceed the index cap once all its share classes are counted, which funds does this rebalance touch through a blended benchmark — take manual reconciliation.

### What it helps with

The reference ontology joins index membership, fund holdings and corporate ownership, so these questions become a matter of following connections.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| An active fund may be charging active fees while holding mostly its benchmark | Fund holdings and benchmark weights meet on the same securities, so the overlap and active share (the part of the portfolio that differs from the benchmark) can be measured, including against blended benchmarks |
| Two funds sold as diversifiers may hold the same securities | Holdings of any two funds can be intersected, leaving out pairs whose benchmarks contain one another, where overlap is expected |
| Many funds may hold the same security that no index explains | Holdings can be counted for securities that are in no index on a date, surfacing crowded positions |
| A company group can exceed an index's single-issuer cap through several share classes and listed subsidiaries | Each constituent links to its issuer and up the ownership chain to the ultimate parent, so the group's combined index weight and the route to each line are visible |
| A rebalance reaches more funds than those tracking the index | Index changes are dated, and blended benchmarks link to their component indices, so every fund reached on the effective date is found, with its route |
| Index composition changes over time | Each membership carries the dates it starts and ends, so the index can be read as of any date, including announced changes |

## Ontology

The reference ontology centres on the index. Securities are constituents of indices through weighted, dated memberships, and an index can itself be a component of a blended index. Each security is issued by a legal entity that sits in a corporate group. Funds hold weighted positions in securities, are managed by a legal entity, and either track an index or are measured against one as their benchmark. It is adapted from the EDM Council's Financial Industry Business Ontology (FIBO), simplified for this purpose.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Index` | A reference index, or benchmark: a published measure of the changing value of a weighted basket — listed shares for an equity index, bonds for a credit index, other indices for a blended index |
| `Security` | A tradable instrument issued by one legal entity, chiefly shares and bonds; a company with several share classes has one per class |
| `LegalEntity` | An organisation that issues securities, publishes indices as an index provider, or manages funds; corporate groups are trees of these joined by their parent links |
| `Fund` | A pooled investment vehicle with a portfolio of holdings: a mutual fund, exchange-traded fund, closed-end fund, hedge fund or pension fund |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Index` | `indexId` | String | Identifier of the index, unique and stable; separate from a provider's own code or ticker |
| `Index` | `name` | String | Formal name of the index as its provider publishes it; required |
| `Index` | `indexType` | String | Kind of index by what its basket holds: equity index, credit index or blended index (an open set); required |
| `Index` | `currency` | String | Currency the index is calculated and published in, as an ISO 4217 code |
| `Index` | `weightingMethod` | String | How constituent weights are set: free-float market capitalization, market value, equal or fixed (an open set) |
| `Index` | `weightingDate` | Date and time | Date of the weights carried by the current memberships, the provider's latest weight snapshot |
| `Security` | `securityId` | String | Internal identifier of the security, unique and stable; market identifiers are kept separately |
| `Security` | `name` | String | Descriptive name: issuer short name plus instrument description; required |
| `Security` | `securityType` | String | Kind of security, from a fixed list of FIBO class labels: common share, preferred share, depositary receipt, corporate, government or municipal bond, convertible bond, asset-backed or mortgage-backed security, money market instrument, or fund unit; required |
| `LegalEntity` | `entityId` | String | Identifier of the legal entity, unique and stable; distinct from the LEI |
| `LegalEntity` | `name` | String | Registered legal name, including its legal-form suffix; required |
| `LegalEntity` | `lei` | String | ISO 17442 Legal Entity Identifier, 20 characters; empty when the entity has none |
| `LegalEntity` | `countryCode` | String | Country of incorporation, as an ISO 3166-1 alpha-2 code |
| `Fund` | `fundId` | String | Identifier of the fund, unique and stable |
| `Fund` | `name` | String | Name of the fund; required |
| `Fund` | `fundType` | String | Kind of fund, from a fixed list of FIBO fund labels: mutual fund, exchange-traded fund, closed-end investment, hedge fund, fund of funds or pension fund |
| `Fund` | `reportingDate` | Date and time | Date of the holdings snapshot the fund's holdings describe |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `CONSTITUENT_OF` | `Security` → `Index` | The security is, or was, a constituent of the index over a dated period, at a weight; a security can belong to many indices and can leave and later rejoin one; an index has many constituents |
| `CONSTITUENT_OF` | `Index` → `Index` | The index is, or was, a component of a blended index over a dated period, at a fixed weight; a blended index has two or more components at any time |
| `PUBLISHED_BY` | `Index` → `LegalEntity` | The index is calculated and published by this index provider (its benchmark administrator); exactly one per index |
| `ISSUED_BY` | `Security` → `LegalEntity` | The security was issued by this legal entity; exactly one issuer per security |
| `DIRECTLY_CONSOLIDATED_BY` | `LegalEntity` → `LegalEntity` | The entity reports this entity as its direct accounting parent; at most one per entity, and following them upward reaches the group's ultimate parent |
| `HOLDS` | `Fund` → `Security` | The fund holds a position in the security at its reporting date; a fund holds many securities, and a security may be held by many funds |
| `MANAGED_BY` | `Fund` → `LegalEntity` | The fund is managed by this fund manager; exactly one per fund |
| `TRACKS` | `Fund` → `Index` | The fund is managed passively to replicate this index; at most one per fund, and such a fund has no separate benchmark |
| `BENCHMARKED_AGAINST` | `Fund` → `Index` | The fund is actively managed and measured against this index as its benchmark; at most one per fund |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `CONSTITUENT_OF` (`Security` → `Index`) | `weightPct` | Decimal | Weight of the constituent as a percentage of the index's value (0–100): the current weight, the last weight before leaving, or the announced weight of a future addition; required |
| `CONSTITUENT_OF` (`Security` → `Index`) | `fromDate` | Date and time | Effective date the membership starts, or the index's base date; required |
| `CONSTITUENT_OF` (`Security` → `Index`) | `toDate` | Date and time | Effective date the security leaves the index; empty while it remains a constituent |
| `CONSTITUENT_OF` (`Index` → `Index`) | `weightPct` | Decimal | Fixed weight of the component in the blended index, as a percentage (0–100); a blend's component weights sum to 100 |
| `CONSTITUENT_OF` (`Index` → `Index`) | `fromDate` | Date and time | Date the component entered the blended index |
| `CONSTITUENT_OF` (`Index` → `Index`) | `toDate` | Date and time | Date the component left the blended index; empty while it remains a component |
| `HOLDS` | `weightPct` | Decimal | Market value of the position as a percentage of the fund's total net assets (0–100); a fund's weights sum to at most 100, the rest being cash; required |
