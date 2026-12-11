# OTC Derivatives: Counterparty Exposure and Documentation

Roll over-the-counter derivatives exposure up through each counterparty's corporate group, and find the undocumented trades, missing collateral, mis-flagged clearing and wrong-way credit protection that a trade-by-trade view misses. The reference ontology is adapted from the Derivatives domain of the EDM Council's Financial Industry Business Ontology (FIBO).

## Overview

### The industry

**Over-the-counter (OTC) derivatives** are contracts agreed directly between two firms rather than on an exchange: interest rate and cross-currency **swaps**, **credit default swaps** that pay out if a named company defaults, **options** and **forwards**. A bank's derivatives book holds thousands of them, each with a **mark-to-market value** that moves every day. When that value is positive, the counterparty owes the bank, and the bank loses it if the counterparty fails.

Three kinds of document stand behind every bilateral trade:

- A **master agreement** (usually an ISDA Master Agreement) signed by one of the bank's legal entities and one of the counterparty's. If a counterparty defaults, every trade under it can be closed out to one **net** amount, where a legal opinion says netting is enforceable.
- A **credit support agreement** (a CSA) under the master agreement, which makes the counterparty post collateral as the exposure grows. An agreement without one is uncollateralised.
- The master agreement may name **affiliates** of the counterparty that may also trade under it.

Since the financial crisis, many standard swaps are **cleared**: a central counterparty clearing house steps between the two sides, and the bank faces the clearing house instead of the original dealer.

Counterparty risk is hard to see trade by trade:

- **Limits are set for groups.** A corporate group can trade through many subsidiaries, each inside its own limit, while the group as a whole is over its limit. Seeing it means walking each subsidiary up to its top parent.
- **Documentation must match.** A trade is covered only when the agreement it cites was signed by the entity that booked it and by the counterparty, or names the counterparty as a covered affiliate. Subsidiaries often trade under a parent's agreement that never named them.
- **Wrong-way risk.** Buying credit protection on a company from a seller in the same group means the protection is likely to fail exactly when it is needed.
- **Clearing status.** A trade flagged as cleared that still faces a dealer drops out of bilateral exposure although the dealer is still on the hook.

Credit risk, derivatives operations, documentation and trade-reporting teams answer these questions from separate systems. Following the connections answers them in one place.

### What it helps with

The reference ontology connects trades, swap legs, master agreements, credit support agreements, legal entities and their parents, so these questions become a walk through the connections.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| "What exactly is this trade, and what documents stand behind it?" | A trade links to its counterparty, the bank's booking entity, its master agreement and that agreement's credit support, and a swap to each of its legs |
| "How much does this counterparty owe us, netting set by netting set?" | Trades link to their master agreement, which says whether netting is enforceable, so positive and negative values can be offset only where the law allows |
| "How much does the whole group owe us, against the group limit?" | Each entity links to its reported direct parent, so any member can be walked up to the top of its group and back down to every member with trades |
| "Which trades are not properly documented?" | Master agreements link to both signing entities and to the affiliates they cover, so a trade whose agreement does not cover both sides stands out |
| "Which uncollateralised agreements carry large exposure?" | An agreement with no credit support agreement linked to it is uncollateralised, and its exposure can be summed after netting |
| "Did we buy credit protection from the reference entity's own group?" | Credit default swaps link to their reference entity, so the seller and the reference entity can be joined through their shared parent |
| "Which trades say they are cleared but do not face a clearing house?" | Clearing houses are legal entities marked by their kind of business, so a cleared flag can be checked against the counterparty |

## Ontology

The reference ontology centres on the **trade**. A trade faces one **legal entity** as its counterparty and is booked by one of the bank's own legal entities; a swap has two or more **swap legs**. A bilateral trade is governed by a **master agreement**, which is signed by two legal entities, may cover affiliates and may be supported by **credit support agreements**. Legal entities report their direct parent, forming corporate groups, and are incorporated in a **jurisdiction**. A single name credit default swap also points to its reference entity.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Trade` | One OTC derivative transaction between one of the bank's booking entities and a counterparty — a swap, credit default swap, option or forward — with its mark-to-market value as of one valuation date |
| `SwapLeg` | One stream of payments in a swap, paid or received by the bank: a fixed leg at a stated rate or a floating leg that resets against a reference rate |
| `MasterAgreement` | A derivative master agreement between one of the bank's entities and a counterparty, under which trades can be closed out to one net amount where netting is enforceable |
| `CreditSupportAgreement` | A credit support agreement under one master agreement, setting how collateral is posted against its trades' exposure |
| `LegalEntity` | Any legal entity in the business: the bank's own booking entities, counterparties and their group companies, clearing houses, and credit default swap reference entities |
| `Jurisdiction` | A legal jurisdiction under whose law entities are incorporated: a country, or a state or territory with its own company law |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Trade` | `tradeId` | STRING | Internal trade reference from the booking system, unique and stable |
| `Trade` | `uti` | STRING | Unique transaction identifier reported to the trade repository: the LEI of the entity that generated it followed by up to 32 characters; successor to the unique swap identifier |
| `Trade` | `productType` | STRING | Kind of derivative, using FIBO's labels: interest rate swap, overnight index swap, cross-currency interest rate swap, single name or index credit default swap, interest rate or equity option, forward, forward rate agreement or equity forward |
| `Trade` | `assetClass` | STRING | Asset class of the underlying: interest rate, credit, equity, foreign exchange or commodity |
| `Trade` | `buySell` | STRING | Direction from the bank's side for one-directional products: buy means the bank bought the option, the credit protection or the forward; empty for other swaps |
| `Trade` | `notional` | FLOAT | Notional amount in the trade's own currency, the amount payments are calculated on |
| `Trade` | `notionalCurrency` | STRING | Currency of the notional, as an ISO 4217 code |
| `Trade` | `tradeDate` | ZONED DATETIME | Date the trade was executed |
| `Trade` | `maturityDate` | ZONED DATETIME | Scheduled termination date |
| `Trade` | `mtmValue` | FLOAT | Mark-to-market value in US dollars from the bank's side: positive when the counterparty would owe the bank |
| `Trade` | `valuationDate` | ZONED DATETIME | Date of the snapshot the mark-to-market value describes |
| `Trade` | `isCleared` | BOOLEAN | Whether the trade is booked as centrally cleared; a cleared trade is expected to face a clearing house |
| `SwapLeg` | `legId` | STRING | Identifier of the leg: its trade's reference and the leg number |
| `SwapLeg` | `legType` | STRING | Fixed or floating |
| `SwapLeg` | `payReceive` | STRING | Whether the bank pays or receives the leg |
| `SwapLeg` | `notional` | FLOAT | Notional of the leg in its own currency |
| `SwapLeg` | `currency` | STRING | Currency of the leg, as an ISO 4217 code |
| `SwapLeg` | `fixedRate` | FLOAT | Annual fixed rate of a fixed leg, as a percentage; empty on floating legs |
| `MasterAgreement` | `agreementId` | STRING | Identifier of the agreement in the documentation system |
| `MasterAgreement` | `agreementDate` | ZONED DATETIME | Date the agreement was signed |
| `MasterAgreement` | `isNettingEnforceable` | BOOLEAN | Whether a legal opinion supports close-out netting; if not, each trade stands alone |
| `CreditSupportAgreement` | `csaId` | STRING | Identifier of the credit support agreement |
| `CreditSupportAgreement` | `marginType` | STRING | Variation margin (posted daily against value changes) or initial margin (posted up front against future exposure) |
| `CreditSupportAgreement` | `thresholdAmount` | FLOAT | Exposure in US dollars below which no collateral is called; zero means all of it is collateralised |
| `LegalEntity` | `entityId` | STRING | Identifier of the legal entity, unique and stable; distinct from the LEI |
| `LegalEntity` | `name` | STRING | Registered legal name, including its legal-form suffix |
| `LegalEntity` | `lei` | STRING | ISO 17442 Legal Entity Identifier; empty when the entity has none |
| `LegalEntity` | `entityType` | STRING | Kind of business, using FIBO's labels — commercial bank, investment bank, bank holding company, brokerage firm, central counterparty clearing house, insurance company, investment company, holding company, finance company — or non-financial company |
| `LegalEntity` | `creditLimit` | FLOAT | Counterparty credit limit in US dollars, covering the entity and everything it consolidates; on a group's top parent it is the group limit |
| `Jurisdiction` | `jurisdictionId` | STRING | ISO 3166-1 country code, or ISO 3166-2 subdivision code where company law is set below the national level |
| `Jurisdiction` | `name` | STRING | Name of the jurisdiction in English |

### Relationships

| From | Relationship | To | Meaning |
| ---- | ------------ | -- | ------- |
| `Trade` | `WITH_COUNTERPARTY` | `LegalEntity` | The entity on the other side of the trade, a clearing house for a cleared trade; exactly one per trade |
| `Trade` | `BOOKED_BY` | `LegalEntity` | The bank's own entity that booked the trade; exactly one per trade |
| `Trade` | `GOVERNED_BY` | `MasterAgreement` | The master agreement documenting the trade; at most one, none for a cleared trade |
| `Trade` | `REFERENCES_ENTITY` | `LegalEntity` | The reference entity of a single name credit default swap, whose default triggers a payout |
| `Trade` | `HAS_LEG` | `SwapLeg` | A leg of the swap; a swap has two or more, every leg belongs to one trade |
| `MasterAgreement` | `HAS_PARTY` | `LegalEntity` | An entity that signed the agreement; exactly two per agreement |
| `MasterAgreement` | `COVERS` | `LegalEntity` | An affiliate of the counterparty permitted to trade under the agreement |
| `MasterAgreement` | `SUPPORTED_BY` | `CreditSupportAgreement` | A credit support agreement collateralising the agreement's trades; none means uncollateralised |
| `LegalEntity` | `DIRECTLY_CONSOLIDATED_BY` | `LegalEntity` | The entity's reported direct accounting parent; at most one, forming corporate groups |
| `LegalEntity` | `INCORPORATED_IN` | `Jurisdiction` | The jurisdiction the entity is incorporated in; exactly one |
