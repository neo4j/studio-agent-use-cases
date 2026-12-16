# Data Usage Policy: Permissions, Prohibitions and Duties

See why a person, team or partner may use a data asset, where your own usage policies permit and prohibit the same thing, and which policies a change to a shared policy reaches, built on the W3C ODRL 2.2 policy model.

## Overview

### Data governance and usage rights

Organisations that share data internally and with partners write down who may do what with it: a baseline for the whole estate, terms for each data domain, policies for each data product, agreements with the teams and partners who use them, offers on a data marketplace, and duties that come with each grant, such as attributing the source, deleting a copy after a year or paying a fee. Data governance and data product owners, and the licensing and rights teams who negotiate with partners, have to keep these terms consistent and explain them.

The hard questions are about connections rather than single policies:

- Why may this person read this dataset? Through which team, which agreement, which inherited terms and which collection of data?
- Where do two of our policies permit and prohibit the same action for the same people on the same data, and which side wins?
- If we change the terms for a whole data domain, which product policies, agreements and offers change with them?
- What does a permission cost, and what is owed if a prohibition is broken or a duty is missed?

ODRL, the W3C's Open Digital Rights Language, gives these terms a common shape: policies made of permissions, prohibitions and duties about assets, addressed to parties, limited by constraints, inheriting from other policies, and declaring how conflicts are settled. The answers only appear when those pieces are followed as a network.

### What it helps with

The reference ontology connects policies to the rules they hold, the parties those rules reach and the assets they cover, so questions that span many steps become single questions.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| An access review asks why someone may use a dataset | Climbing from the person through the teams and groups they belong to, across the policies addressed to those groups and the policies those inherit from, down to the collection the dataset sits in, lists every route that grants the action, with its conditions and duties |
| Policies written by different owners contradict each other | Comparing every permission and prohibition that reaches one party, by action and asset, finds the collisions, and the conflict strategies of the policies involved say whether the permission wins, the prohibition wins or the policy is void |
| A shared policy is about to change | Walking inheritance downwards lists every policy built on it, through any number of levels, with the conflict strategies each will then carry |
| Nobody can say everything that governs one asset | Climbing from the asset through its product, domain and classifications gathers every rule aimed at any of them, and who each rule is addressed to |
| Duties and penalties are scattered across documents | Each rule links to the duties it requires first, the remedies owed after a breach and the consequences of a missed duty, with their conditions |
| Policies are inherited without anyone reading the whole | A policy's own rules and every inherited rule are listed together, with the level each comes from |

## Ontology

The reference ontology centres on the rule. A policy holds rules directly and can inherit every rule of other policies. Each rule is a permission, a prohibition or a duty about one action; it targets an asset and may be addressed to a party, and conditions and refinements limit it. Assets sit in collections such as data products, domains and classifications, and parties sit in collections such as teams, departments and segments, so a rule aimed at a collection reaches every member. Duties can hang off other rules as pre-conditions, remedies and consequences. Each node carries one label, and the ODRL subclass it represents is recorded as a property.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Policy` | A named body of usage rules, issued by one party and, for an agreement, privacy policy or request, addressed to another. It can inherit every rule of other policies and states how a collision between a permission and a prohibition is settled. Offers, requests and assertions grant nothing. |
| `Rule` | A single statement in a policy: a permission (an action may be done), a prohibition (it must not be done) or a duty (it must be done). A duty held directly by a policy is an obligation; other duties hang off a rule. |
| `Asset` | Something rules are about, such as a table, dataset, report, model or API, or a collection of them, such as a data product, a data domain or a classification. |
| `Party` | A person, team, department, organisation, service account or other group that issues rules or is addressed by them. |
| `Constraint` | A comparison that limits a rule, such as a purpose or an end date: a condition on the whole rule, or a refinement of its action, target or assignee. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Policy` | `policyId` | String | Unique, stable identifier of the policy (ODRL's uid) |
| `Policy` | `name` | String | Title of the policy as its owners refer to it; added, not an ODRL property |
| `Policy` | `kind` | String | ODRL policy subclass: set, offer, agreement, ticket, request, privacy or assertion. Offers, requests and assertions grant nothing; a ticket is granted to whoever holds it and names no assignee; a profile may add more kinds |
| `Policy` | `conflict` | String | Which rule wins when a permission and a prohibition collide: perm (the permission), prohibit (the prohibition) or invalid (the policy is void there). Empty means invalid; strategies inherited from parent policies also apply, and disagreeing strategies void the collision |
| `Rule` | `ruleId` | String | Unique, stable identifier of the rule |
| `Rule` | `kind` | String | permission, prohibition or duty; the part a duty plays follows from what links to it |
| `Rule` | `action` | String | The ODRL action the rule is about, such as read, derive, distribute or delete; compared exactly, without ODRL's hierarchy of actions |
| `Asset` | `assetId` | String | Unique, stable identifier of the asset |
| `Asset` | `name` | String | Name of the asset as people know it; added, not an ODRL property |
| `Asset` | `kind` | String | asset (a single asset) or collection (a collection of assets) |
| `Asset` | `assetType` | String | The sort of asset in the organisation's own catalogue terms, such as table, dataset, report, data product or classification; added, and an open list |
| `Party` | `partyId` | String | Unique, stable identifier of the party |
| `Party` | `name` | String | Name of the party as people know it; added, not an ODRL property |
| `Party` | `kind` | String | party (a single party) or collection (a group of parties) |
| `Party` | `partyType` | String | The sort of party in the organisation's own terms, such as person, service account, team, department or segment; added, and an open list |
| `Constraint` | `constraintId` | String | Unique, stable identifier of the constraint |
| `Constraint` | `leftOperand` | String | What is tested, as an ODRL left-operand term such as purpose, dateTime, spatial or payAmount |
| `Constraint` | `operator` | String | How the comparison is made, as an ODRL operator: equal, not equal, greater or less than (with or without equality), class and part tests, and set tests |
| `Constraint` | `rightOperand` | String | The value compared with, held as text: an ISO 8601 date or duration, a decimal number, or a term such as a purpose or region; set members separated by semicolons |
| `Constraint` | `unit` | String | Unit of the right operand when it is a quantity, such as an ISO 4217 currency code for a payment |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `INHERITS_FROM` | `Policy` → `Policy` | The first policy holds every rule of the second, and of the second's own parents, and is bound by their conflict strategies. A policy may have several parents; inheritance must not loop. |
| `HAS_RULE` | `Policy` → `Rule` | The policy holds the rule directly; a duty held this way is an obligation. Each rule belongs to at most one policy. |
| `ASSIGNER` | `Policy` → `Party` | The party that issues the policy's rules, usually the owner of the assets; at most one. |
| `ASSIGNEE` | `Policy` → `Party` | The party the policy is granted to or requested by. It applies to every rule the policy holds or inherits that names no assignee of its own. |
| `ASSIGNEE` | `Rule` → `Party` | The party the rule is addressed to; at most one. A rule addressed to a group reaches every member, and a rule's own assignee overrides a policy-level one. |
| `TARGETS` | `Rule` → `Asset` | The asset the rule is about; exactly one for a permission or prohibition, at most one for a duty. A rule on a collection reaches every member. |
| `HAS_DUTY` | `Rule` → `Rule` | A duty that must be met before a permission may be used, such as attributing the source or paying a fee. |
| `HAS_REMEDY` | `Rule` → `Rule` | A duty owed if a prohibition is broken, such as deleting a copy. A remedy has no consequence of its own. |
| `HAS_CONSEQUENCE` | `Rule` → `Rule` | A further duty owed if a duty is not met, such as paying a penalty. A chain from a permission is at most two steps long. |
| `HAS_CONSTRAINT` | `Rule` → `Constraint` | A condition on the whole rule; the rule applies only while all its conditions hold. |
| `HAS_REFINEMENT` | `Rule` → `Constraint` | A constraint that narrows one part of the rule: its action, its target collection or its assignee collection. |
| `PART_OF` | `Asset` → `Asset` | The asset is a member of the collection, such as a table in a data product or a dataset in a classification. Membership carries through nested collections. |
| `MEMBER_OF` | `Party` → `Party` | The party is a member of the collection, such as a person in a team or a team in a department. Membership carries through nested collections. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `HAS_REFINEMENT` | `appliesTo` | String | Which part of the rule the refinement narrows: action, target (the target collection) or assignee (the assignee collection); set on every refinement |
