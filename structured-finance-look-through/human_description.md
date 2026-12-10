# Structured Finance: Pool and Tranche Look-through

Follow a securitisation tranche down through its deal, its collateral pools and any CDO layers to the loans and properties that really back it, and see the regional, servicer and double-pledging risks that sit several layers below a holding. The reference ontology is adapted from the pool-backed securities part of the Securities domain of the EDM Council's Financial Industry Business Ontology (FIBO).

## Overview

### The industry

**Securitisation** turns pools of loans into tradable securities. A lender sells mortgages, auto loans or corporate loans into a trust; the trust issues several classes of notes, called **tranches**, and the cash collected on the loans pays them in order of seniority. The most junior tranche absorbs the first losses, so each tranche's position in the stack, its **attachment and detachment points**, says how much of the pool can be lost before it is hit.

Deals come in families: residential mortgage-backed securities (**RMBS**), asset-backed securities (**ABS**) on auto loans, credit cards or student loans, and collateralised loan obligations (**CLOs**) on corporate loans. A collateralised debt obligation (**CDO**) goes one step further: its pool holds tranches of other deals, and a **CDO squared** holds tranches of other CDOs. The loans behind a CDO-squared note can sit two or three deals down.

That layering is what makes the risk hard to see:

- **A regional downturn** reaches investors who hold no mortgages from that region directly, only CDO notes that hold mezzanine tranches of deals that do.
- **One servicer** can collect the payments on a large share of the loans beneath a portfolio that looks diversified by deal.
- **Pools change over time.** Loans pay off, are repurchased or substituted, and CDO managers buy and sell tranches, so only the live collateral counts, and a loan can by mistake end up backing two deals at once.

Trustees, investors and risk teams answer these questions from loan tapes and servicer reports, deal by deal. Following the connections answers them across deals.

### What it helps with

The reference ontology connects tranches, deals, pools, loans, properties, the organisations in each role and the funds holding the tranches, so these questions become a walk through the connections.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| "What are this deal's tranches, in order, and how much protection does each have?" | Each tranche links to its deal with its payment priority, attachment and detachment points, so the capital structure can be laid out and checked for gaps |
| "What does this CDO note actually own?" | A CDO's pool links to the tranches it holds, and each of those to its own deal and pools, so the walk can be repeated layer by layer down to the loans |
| "Is any loan backing two deals at once?" | Pool membership carries inclusion and removal dates, so a loan live in two pools stands out, and a loan that was repurchased and resold does not |
| "Which funds are exposed to delinquent mortgages in one state?" | Loans link to the properties securing them, so the walk can start from troubled loans in a region and climb through pools, deals and CDO layers to every fund holding an exposed tranche |
| "Which servicers stand behind the loans under this fund?" | Loans link to their servicer, so every loan beneath a fund's holdings, through any CDO layer, can be counted once and grouped by servicer |
| "Who manages and who is trustee of this deal?" | Collateral managers and trustees are organisations linked to the deal, alongside the originators and servicers of its loans |

## Ontology

The reference ontology centres on the **deal**. A deal issues **securities** (its tranches) and is backed by one or more **pools**. A pool contains **loans**, or, for a CDO, other deals' tranches, each with the dates it joined and left. A mortgage loan is secured by a **property**. **Legal entities** originate and service loans, manage CDO and CLO collateral, and act as trustees. **Funds** hold tranches.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Deal` | A securitisation transaction: a vehicle that issues tranches on a closing date and passes the cash flows and losses of its pools to them in order of seniority |
| `Pool` | A pool of debt instruments held as collateral for one deal: loans, or other deals' tranches for a CDO, each in the pool between an inclusion and a removal date |
| `Security` | A tradable financial instrument; here, a tranche: one class of a deal's notes, with its own seniority, coupon and slice of the losses |
| `Loan` | A loan held as collateral in a pool — a residential mortgage, an auto loan or a corporate loan — with its original principal and a snapshot of balance and status |
| `Property` | A residential property pledged as collateral for a mortgage loan; its location is what regional exposure is measured by |
| `LegalEntity` | An organisation that originates or services a pool's loans, manages a CLO's or CDO's collateral, or acts as a deal's trustee |
| `Fund` | A pooled investment vehicle — mutual, exchange-traded, closed-end, hedge, fund of funds or pension fund — whose holdings here are tranches |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Deal` | `dealId` | STRING | Identifier of the deal, unique and stable |
| `Deal` | `name` | STRING | Name of the deal as marketed: the issuing vehicle's shelf name, year and series |
| `Deal` | `dealType` | STRING | Kind of securitisation, named by what its pools hold: RMBS, CMBS, auto ABS, credit card ABS, student loan ABS, home equity ABS, other ABS, CLO, CBO, ABS CDO or CDO squared |
| `Deal` | `closingDate` | ZONED DATETIME | Date the deal closed and its tranches were issued |
| `Pool` | `poolId` | STRING | Identifier of the pool, unique and stable |
| `Pool` | `name` | STRING | Name of the pool: the deal's name and the loan group it describes |
| `Pool` | `poolType` | STRING | Kind of pool by what it holds, using FIBO's labels: mortgage, home equity line of credit, auto debt, credit card account, student loan, loan, bond, MBS, cash ABS or CDO pool |
| `Security` | `securityId` | STRING | Internal identifier of the security; market identifiers such as ISIN and CUSIP are kept separately |
| `Security` | `name` | STRING | Issuer short name plus instrument description |
| `Security` | `securityType` | STRING | Kind of security using FIBO's labels; tranches are asset-backed or mortgage-backed securities |
| `Security` | `currency` | STRING | Currency of the face amount and coupon, as an ISO 4217 code |
| `Security` | `couponRate` | FLOAT | Annual interest rate as a percentage of face value; empty for a residual or equity tranche |
| `Security` | `faceAmountOutstanding` | FLOAT | Principal outstanding, in whole units of the currency |
| `Security` | `attachmentPoint` | FLOAT | Percentage of the deal's collateral at closing that losses must exceed before the tranche is hit; 0 for the most junior |
| `Security` | `detachmentPoint` | FLOAT | Percentage of the deal's collateral at closing at which losses wipe the tranche out; 100 for the most senior |
| `Loan` | `loanId` | STRING | Identifier of the loan |
| `Loan` | `principalAmount` | FLOAT | Original principal advanced, in US dollars |
| `Loan` | `currentBalance` | FLOAT | Outstanding principal in US dollars at the snapshot date; zero once paid in full |
| `Loan` | `balanceAsOfDate` | ZONED DATETIME | Date of the servicer's snapshot of balance and status |
| `Loan` | `status` | STRING | Servicer-reported status: current, delinquent (30 to 89 days past due), in default (90 days or more) or paid in full |
| `Property` | `propertyId` | STRING | Identifier of the property |
| `Property` | `city` | STRING | City in which the property lies |
| `Property` | `state` | STRING | US state, as its two-letter postal code |
| `LegalEntity` | `entityId` | STRING | Identifier of the organisation, unique and stable; distinct from the LEI |
| `LegalEntity` | `name` | STRING | Registered legal name, with its legal-form suffix |
| `LegalEntity` | `lei` | STRING | ISO 17442 Legal Entity Identifier (20 characters); empty when the organisation has none |
| `Fund` | `fundId` | STRING | Identifier of the fund, unique and stable |
| `Fund` | `name` | STRING | Name of the fund |
| `Fund` | `fundType` | STRING | Kind of fund: mutual fund, exchange-traded fund, closed-end investment, hedge fund, fund of funds or pension fund |
| `Fund` | `baseCurrency` | STRING | Currency the fund reports in, as an ISO 4217 code |
| `Fund` | `reportingDate` | ZONED DATETIME | Date of the holdings snapshot |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `TRANCHE_OF` | `Security` → `Deal` | The tranche is one class of the deal's notes. At most one deal per security; every deal issues at least one tranche |
| `BACKED_BY` | `Deal` → `Pool` | The pool whose collections pay the deal's tranches and whose losses fall on them. At least one per deal; each pool backs exactly one deal |
| `CONTAINS` | `Pool` → `Loan` | The loan is collateral in the pool between its inclusion and removal dates. A loan should be live in at most one pool; one live in two deals' pools is double pledged |
| `CONTAINS` | `Pool` → `Security` | Another deal's tranche is collateral in a CDO's pool. Following these links down is look-through; a tranche can sit in several CDO pools or none |
| `SECURED_BY` | `Loan` → `Property` | The loan is secured by a lien on the property. At most one per loan, none for auto and corporate loans |
| `SERVICED_BY` | `Loan` → `LegalEntity` | The organisation that collects payments and manages delinquency on the loan; for a corporate loan in a CLO, the administrative agent. Exactly one per loan |
| `ORIGINATED_BY` | `Loan` → `LegalEntity` | The organisation that made or arranged the loan before it was sold into the securitisation. Exactly one per loan |
| `HOLDS` | `Fund` → `Security` | A position the fund holds at its reporting date |
| `MANAGED_BY` | `Deal` → `LegalEntity` | The collateral manager that buys and sells a CLO's or CDO's pool constituents. At most one per deal; static deals have none |
| `TRUSTEE_OF` | `LegalEntity` → `Deal` | The organisation that holds the collateral for the tranche holders and enforces the deal's terms. Exactly one per deal |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `TRANCHE_OF` | `priority` | INTEGER | The tranche's rank in the order of payment, 1 for the most senior; tranches ranking equally share a number |
| `CONTAINS` (both pairs) | `inclusionDate` | ZONED DATETIME | Date the loan or tranche joined the pool: the cut-off or closing date, or a later purchase or substitution |
| `CONTAINS` (both pairs) | `removalDate` | ZONED DATETIME | Date it left the pool — paid off, repurchased, substituted or sold; empty while it is still live collateral |
| `HOLDS` | `weightPct` | FLOAT | Market value of the position as a percentage (0–100) of the fund's total net assets |
| `HOLDS` | `marketValue` | FLOAT | Market value of the position, in whole units of the fund's base currency |
