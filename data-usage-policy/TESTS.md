# Data Usage Policy — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all eighteen CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the five node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Policy.name`, `Policy.kind`, `Rule.kind`, `Rule.action`, `Asset.name`, `Asset.kind`, `Party.name`, `Party.kind`, `Constraint.leftOperand`, `Constraint.operator`, `Constraint.rightOperand` and `HAS_REFINEMENT.appliesTo`; note whether Import creates existence constraints for them.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261211, standard library only). Every figure below was derived from the CSVs by an independent script (`expected.py`), which re-implements the queries' semantics from the CSVs alone, and checked against the queries on a local Relate store.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Policy` | 151 (kind: agreement 69, set 62, offer 11, request 5, ticket 2, privacy 1, assertion 1; conflict: prohibit 38, perm 24, not set 89) |
| `Rule` | 639 (permission 330, prohibition 69, duty 240; 88 duties are obligations held by a policy, and 152 duties are pre-conditions, remedies or consequences held by no policy) |
| `Asset` | 800 (740 assets and 60 collections: 1 catalogue, 8 data domains, 48 data products, 3 classifications) |
| `Party` | 300 (262 parties: 240 persons, 8 service accounts, 14 partner organisations; 38 collections: 1 organisation, 8 departments, 25 teams, 4 segments) |
| `Constraint` | 305 (left operands: purpose 131, dateTime 96, payAmount 22, delayPeriod 20, spatial 13, elapsedTime 13, systemDevice 7, count 2, fileFormat 1; operators: eq 174, lteq 130, gteq 1) |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `INHERITS_FROM` (Policy → Policy) | 139 | `policy_inheritance.csv` |
| `HAS_RULE` (Policy → Rule) | 487 | `policy_rules.csv` |
| `ASSIGNER` (Policy → Party) | 151 | `policy_assigners.csv` (every policy has one) |
| `ASSIGNEE` (Policy → Party) | 76 | `policy_assignees.csv` (every agreement, request, privacy policy and assertion) |
| `ASSIGNEE` (Rule → Party) | 271 | `rule_assignees.csv` |
| `TARGETS` (Rule → Asset) | 513 | `rule_targets.csv` (every permission and prohibition, and 114 duties) |
| `HAS_DUTY` (Rule → Rule) | 69 | `rule_duties.csv` |
| `HAS_REMEDY` (Rule → Rule) | 67 | `rule_remedies.csv` |
| `HAS_CONSEQUENCE` (Rule → Rule) | 16 | `duty_consequences.csv` |
| `HAS_CONSTRAINT` (Rule → Constraint) | 262 | `rule_constraints.csv` |
| `HAS_REFINEMENT` (Rule → Constraint) | 43 | `rule_refinements.csv` (appliesTo: action 29, assignee 13, target 1) |
| `PART_OF` (Asset → Asset) | 1027 | `asset_membership.csv` |
| `MEMBER_OF` (Party → Party) | 337 | `party_membership.csv` |

Identifiers are `POL-0001` to `POL-0151`, `RUL-0001` to `RUL-0639`, `AST-0001` to `AST-0800`, `PTY-0001` to `PTY-0300` and `CON-0001` to `CON-0305`. Rule and constraint identifiers are assigned in shuffled order, so seeded rules are not grouped together. The deepest chains are three `MEMBER_OF` steps (person → team → department → All staff), three `PART_OF` steps (asset → data product → data domain → All enterprise data) and four `INHERITS_FROM` steps (marketplace licence → offer → product policy → domain terms → Enterprise data baseline), all within the queries' five-step bound.

### How the data was generated

One fictional organisation: eight departments of three teams each plus a data governance office, four segments (Contractors, Data stewards, Research partners, Marketplace customers), 240 people, eight service accounts and fourteen partner organisations. Its data catalogue has eight data domains of six data products each, three classification collections (Personal data, Confidential financials, Licensed third-party data) and fifteen or sixteen leaf assets per product; a leaf sits in its product and, where it holds such data, in one or more classifications. Policies form a three-level backbone, Enterprise data baseline (prohibit) → eight domain terms → 48 product policies, with standalone sets, agreements, offers, requests, tickets, a privacy policy and an assertion around it. All names are invented.

**Seeded patterns.**

- **S1, three routes to one permission.** Ines Moreau (`PTY-0132`), a person in the Churn modelling team (under Data Science department, under All staff) and in the Data stewards segment, may read Customer churn features (`AST-0271`, a feature set in the Customer 360 product and in Personal data) by exactly three routes:
  - R1, 4 hops: permission read `RUL-0094` in Customer 360 product policy, addressed to the Churn modelling team, targets Customer 360 (duty: attribute).
  - R3, 4 hops: permission read `RUL-0484` in Data stewardship terms, addressed to Data stewards, targets Personal data (condition: purpose eq regulatory reporting).
  - R2, 8 hops: the agreement Data Science access to customer data (`POL-0094`, policy-level assignee Data Science department) inherits Customer data domain terms, whose permission read `RUL-0040` names no assignee and targets Customer data domain (condition: purpose eq analytics).
  - Near misses: read on Customer 360 addressed to the Pricing science team (`RUL-0527`), a team Ines is not in; read on Customer interactions addressed to the Churn modelling team (the asset is not in that product); derive on Customer 360 addressed to the Churn modelling team (another action); the request Churn modelling request for Customer 360, whose policy-level assignee is her team (requests grant nothing); the domain read `RUL-0009` addressed to Customer Service department, which the Data Science agreement inherits but which keeps its own assignee; and the Churn model training agreement, addressed to a service account in her team rather than to a collection she belongs to.
- **S2, four collisions, four outcomes.** Tomas Brandt (`PTY-0238`), a person in the Campaign analytics team (under Marketing department, under All staff) and in the Contractors segment, holds exactly four colliding permission–prohibition pairs:
  - distribute: Campaign audience sharing terms (perm) permits `RUL-0356` on Campaign audiences to his team; Third-party data licence terms (perm) prohibits `RUL-0459` on Licensed third-party data to Marketing department. Overlap: 2 assets. Strategies in force: perm only, so the permission prevails.
  - distribute: the same permission against Enterprise data baseline's (prohibit) prohibition `RUL-0330` on Personal data to Contractors. Overlap: 4 assets. Strategies perm and prohibit: void.
  - reproduce: Marketing data domain terms (prohibit, inheriting the prohibit baseline) permits `RUL-0202` on Marketing data domain to Marketing department; the baseline prohibits `RUL-0133` on Personal data to Contractors. Overlap: 15 assets. Prohibit only: the prohibition prevails.
  - aggregate: Campaign measurement agreement (no strategy, policy-level assignee his team) inherits Ad measurement terms (no strategy), whose unassigned permission `RUL-0104` targets Campaign performance; Data minimisation rules (no strategy) prohibits `RUL-0401` on Personal data to All staff. Overlap: 3 assets. No strategy anywhere counts as invalid: void.
  - Near misses: a prohibition on derive for Campaign audiences to Contractors (no derive permission reaches him); a prohibition on distribute for Campaign audiences to the Brand insights team (not his team); a request by his team to sell Campaign audiences, which would collide with the baseline's sell prohibition to All staff if requests granted anything.
- **S3, the policies built on one policy.** Customer data domain terms (`POL-0017`, prohibit) is inherited by six product policies and two agreements directly; by nine agreements and offers at two levels, including Service quality review agreement through two parents (Customer 360 product policy and Customer interactions product policy); and by Marketplace licence for Customer 360 at three levels, through the Customer 360 marketplace offer. Customer interactions product policy sets perm, so every policy below it has strategies perm and prohibit in force. Near misses: Marketing data domain terms (a sibling that inherits the same baseline), Enterprise data baseline (its parent), and Campaign enrichment agreement, which reads Customer segments but inherits only Marketing data domain terms.
- **S4, a duty chain.** The distribute permission `RUL-0356` in Campaign audience sharing terms carries two conditions (purpose eq marketing, dateTime lteq 2027-06-30), refinements on its assignee collection (spatial eq EU) and target collection (fileFormat eq parquet), duties to attribute and to inform (delayPeriod lteq P7D), and a consequence of the inform duty: compensate, refined by payAmount eq 500.00 EUR.

**Background.** Every product policy grants read to the owning team and, at random, derive, aggregate to another team (with a purpose and sometimes a regional refinement), time-limited read, display of the product dashboard to the owning department, prohibitions on modify and on distribution to research partners, an unassigned use permission and review obligations. Service accounts and thirty individual people get leaf-level grants. 47 internal sharing agreements, six research agreements, ten marketplace offers with the agreements taken up from them, three more requests, two trial tickets (no assignee, as ODRL requires), the Employee data privacy notice and one assertion complete the estate. Background grants never go to the Churn modelling team or the Campaign analytics team, and people data is never shared outside the People department, so the seeded patterns keep their exact shape.

**Background noise.** Besides Tomas Brandt, 100 of the 240 people hold between one and three colliding pairs: across all of them, 132 pairs set an aggregate permission against Data minimisation rules, 14 set distribute against Third-party data licence terms (other members of the Campaign analytics team), 6 set read against the contractors' prohibition in Payroll records product policy, and 4 more set a contractor's permission against the baseline. Only Tomas Brandt holds four. 117 people can read Customer churn features by at least one route and 14, Ines Moreau included, by three or more, so S1 is distinguished by its routes rather than by being the only reader.

## Policy estate summary

**Parameters:** none

**Invariant:** one row per combination of `kind` and conflict strategy present in the data; `policies` sums to 151 and `ownRules` to 487; offers and tickets have `withAssignee` 0, and every agreement has `withAssignee` equal to `policies`.

**Expected:** 13 rows, in order (kind, conflict: policies, inheriting, withAssignee, ownRules): agreement, not set: 35, 35, 35, 66; agreement, perm: 11, 11, 11, 25; agreement, prohibit: 23, 23, 23, 54; assertion, not set: 1, 0, 1, 1; offer, not set: 3, 3, 0, 7; offer, perm: 5, 5, 0, 13; offer, prohibit: 3, 3, 0, 8; privacy, prohibit: 1, 0, 1, 1; request, not set: 5, 0, 5, 5; set, not set: 43, 40, 0, 218; set, perm: 8, 6, 0, 36; set, prohibit: 11, 10, 0, 51; ticket, not set: 2, 2, 0, 2.

**Sensitivity:** a policy with an empty conflict cell is reported as `not set`; a policy missing from `policies.csv` drops out of every row.

## Policy overview

**Parameters:** `$policyId = 'POL-0094'`

**Invariant:** returns exactly the rules held by the policy and by every policy it inherits from, each once, at its nearest level; a rule with its own assignee reports it with assigneeFrom `rule`, and every other rule reports the policy's own policy-level assignee with assigneeFrom `policy`.

**Expected:** 8 rows for Data Science access to customer data. levelsUp 0: `RUL-0437` duty delete on Customer data domain, assignee Data Science department (policy), 1 condition. levelsUp 1, Customer data domain terms: `RUL-0078` duty reviewPolicy on Customer data domain, Data Science department (policy); `RUL-0009` permission read on Customer data domain, Customer Service department (rule); `RUL-0040` permission read on Customer data domain, Data Science department (policy), 1 condition. levelsUp 2, Enterprise data baseline: `RUL-0339` duty reviewPolicy on All enterprise data, Data Science department (policy); `RUL-0330` prohibition distribute on Personal data, Contractors (rule), 2 duties and remedies; `RUL-0133` prohibition reproduce on Personal data, Contractors (rule), 1; `RUL-0433` prohibition sell on All enterprise data, All staff (rule), 1. No row has refinements.

**Sensitivity:** `$policyId = 'POL-0145'` (Service quality review agreement, which inherits from two product policies) returns 16 rows and lists each rule of Customer data domain terms once, at levelsUp 2, although two inheritance routes reach it. An unknown identifier returns no rows.

## Rules that apply to an asset

**Parameters:** `$assetId = 'AST-0271'`

**Invariant:** returns exactly the rules held by a policy whose target is the asset or a collection the asset is in, at most five levels up; each rule once, at its nearest level; duties held by no policy never appear; policyAssigneeCount is 0 for every rule with its own assignee.

**Expected:** 21 rows for Customer churn features. levelsUp 0, through the asset itself: `RUL-0529` permission derive in Churn model training agreement (1 policy-level assignee: Churn model training pipeline). levelsUp 1, through Customer 360: `RUL-0119` duty delete (Marketplace licence for Customer 360), `RUL-0598` permission derive (Churn modelling team), `RUL-0094` read (Churn modelling team), `RUL-0282` read (request; Churn modelling team via the request), `RUL-0527` read (Pricing science team), `RUL-0586` read (Contact centre team), `RUL-0054` use (offer; Marketplace customer 02 (insurer) via Marketplace licence for Customer 360), `RUL-0005` prohibition distribute (Research partners), `RUL-0412` prohibition distribute (offer; the same marketplace licence); through Personal data: `RUL-0484` read (Data stewards), `RUL-0401` prohibition aggregate (All staff), `RUL-0330` prohibition distribute (Contractors), `RUL-0133` prohibition reproduce (Contractors). levelsUp 2, through Customer data domain: `RUL-0437` duty delete (Data Science department via its agreement), `RUL-0078` duty reviewPolicy (11 policy-level assignees), `RUL-0009` read (Customer Service department), `RUL-0040` read (11 policy-level assignees); through All enterprise data: `RUL-0339` duty reviewPolicy (68 policy-level assignees), `RUL-0097` permission annotate (Data stewards), `RUL-0433` prohibition sell (All staff). policyAssignees holds at most five entries, alphabetical: for `RUL-0040` they begin with Brand insights team via Brand insights access to Customer segments, then Churn model training pipeline via Churn model training agreement.

**Sensitivity:** `$assetId = 'AST-0317'` (Customer interactions quality metrics, in no classification) returns 12 rows, through Customer interactions, Customer data domain and All enterprise data only. An unknown identifier returns no rows.

## Why can this party do this?

**Parameters:** `$partyId = 'PTY-0132'`, `$assetId = 'AST-0271'`, `$action = 'read'`

**Invariant:** returns exactly the three S1 routes and no near miss: none through Pricing science team, Customer interactions, a derive permission, the request, `RUL-0009` or the Churn model training agreement. Every route starts at the party and ends at the asset; every policy named as grantingPolicy is neither an offer, a request nor an assertion.

**Expected:** 3 rows, by hops: (1) assignedThrough `rule`, grantingPolicy and definedIn Customer 360 product policy (set), `RUL-0094`, addressedTo Churn modelling team, targeted Customer 360, 4 hops, no conditions, duties [attribute]; route Ines Moreau → Churn modelling team ← `RUL-0094` → Customer 360 ← Customer churn features. (2) `rule`, Data stewardship terms (set), `RUL-0484`, Data stewards, Personal data, 4 hops, conditions [purpose eq regulatory reporting], no duties. (3) `policy`, grantingPolicy Data Science access to customer data (agreement), definedIn Customer data domain terms, `RUL-0040`, addressedTo Data Science department, targeted Customer data domain, 8 hops, conditions [purpose eq analytics]; route Ines Moreau → Churn modelling team → Data Science department ← Data Science access to customer data → Customer data domain terms → `RUL-0040` → Customer data domain ← Customer 360 ← Customer churn features.

**Sensitivity:** `$action = 'derive'` returns 1 row (`RUL-0598` through the Churn modelling team, 4 hops); `$action = 'use'` returns no rows, because the use permission sits in an offer. Removing the Data stewards membership leaves rows (1) and (3).

## Conditions, duties and remedies of a rule

**Parameters:** `$ruleId = 'RUL-0356'`

**Invariant:** the first row is the starting rule at step 0; every other row is reached from it by HAS_DUTY, HAS_REMEDY or HAS_CONSEQUENCE, at most two steps; a consequence row always follows a duty step.

**Expected:** 4 rows. Step 0, `rule`: `RUL-0356` permission distribute on Campaign audiences, conditions [dateTime lteq 2027-06-30, purpose eq marketing], refinements [assignee: spatial eq EU, target: fileFormat eq parquet]. Step 1, `rule > duty`: `RUL-0414` duty attribute, no conditions; `RUL-0622` duty inform, conditions [delayPeriod lteq P7D]. Step 2, `rule > duty > consequence`: `RUL-0455` duty compensate, refinements [action: payAmount eq 500.00 EUR]. Duties have no target.

**Sensitivity:** `$ruleId = 'RUL-0330'` (the baseline's distribute prohibition) returns 3 rows: the prohibition and two remedies, delete on Personal data and inform, each with chain `rule > remedy`.

## Conflicting rules for a party

**Parameters:** `$partyId = 'PTY-0238'`

**Invariant:** returns exactly the four S2 pairs; never the derive or Brand insights near misses and never a rule from a request; each row's permission and prohibition share the action; outcome follows strategies (one value decides, two or more give `void: no strategy agreed`).

**Expected:** 4 rows, in order:

| action | permit | permitPolicy | prohibit | prohibitPolicy | strategies | outcome | assetCount |
| ------ | ------ | ------------ | -------- | -------------- | ---------- | ------- | ---------- |
| distribute | `RUL-0356` | Campaign audience sharing terms | `RUL-0459` | Third-party data licence terms | [perm] | permission prevails | 2 |
| reproduce | `RUL-0202` | Marketing data domain terms | `RUL-0133` | Enterprise data baseline | [prohibit] | prohibition prevails | 15 |
| aggregate | `RUL-0104` | Campaign measurement agreement | `RUL-0401` | Data minimisation rules | [invalid] | void: invalid | 3 |
| distribute | `RUL-0356` | Campaign audience sharing terms | `RUL-0330` | Enterprise data baseline | [perm, prohibit] | void: no strategy agreed | 4 |

Assets: Lookalike audience segments and Purchased interest segments; the first five of the reproduce row by name are Campaign performance data extract, Campaign performance history table, Campaign performance raw events, Email subscriber audience, Lookalike audience segments; aggregate: the Campaign performance data extract, history table and raw events; last row: Email subscriber audience, Lookalike audience segments, Partner audience match table, Retargeting audience list. Each p holds two routes to the row's first asset: the aggregate permission's route runs Tomas Brandt → Campaign analytics team ← Campaign measurement agreement → Ad measurement terms → `RUL-0104` → Campaign performance ← Campaign performance data extract.

**Sensitivity:** `$partyId = 'PTY-0132'` (Ines Moreau, who is not a contractor and holds no colliding pair) returns no rows. Which of two equally short routes to an asset is shown in p is not fixed.

## Policies affected by a change to a policy

**Parameters:** `$policyId = 'POL-0017'`

**Invariant:** returns exactly the policies from which an INHERITS_FROM walk of one to five steps reaches the given policy, each once; never Marketing data domain terms, Enterprise data baseline or Campaign enrichment agreement; onCollision is `void` exactly where strategies holds more than one value.

**Expected:** 18 rows. levelsDown 1 (8): Customer 360 product policy, Customer feedback product policy, Customer identity product policy (own prohibit), Customer interactions product policy (own perm; strategies perm, prohibit; void), Customer segments product policy, Data Science access to customer data (agreement, own prohibit, assignee Data Science department), Forecasting lab access to Customer segments (agreement), Loyalty programme product policy (own prohibit). levelsDown 2 (9): Brand insights access to Customer segments (own perm; void), Churn model training agreement, Complaints analytics agreement (own prohibit; void, through Customer interactions), Customer 360 marketplace offer (offer, no assignee), Fraud analytics access to Customer identity, Marketing operations access to Loyalty programme, Payroll access to Customer feedback, Product analytics access to Customer identity, Service quality review agreement (2 routes; void). levelsDown 3 (1): Marketplace licence for Customer 360 (assignee Marketplace customer 02 (insurer)). Every row not marked void has strategies [prohibit] and onCollision prohibit; every row has 1 route except Service quality review agreement.

**Sensitivity:** `$policyId = 'POL-0016'` (Customer 360 product policy) returns 4 rows: Churn model training agreement, Customer 360 marketplace offer and Service quality review agreement at 1 level, Marketplace licence for Customer 360 at 2. Which of Service quality review agreement's two equally short routes is shown in p is not fixed.

## Review items

Each item names the element, what to check and what a pass looks like.

- `nodes.Policy.properties.name`: TODO(review): inferred description. Not an ODRL property. Check that the policy register used by the data-governance team has a title field; pass = a column exists to map here.
- `nodes.Asset.properties.name`: TODO(review): inferred description. Not an ODRL property. Check that the data catalogue exposes a display name for every asset and collection; pass = a column exists to map here.
- `nodes.Party.properties.name`: TODO(review): inferred description. Not an ODRL property. Check that the directory or party register exposes a display name; pass = a column exists to map here.
- `nodes.Asset.properties.assetType`: TODO(review): inferred description. The listed types are examples from data-governance practice, not ODRL. Check them against the catalogue's own asset types; pass = the examples are recognisable or are replaced with the catalogue's.
- `nodes.Party.properties.partyType`: TODO(review): inferred description. The listed types are examples, not ODRL. Check them against the organisation's party register; pass = the examples are recognisable or are replaced.
- `nodes.Constraint.properties.rightOperand`: TODO(review): inferred description. ODRL allows typed literals, IRIs and lists; this description stores all of them as text, with ISO 8601 dates and durations and `;` between set members. Check against how the policy tooling exports right operands; pass = the encoding matches or the description is changed to the tooling's encoding.
- `nodes.Constraint.properties.unit`: TODO(review): inferred description. ODRL's unit is a general IRI; this description says ISO 4217 currency codes for payAmount. Check with the policy tooling; pass = ISO 4217 codes are what it emits for payment constraints.
- `nodes.Policy.properties.conflict`: TODO(review): inferred description. How strategies combine across two separate policies (a permission from one, a prohibition from another) is this package's reading of ODRL's inheritance and conflict sections: a chain with no strategy counts as invalid, and two different strategies in force void the collision. Check with a licensing or rights specialist against section 2.10 of the ODRL Information Model; pass = they agree, or Conflicting rules for a party is changed to their reading.
- `relationships.policyAssignee`: TODO(review): inferred description. A rule's own assignee is taken to override the policy-level assignee, where ODRL's compact-policy expansion would add the policy-level assignee to every rule. Check which reading the governance team uses; pass = they confirm precedence, or the `NOT EXISTS { (r)-[:ASSIGNEE]->(:Party) }` filters in Why can this party do this? and Conflicting rules for a party are removed.
- `relationships.ruleHasRefinement.properties.appliesTo`: TODO(review): inferred description. ODRL attaches a refinement to the action, or to a rule-specific asset or party collection; this flattens the location into one of action, target or assignee, so refinements on an assigner collection cannot be expressed. Check whether the policies in use refine assigners; pass = they do not.
- `relationships.policyHasRule`: TODO(review): inferred description. The `to.max_count: 1` says a rule belongs to at most one policy; ODRL itself lets several policies point at one rule. Check how the policy tooling exports shared rules; pass = it copies them per policy.
- `relationships.policyAssigner`: TODO(review): inferred description. The `from.max_count: 1` says a policy has one assigner; ODRL sets the assigner per rule. Check whether any policy in use has rules from several assigners; pass = none does.
- `nodes.Policy.aliases`: TODO(review): inferred description. "Usage policy" is common industry usage, not an ODRL term. Check it with a data-governance owner; pass = they recognise it as the same concept.
- `nodes.Asset.aliases`: TODO(review): inferred description. "Data asset" is common data-governance usage, not an ODRL term. Check it with a data-governance owner; pass = they recognise it as the same concept.
- Domain reviewer: TODO(review). No domain reviewer is named for this package. Assign one from data governance or licensing; pass = a named reviewer has signed off the review items above.
