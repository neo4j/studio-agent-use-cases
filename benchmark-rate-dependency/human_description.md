# Benchmark Rates: Contract Dependency and Fallbacks

Trace every loan, floating-rate note and swap leg to the interest rate benchmarks it rests on, directly, through rates calculated from other rates, or through its fallback provisions, and find the contracts a benchmark's cessation would leave with no working rate. The reference ontology is adapted from the interest rate benchmark concepts of the EDM Council's Financial Industry Business Ontology (FIBO).

## Overview

### The industry

Most floating-rate lending and borrowing pays interest at a **benchmark rate** plus a margin. A loan might pay a three-month term rate plus 2%; a floating-rate note resets each quarter against a compounded overnight rate; one leg of an interest rate swap pays whatever the benchmark fixes at. Each benchmark is published by an **administrator** under its own methodology, in one currency and usually for one **tenor** (overnight, one month, three months).

Benchmarks are not independent of each other:

- **Derived rates.** A compounded index is calculated from an overnight rate; thirty- and ninety-day averages from that index; forward-looking term rates from trading in derivatives on the overnight rate. A problem with the overnight rate reaches every rate built on it, even those published by other administrators.
- **Fallbacks.** When a benchmark stops being published, or is declared no longer representative of its market, contracts switch to a replacement rate named in their **fallback provision**, usually with a **spread adjustment** so the borrower pays roughly what they paid before. A provision can name a waterfall of replacements, tried in order.
- **Cessations.** The interbank offered rates that once underpinned most contracts have largely ceased. Contracts written without fallback language, or with a waterfall whose every step has itself ceased, are left with no working rate.

Treasury and asset-liability teams, benchmark-transition and legal operations teams, and model-risk functions need to answer dependency questions across loans, securities and derivatives together, and across the chains between rates. A rate field on each contract cannot answer them; following the connections can.

### What it helps with

The reference ontology connects rates to their administrators, to the rates they are calculated from, to the replacement rates in fallback provisions, and to the contracts and hedges that reference them, so these questions become a walk through the connections.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| "What is this rate, who publishes it, and what uses it?" | A rate links to its administrator, to the rates it is built from and that are built from it, to the fallback steps leaving it, and to every contract that references it |
| "Which rates in use are ceased, unrepresentative or due to cease?" | Each rate carries its status and its actual or announced cessation date, alongside a count of the contracts referencing it |
| "If this overnight rate had a problem, what else would it reach?" | Rates link to the rates they are calculated from, so every derived rate and the contracts on it can be found, with the chain that connects them |
| "What does this contract ultimately depend on?" | A contract links to its rate, and the rate's own sources and their administrators can be followed upstream |
| "Which contracts on a dead benchmark have no working fallback?" | Each contract names the fallback provision it follows, and the provision's steps can be walked from rate to rate until a live rate is found, or not |
| "Which contracts would be stranded if a particular rate ceased?" | Treating one rate and those derived from it as lost, a contract is stranded when no other live rate remains on its fallback walk |
| "Which hedges reference a different rate from the loan or note they hedge?" | A hedging trade links to the item it hedges, so the rates on its legs can be compared with the item's rate, tenor and currency |
| "How much of the book depends on a single administrator?" | Administrators link to their rates, and through derived rates to every dependent contract, so dependence can be totalled per administrator and currency |

## Ontology

The reference ontology centres on the **rate**. Each rate is published by one **legal entity**, its administrator, and can be calculated from other rates and named as a replacement in fallback provisions. **Loans**, **securities** and the floating **swap legs** of **trades** each reference one rate and name the fallback provision they follow. A trade booked as a hedge points to the loan or security it hedges.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Rate` | An interest rate benchmark that floating-rate contracts reset against: an overnight rate, an interbank offered rate, a term rate, a compounded index or average built from an overnight rate, a credit-sensitive rate or a lender's base rate |
| `LegalEntity` | A legal entity that administers interest rate benchmarks: it sets each rate's methodology, calculates it and publishes it |
| `Loan` | A floating-rate loan whose interest resets against a benchmark rate, with its outstanding balance and maturity |
| `Security` | A floating-rate debt security, such as a floating-rate note or an asset-backed note, whose coupon resets against a benchmark rate |
| `Trade` | One interest rate derivative transaction: an interest rate swap, an overnight index swap, a basis swap or a cross-currency swap |
| `SwapLeg` | One stream of payments in a swap: a fixed leg at a stated rate, or a floating leg that resets against a benchmark rate |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Rate` | `rateId` | STRING | Identifier of the rate, unique and stable |
| `Rate` | `name` | STRING | Name of the rate as its administrator publishes it, usually naming the currency and, for term rates, the tenor |
| `Rate` | `rateType` | STRING | Kind of rate: FIBO's overnight rate, interbank offered rate or base rate, or a term rate, compounded average, compounded index or credit-sensitive rate |
| `Rate` | `tenor` | STRING | Period the rate covers, such as overnight, one month or three months; empty for compounded indices and base rates |
| `Rate` | `currency` | STRING | Currency the rate is quoted for, as an ISO 4217 code |
| `Rate` | `status` | STRING | Whether the rate can still be used: active, non-representative (still published but no longer representative of its market) or ceased |
| `Rate` | `cessationDate` | ZONED DATETIME | Date publication stopped, or the announced date it will stop; empty when no cessation has been announced |
| `LegalEntity` | `entityId` | STRING | Identifier of the legal entity, unique and stable; distinct from the LEI |
| `LegalEntity` | `name` | STRING | Registered legal name, including its legal-form suffix |
| `LegalEntity` | `lei` | STRING | ISO 17442 Legal Entity Identifier, where the entity has one |
| `Loan` | `loanId` | STRING | Unique identifier for the loan |
| `Loan` | `currentBalance` | FLOAT | Outstanding principal in US dollars as of the balance date; zero once paid in full |
| `Loan` | `balanceAsOfDate` | ZONED DATETIME | Calendar date the balance snapshot was taken |
| `Loan` | `maturityDate` | ZONED DATETIME | Calendar date the final scheduled payment is due |
| `Security` | `securityId` | STRING | Internal identifier of the security, unique and stable; market identifiers are kept apart because they can be missing, change or collide |
| `Security` | `name` | STRING | Descriptive name: issuer short name plus instrument description |
| `Security` | `securityType` | STRING | Kind of security, using FIBO's labels, such as corporate bond, government bond or asset-backed security |
| `Security` | `currency` | STRING | Currency of denomination, as an ISO 4217 code |
| `Security` | `maturityDate` | ZONED DATETIME | Date the principal falls due for repayment |
| `Security` | `faceAmountOutstanding` | FLOAT | Principal amount of the issue outstanding, in the security's currency |
| `Trade` | `tradeId` | STRING | Internal trade reference from the booking system, unique and stable |
| `Trade` | `productType` | STRING | Kind of derivative, using FIBO's labels, such as interest rate swap, overnight index swap or basis swap |
| `Trade` | `notional` | FLOAT | Notional amount of the trade in its notional currency; for a cross-currency swap, that of its first leg |
| `Trade` | `notionalCurrency` | STRING | Currency of the notional amount, as an ISO 4217 code |
| `Trade` | `maturityDate` | ZONED DATETIME | Scheduled termination date of the trade |
| `SwapLeg` | `legId` | STRING | Identifier of the leg: its trade's identifier followed by the leg number |
| `SwapLeg` | `legType` | STRING | Whether the leg pays a fixed rate or a floating rate |
| `SwapLeg` | `payReceive` | STRING | Whether the user pays or receives this leg's payments |
| `SwapLeg` | `notional` | FLOAT | Notional amount of the leg in its own currency |
| `SwapLeg` | `currency` | STRING | Currency of the leg's notional and payments, as an ISO 4217 code |
| `SwapLeg` | `fixedRate` | FLOAT | Annual fixed rate of a fixed leg, as a percentage; empty on floating legs |

### Relationships

| From | Relationship | To | Meaning |
| ---- | ------------ | -- | ------- |
| `Rate` | `ADMINISTERED_BY` | `LegalEntity` | The administrator that publishes the rate; exactly one per rate |
| `Rate` | `DERIVED_FROM` | `Rate` | A rate this rate is calculated from; a rate can draw on several and feed many, and the chains never loop |
| `Rate` | `FALLS_BACK_TO` | `Rate` | One step of a fallback provision: the rate contracts under that provision switch to when this one is no longer usable |
| `Trade` | `HAS_LEG` | `SwapLeg` | A leg of the swap; a swap has two or more, and every leg belongs to one trade |
| `SwapLeg` | `REFERENCES_RATE` | `Rate` | The rate a floating leg resets against; exactly one for a floating leg, none for a fixed leg |
| `Loan` | `REFERENCES_RATE` | `Rate` | The rate the loan's interest resets against; at most one per loan |
| `Security` | `REFERENCES_RATE` | `Rate` | The rate the security's coupon resets against; at most one per security |
| `Trade` | `HEDGES` | `Loan` | The loan the trade was booked to hedge; a trade hedges at most one item |
| `Trade` | `HEDGES` | `Security` | The security the trade was booked to hedge; a trade hedges at most one item |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `FALLS_BACK_TO` | `fallbackProvision` | STRING | The fallback provision, an industry protocol or a contract's own fallback language, that this step belongs to |
| `FALLS_BACK_TO` | `fallbackOrder` | INTEGER | The step's position in the provision's waterfall: first replacement, second, and so on |
| `FALLS_BACK_TO` | `spreadAdjustment` | FLOAT | Spread added to the replacement rate, in basis points, stated against the rate the provision was written for |
| `REFERENCES_RATE` | `fallbackProvision` | STRING | The fallback provision the contract follows if its rate stops being usable; empty when the contract has no fallback language |
