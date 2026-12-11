# Credit Risk: Guarantees, Ratings and Default Contagion

Follow one borrower's default through its corporate group and the guarantees it gave into the portfolios that hold the debt, and find circular guarantees, connected counterparties and ratings that rest on a weakening guarantor.

## Overview

### Corporate credit risk

Credit risk teams at banks, asset managers and insurers decide how much exposure they can carry to each borrower and each group of related borrowers. Large-exposures reporting under the Basel framework asks banks to treat counterparties as one risk when one controls another or when one's failure would bring down the other — and a guarantee is the classic case. Fixed-income portfolio managers and insurers' investment teams ask the same question from the other side: if this issuer defaults, which of our holdings are hit?

The hard part is that credit support crosses the lines a list of obligors draws. A parent guarantees its finance subsidiary's notes, and sometimes the bonds of a company it does not consolidate. A bank writes a letter of credit behind a municipal bond; a bond insurer wraps another. Three companies guarantee each other's debt in a loop, so the support looks real until one of them fails. A bond keeps its investment-grade rating because of a guarantee long after the guarantor itself has gone on credit watch.

The reference ontology is adapted from the credit ontologies of the Financial Industry Business Ontology (FIBO), the open, governed vocabulary of financial concepts maintained by the EDM Council, so the terms match those many institutions already use.

### What it helps with

The questions below each depend on following connections — between group members, guarantors and the bonds they support, agencies and their ratings, and funds and their holdings.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| If this company defaults, which bonds and which portfolios are hit? | Walks down the defaulter's group and out along every guarantee it or its subsidiaries gave, including support for debt outside the group, and lists the funds holding each security reached |
| How much of each portfolio does one default touch? | Rolls the reached securities up by fund, counting each once, and separates what is booked against another issuer but fails with this one through a guarantee |
| Do any guarantees loop back on themselves? | Finds chains of guarantees that return to where they started, the illusory support that fails all at once |
| Which counterparties form one connected group for a large-exposure limit? | Builds the group around a counterparty from consolidation and guarantees, with the chain that brings each member in and the group's total exposure |
| Which investment-grade ratings rest on a guarantor that is weakening? | Matches guaranteed bonds whose issuer has no investment-grade rating of its own to guarantors on credit watch downgrade or already below investment grade |
| Which bonds have split ratings at the investment-grade line? | Compares agencies' ratings on a common investment-grade yardstick, whatever scale each uses |
| Which portfolios hold debt of obligors with recent credit events? | Starts from bankruptcies, missed payments and other credit events and follows them to the securities the obligor issued or guaranteed |

## Ontology

Legal entities sit at the centre: they issue securities, consolidate one another in corporate groups, give guarantees, carry ratings and assign them. A guarantee is its own node, joined to the one security it covers and to each guarantor, so a security can carry several guarantees in order of priority. Ratings and credit events each point at either a legal entity or a security, and funds hold securities.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `LegalEntity` | An organisation in a chain of credit risk: issuer and obligor, consolidating parent, guarantor, bank writing a letter of credit, bond insurer or credit rating agency. Roles are relationships, so one entity can play several |
| `Security` | A tradable instrument issued by one legal entity — corporate and municipal bonds, and the shares of the groups that issue them |
| `Guarantee` | An undertaking by one or more guarantors to meet a security's payments, in full or in part, if the issuer does not |
| `Rating` | One agency's current opinion of the creditworthiness of one obligor or one debt security, on that agency's scale |
| `CreditEvent` | A sudden change in an obligor's credit standing, recorded against the entity or against one of its securities |
| `Fund` | A pooled investment vehicle or investment portfolio whose positions carry the exposure |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `LegalEntity` | `entityId` | String | Identifier of the entity, unique and stable; distinct from the LEI |
| `LegalEntity` | `name` | String | Registered legal name, with its legal-form suffix |
| `LegalEntity` | `lei` | String | ISO 17442 Legal Entity Identifier, 20 characters ending in two check digits; empty when the entity has none |
| `Security` | `securityId` | String | Internal identifier of the security, unique and stable |
| `Security` | `name` | String | Issuer short name plus instrument description |
| `Security` | `securityType` | String | Kind of security, from FIBO's labels: common share, preferred share, depositary receipt, corporate, government or municipal bond, convertible bond, asset- or mortgage-backed security, money market instrument, fund unit |
| `Security` | `currency` | String | Currency of denomination, ISO 4217 code |
| `Security` | `faceAmountOutstanding` | Float | Principal outstanding, in whole units of the security's currency; debt only |
| `Security` | `maturityDate` | Date and time | Date the principal falls due; empty for shares and perpetual instruments |
| `Security` | `seniority` | String | Rank of a debt claim in liquidation: senior secured, senior unsecured, subordinated or junior subordinated |
| `Guarantee` | `guaranteeId` | String | Identifier of the guarantee, unique and stable |
| `Guarantee` | `guaranteeType` | String | Guaranty (usually a parent for a subsidiary), letter of credit guaranty (a bank's standby letter of credit), insurance-backed guaranty (a bond insurer's policy, or wrap) or joint guaranty (several guarantors, each liable for the whole) |
| `Guarantee` | `coveragePct` | Float | Share of the security's scheduled principal and interest covered, 0–100; 100 is a full and unconditional guarantee |
| `Guarantee` | `priorityLevel` | Integer | Order in which the guarantees on one security are called, 1 first |
| `Rating` | `ratingId` | String | Identifier of the rating, unique and stable |
| `Rating` | `ratingValue` | String | Rating symbol on the agency's scale (AAA to D, or Aaa to C, with modifiers); not comparable as text across scales |
| `Rating` | `investmentGrade` | Boolean | True when the rating is BBB- or Baa3 and above; the common yardstick across agencies |
| `Rating` | `watchStatus` | String | Credit watch downgrade, credit watch upgrade or none |
| `Rating` | `ratingDate` | Date and time | Date the agency last assigned, affirmed or placed the rating on watch |
| `CreditEvent` | `eventId` | String | Identifier of the event, unique and stable |
| `CreditEvent` | `eventType` | String | FIBO credit-event label: on an entity, bankruptcy, filing for bankruptcy, moratorium or downgrade; on a security, failure to pay (interest or principal), obligation default, acceleration or restructuring, repudiation, maturity extension, write-down or distressed ratings downgrade |
| `CreditEvent` | `eventDate` | Date and time | Date the event occurred |
| `Fund` | `fundId` | String | Identifier of the fund, unique and stable |
| `Fund` | `name` | String | Name of the fund |
| `Fund` | `fundType` | String | Mutual fund, exchange-traded fund, closed-end investment, hedge fund, fund of funds or pension fund |
| `Fund` | `baseCurrency` | String | Currency the fund reports net assets and holding values in, ISO 4217 code |
| `Fund` | `reportingDate` | Date and time | Date of the holdings snapshot |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `ISSUED_BY` | `Security` → `LegalEntity` | The security's issuer, the obligor for a bond; exactly one per security |
| `DIRECTLY_CONSOLIDATED_BY` | `LegalEntity` → `LegalEntity` | The entity's reported direct accounting parent, as in LEI records; at most one per entity |
| `GUARANTEED_BY` | `Guarantee` → `LegalEntity` | The guarantor who must pay if the issuer does not; one or more per guarantee, two or more for a joint guaranty |
| `COVERS` | `Guarantee` → `Security` | The security the guarantee supports; exactly one per guarantee, while a security may carry several |
| `RATES` | `Rating` → `Security` | An instrument rating of this security, reflecting its seniority and any guarantee; a rating rates a security or an entity, never both |
| `RATES` | `Rating` → `LegalEntity` | An issuer rating of this entity's overall capacity to pay, by which a guarantor's strength is judged |
| `ASSIGNED_BY` | `Rating` → `LegalEntity` | The credit rating agency that assigned the rating; exactly one per rating |
| `AFFECTS` | `CreditEvent` → `LegalEntity` | An entity-specific event, such as a bankruptcy filing, that touches everything the entity issued or guaranteed |
| `AFFECTS` | `CreditEvent` → `Security` | An obligation-specific event on one security, such as a missed coupon; its issuer is the obligor in difficulty |
| `HOLDS` | `Fund` → `Security` | The fund's position in the security at its reporting date |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `HOLDS` | `weightPct` | Float | Position's market value as a percentage of the fund's net assets, 0–100 |
| `HOLDS` | `marketValue` | Float | Position's market value, in the fund's base currency |
