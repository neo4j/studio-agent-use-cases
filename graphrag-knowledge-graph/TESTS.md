# Knowledge Graph for GraphRAG — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.21+ database (Aura or local). No APOC, no GDS and no vector index is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all nineteen CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand. `chunks.csv` is the largest file, at about 1.2 MB.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the six node keys at the end of `QUERIES.cypher`. The reference ontology also flags `Chunk.index`, `Chunk.text` and `sourceChunk` on all eight extracted relationship types as required; Import creates an existence constraint for each.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261211, standard library only). Every count below was computed from the CSVs and observed in a Relate test-mode run of the same files; the two agree.

## Sample-data profile

The corpus is a fictional manufacturing group, Orlenvale Group, and its forty business units, with their staff, suppliers, partners, customers, products and programmes. All names (people, organisations, products, topics) are invented, and every chunk is one to three short synthetic sentences written by the generator; no real text is used. There are no embeddings.

### Counts

| Label | Nodes |
| ----- | ----- |
| `Document` | 200 (final 164, draft 18, superseded 18; pdf 126, markdown 64, inline_text 10) |
| `Chunk` | 6108 (7 to 76 per document, median 26; text 28 to 300 characters, median 110) |
| `Person` | 1364 |
| `Organization` | 403 |
| `Product` | 560 |
| `Topic` | 170 |

Entities: 2497 in all.

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `FROM_DOCUMENT` (Chunk → Document) | 6108 | `chunks.csv` |
| `NEXT_CHUNK` (Chunk → Chunk) | 5908 (6108 chunks less one last chunk per document) | `next_chunks.csv` |
| `FROM_CHUNK` (Person → Chunk) | 6317 | `person_mentions.csv` |
| `FROM_CHUNK` (Organization → Chunk) | 3807 | `organization_mentions.csv` |
| `FROM_CHUNK` (Product → Chunk) | 5518 | `product_mentions.csv` |
| `FROM_CHUNK` (Topic → Chunk) | 1343 | `topic_mentions.csv` |
| `WORKS_FOR` (Person → Organization) | 2289 statements of 1384 facts | `works_for.csv` |
| `WORKS_ON` (Person → Product) | 1955 statements of 1199 facts | `works_on.csv` |
| `SUPPLIES` (Organization → Product) | 1020 statements of 640 facts | `supplies.csv` |
| `COMPONENT_OF` (Product → Product) | 909 statements of 548 facts | `component_of.csv` |
| `AFFECTED_BY` (Product → Topic) | 685 statements of 405 facts | `affected_by.csv` |
| `RESPONSIBLE_FOR` (Person → Topic) | 565 statements of 340 facts | `responsible_for.csv` |
| `PARTNERS_WITH` (Organization → Organization) | 264 statements of 158 facts | `partners_with.csv` |
| `ACQUIRED` (Organization → Organization) | 35 statements of 22 facts (31 dated, 4 undated) | `acquired.csv` |

Extracted relationships: 7722 statements of 4696 distinct facts (type, from, to). Every fact is stated in one to three chunks; 2374 facts are stated more than once. Entity mentions: 16985. 156 chunks mention no entity.

Documents are dated 2021-01-10 to 2026-10-27 (`publishedDate`) and were all ingested on 2026-11-02 (`createdAt`). Document categories: product brief 34, quality report 28, project update 27, meeting notes 26, partner update 25, supplier review 20, press release 13, board minutes 12, operations review 9, strategy memo 6. Paths are `orlenvale/<unit>/<date>-<category>-<nnn>.<ext>`; the 40 group-level documents sit under `orlenvale/group/`.

The entry asked for about 200 documents, 6000 chunks, 2500 entities and 8000 extracted relationships; the counts above are within a few per cent of each.

**Chunk text.** Real chunks are usually hundreds to a few thousand characters. These are kept to one to three sentences (median 110 characters) so that `chunks.csv` stays near 1.2 MB and every extracted relationship can be checked by eye against the sentence it came from. Each statement's chunk names both its ends; filler sentences ("The discussion is summarised below.") pad some chunks, and some chunks co-mention two entities without stating anything about them.

### How the data was generated

**Background.** Forty business units, each with its own cluster: 26 staff who work for the unit, 7 external contacts who work for an outside organisation, 4 finished products, 10 components built into them, 5 suppliers, 2 partners, a customer and 4 topics. Each unit's documents state facts from its own cluster. Clusters are joined so that the graph is one connected whole, not forty islands: 40 shared suppliers each serve components in two neighbouring units, 20 people transfer between units (working for both), 10 group-wide topics affect products in several units, the Group acquired 14 units, and some units acquired suppliers. Every fact is stated in one to three chunks, so parallel statements of the same fact are everywhere, not only in the seeds.

**Seeded patterns.** All seeded documents are `final` unless stated.

- **S1, a multi-hop answer path through one organisation in two documents.** Annika Teverholm, a quality engineer, works for Calderra Optics, stated in D1 (`orlenvale/thermal-imaging/2025-03-14-supplier-review-017.pdf`, "Orlenvale Thermal Imaging supplier review, March 2025") and D3 (`orlenvale/thermal-imaging/2025-05-20-meeting-notes-018.md`, "Orlenvale Thermal Imaging meeting notes, May 2025"). Calderra Optics supplies the Veyra VX-90 gas analyser, stated only in D2 (`orlenvale/analytics/2025-04-10-product-brief-097.pdf`, "Orlenvale Analytics product brief, April 2025"), which belongs to a different unit's cluster. No chunk links Annika Teverholm to the gas analyser directly. Two more routes of three statements also pass through Calderra Optics: via the VX-90 optical bench (Calderra Optics SUPPLIES it, and it is COMPONENT_OF the gas analyser, both in D2), and via the EW-310 pump assembly (Annika Teverholm WORKS_ON it, D3; Calderra Optics SUPPLIES it, D1 and the superseded D5). Without Calderra Optics, the shortest route between the two ends is 7 statements.
- **S1 near miss.** Darius Quilmont (service technician, Orlenvale Air Monitoring) is mentioned in D2 in the same chunk as the gas analyser ("Darius Quilmont visited the line where the Veyra VX-90 gas analyser is assembled.", chunk `e1eeccad-9bef-473a-8e89-d494721d111f`) but no relationship was extracted from it. His nearest route to the gas analyser is 9 statements.
- **S2, provenance with status contrast.** Around Calderra Optics: Matteo Ruvane (D1) and Ingrid Ostley (D3) also work for it; it partners with Orlenvale Thermal Imaging (D3). Two statements come only from non-final documents: Calderra Optics SUPPLIES EW-310 pump assembly is restated in D5 (`orlenvale/thermal-imaging/2024-11-08-quality-report-019.pdf`, superseded), and Calderra Optics PARTNERS_WITH Halvene Coatings appears only in D6 (`orlenvale/thermal-imaging/2025-06-02-partner-update-020.md`, draft). Calderra Optics has 10 mentions in 5 documents (D1, D2, D3, D5, D6) and takes part in 10 statements.
- **S3, conflicting sources.** Orlenvale Group ACQUIRED Orlenvale Rail Monitoring is stated twice with different dates: 2021-06-30 in G1 (`orlenvale/group/2021-07-05-press-release-161.pdf`, "Orlenvale Group press release, July 2021") and 2021-09-30 in G2 (`orlenvale/group/2021-10-12-board-minutes-162.pdf`, "Orlenvale Group board minutes, October 2021").
- **S3 near misses.** Orlenvale Group ACQUIRED Orlenvale Motion Control is stated twice with the same date, 2022-03-31 (G3 and G4, press release and board minutes of April 2022). Orlenvale Cold Chain ACQUIRED Tarnia Calibration is stated once with a date, 2023-01-16 (DN, `orlenvale/cold-chain/2023-03-02-supplier-review-125.pdf`), and once without (DN2, `orlenvale/cold-chain/2023-06-21-meeting-notes-126.md`). In the background, seven more acquisitions are stated two or three times with a single date (two of them also have an undated statement), and Orlenvale Group ACQUIRED Orlenvale Test Rigs is stated once dated and once undated.
- **S4, a reading-order anchor.** D2 has 38 chunks (indexes 0 to 37). The chunk that states Calderra Optics SUPPLIES Veyra VX-90 gas analyser, `44fcecf4-44f2-4441-9905-852312c74cf5`, is at index 18, so a window of up to five chunks either side stays inside the document.

## Corpus overview by category and status

**Parameters:** None.

**Invariant:** one row per category and status present; documents sum to the number of `Document` nodes, chunks to the number of `Chunk` nodes and mentions to the number of `FROM_CHUNK` relationships. Every category has `final` documents.

**Expected:** 25 rows over 10 categories; 200 documents, 6108 chunks and 16985 mentions in all.

| Category | Status | Documents | Chunks | Mentions | Earliest | Latest |
| -------- | ------ | --------- | ------ | -------- | -------- | ------ |
| board minutes | draft | 1 | 74 | 186 | 2024-02-24 | 2024-02-24 |
| board minutes | final | 10 | 551 | 1564 | 2021-04-12 | 2026-05-09 |
| board minutes | superseded | 1 | 63 | 180 | 2025-07-25 | 2025-07-25 |
| meeting notes | draft | 2 | 51 | 132 | 2021-03-12 | 2025-08-06 |
| meeting notes | final | 22 | 515 | 1423 | 2021-01-10 | 2026-07-11 |
| meeting notes | superseded | 2 | 50 | 130 | 2023-12-16 | 2025-06-21 |
| operations review | final | 8 | 469 | 1347 | 2021-03-06 | 2026-03-28 |
| operations review | superseded | 1 | 63 | 167 | 2025-07-18 | 2025-07-18 |
| partner update | draft | 1 | 44 | 109 | 2025-06-02 | 2025-06-02 |
| partner update | final | 22 | 637 | 1707 | 2021-08-10 | 2026-09-22 |
| partner update | superseded | 2 | 43 | 119 | 2023-06-08 | 2026-10-27 |
| press release | draft | 1 | 66 | 179 | 2025-02-22 | 2025-02-22 |
| press release | final | 12 | 613 | 1758 | 2021-07-05 | 2026-09-30 |
| product brief | draft | 5 | 94 | 270 | 2021-12-08 | 2023-11-23 |
| product brief | final | 29 | 657 | 1794 | 2021-01-13 | 2026-09-03 |
| project update | draft | 3 | 67 | 199 | 2024-12-25 | 2026-08-15 |
| project update | final | 22 | 482 | 1374 | 2021-01-23 | 2026-02-16 |
| project update | superseded | 2 | 29 | 95 | 2022-10-28 | 2025-01-11 |
| quality report | draft | 5 | 174 | 498 | 2021-04-02 | 2025-03-23 |
| quality report | final | 17 | 408 | 1090 | 2021-01-10 | 2026-06-02 |
| quality report | superseded | 6 | 153 | 418 | 2022-12-08 | 2026-02-11 |
| strategy memo | final | 5 | 301 | 821 | 2021-03-23 | 2024-12-19 |
| strategy memo | superseded | 1 | 56 | 172 | 2022-12-09 | 2022-12-09 |
| supplier review | final | 17 | 391 | 1084 | 2021-04-16 | 2026-04-04 |
| supplier review | superseded | 3 | 57 | 169 | 2021-11-19 | 2026-05-20 |

Earliest and latest are returned as datetimes at midnight UTC; only the date is shown here.

## Find an entity by name

**Parameters:** `$search = 'Calderra'`, `$limit = 25`

**Invariant:** returns Calderra Optics as an `Organization` with mentions in the S2 documents, and no entity whose name does not contain the search string (in any case).

**Expected:** 1 row: Calderra Optics, labels `[Organization]`, 10 mentions, 5 documents, 10 statements.

**Sensitivity:** `$search = 'vx-90'` returns 4 rows, most mentioned first: Veyra VX-90 gas analyser (Product, 15 mentions, 4 documents, 13 statements), VX-90 cable harness (12, 4, 12), VX-90 battery pack (9, 4, 9), VX-90 optical bench (6, 3, 6). Matching ignores case.

## Chunks around a chunk in reading order

**Parameters:** `$chunkId = '44fcecf4-44f2-4441-9905-852312c74cf5'`, `$window = 2`

**Invariant:** returns the S4 anchor chunk and the two chunks either side of it in D2, consecutive indexes in reading order, offsets −2 to 2, all from "Orlenvale Analytics product brief, April 2025"; no chunk from another document.

**Expected:** 5 rows:

| Index | Offset | Chunk id | Entities |
| ----- | ------ | -------- | -------- |
| 16 | −2 | `94c7f1f8-19bc-4736-9b24-d0a652592d78` | Felix Lorvdell, VX-340 cable harness |
| 17 | −1 | `e4ec78aa-fafd-470b-a404-e93779503a1c` | Orlenvale Analytics, Veyra VX-340 monitor |
| 18 | 0 | `44fcecf4-44f2-4441-9905-852312c74cf5` | Calderra Optics, Veyra VX-90 gas analyser |
| 19 | 1 | `13f4da9a-444c-4078-b8b9-78c5cfa9b5c9` | Nadia Torstad, Orlenvale Analytics, Oskar Lorvstad, VX-340 pump assembly, Veyra obsolescence plan |
| 20 | 2 | `c70cb166-1e4d-4f7b-82c3-bdf3058e91e3` | Anders Savoran, Orlenvale Analytics |

The anchor's text is "Calderra Optics manufactures the Veyra VX-90 gas analyser under contract."

**Sensitivity:** `$window = 0` returns the anchor alone; `$window = 1` returns 3 rows (17 to 19); `$window = 5` and any larger value return 11 rows (13 to 23), because the walk is bounded at five chunks either side.

## Acquisitions stated with conflicting dates

**Parameters:** None.

**Invariant:** returns exactly the two S3 statements of Orlenvale Group ACQUIRED Orlenvale Rail Monitoring, one dated 2021-06-30 (G1) and one 2021-09-30 (G2). The S3 near misses do not appear: Orlenvale Motion Control (the same date twice), Tarnia Calibration (one date and one undated statement), and the background acquisitions stated repeatedly with one date.

**Expected:** 2 rows, earlier stated date first:

| Acquirer | Acquired | Distinct dates | Stated date | Document | Status | Published | Chunk id |
| -------- | -------- | -------------- | ----------- | -------- | ------ | --------- | -------- |
| Orlenvale Group | Orlenvale Rail Monitoring | 2 | 2021-06-30 | Orlenvale Group press release, July 2021 | final | 2021-07-05 | `bb66f037-6b19-4daa-a465-aa9edc91c57d` |
| Orlenvale Group | Orlenvale Rail Monitoring | 2 | 2021-09-30 | Orlenvale Group board minutes, October 2021 | final | 2021-10-12 | `67e16ccb-9597-40f0-a6a9-e59c679001ae` |

Dates are returned as datetimes at midnight UTC.

## Answer provenance for an entity

**Parameters:** `$name = 'Calderra Optics'`, `$statuses = ['final']`, `$maxFacts = 25`

**Invariant:** returns every statement about Calderra Optics whose source chunk belongs to a `final` document — the S1 and S2 statements from D1, D2 and D3 — and neither the superseded D5 statement nor the draft D6 partnership with Halvene Coatings. Each row's chunk id equals its relationship's `sourceChunk`, and each p runs other entity → statement → Calderra Optics → chunk → document.

**Expected:** 8 rows for 7 facts, newest document first:

| Fact | Sources | Document | Chunk id |
| ---- | ------- | -------- | -------- |
| Annika Teverholm WORKS_FOR Calderra Optics | 2 | D3, meeting notes, May 2025 | `8cb61680-1c4c-42eb-8dff-da06b0fc6e5e` |
| Calderra Optics PARTNERS_WITH Orlenvale Thermal Imaging | 1 | D3 | `6bde128f-393c-458a-a01a-21aa65dad860` |
| Ingrid Ostley WORKS_FOR Calderra Optics | 1 | D3 | `5770f379-9219-4123-83ca-f762c4ee62f6` |
| Calderra Optics SUPPLIES VX-90 optical bench | 1 | D2, product brief, April 2025 | `894f5a24-5a27-4141-b184-92a53a7a58b9` |
| Calderra Optics SUPPLIES Veyra VX-90 gas analyser | 1 | D2 | `44fcecf4-44f2-4441-9905-852312c74cf5` |
| Annika Teverholm WORKS_FOR Calderra Optics | 2 | D1, supplier review, March 2025 | `9e6cf150-a2a6-464f-947b-74725699a47b` |
| Calderra Optics SUPPLIES EW-310 pump assembly | 1 | D1 | `4debc9ba-6a6a-4155-b25a-7349ebad337a` |
| Matteo Ruvane WORKS_FOR Calderra Optics | 1 | D1 | `8348392c-d55e-4112-bb55-f4f1bc30c1c5` |

**Sensitivity:** `$statuses = ['draft', 'final', 'superseded']` returns 10 rows: the D6 draft statement Calderra Optics PARTNERS_WITH Halvene Coatings (chunk `67c35aca-3836-4561-83e2-29c773fd6bfe`) comes first, and the D5 superseded statement of Calderra Optics SUPPLIES EW-310 pump assembly (chunk `672b381a-4b81-4b73-8b0d-35e9098cb8f2`) comes last; that fact's sources rise to 2. `$statuses = ['final', 'superseded']` returns 9 rows; `$statuses = ['draft']` returns 1. `$maxFacts = 3` returns the first three rows above, all from D3.

## Multi-hop answer path between two entities

**Parameters:** `$fromName = 'Annika Teverholm'`, `$toName = 'Veyra VX-90 gas analyser'`, `$routes = 3`

**Invariant:** every route passes through Calderra Optics. The first route has 2 hops, Annika Teverholm → Calderra Optics → Veyra VX-90 gas analyser, with WORKS_FOR evidence from D1 and D3 and SUPPLIES evidence from D2: the two halves come from different documents. The other two routes have 3 hops.

**Expected:** 3 rows, by hops then route:

1. 2 hops: Annika Teverholm → Calderra Optics → Veyra VX-90 gas analyser. Step 1, WORKS_FOR: chunks `8cb61680-1c4c-42eb-8dff-da06b0fc6e5e` (D3) then `9e6cf150-a2a6-464f-947b-74725699a47b` (D1). Step 2, SUPPLIES: chunk `44fcecf4-44f2-4441-9905-852312c74cf5` (D2).
2. 3 hops: Annika Teverholm → Calderra Optics → VX-90 optical bench → Veyra VX-90 gas analyser. Steps: WORKS_FOR (D3, D1); SUPPLIES, chunk `894f5a24-5a27-4141-b184-92a53a7a58b9` (D2); COMPONENT_OF, chunk `ab7d549c-2860-444c-8b64-7d9d371eb19c` (D2).
3. 3 hops: Annika Teverholm → EW-310 pump assembly → Calderra Optics → Veyra VX-90 gas analyser. Steps: WORKS_ON, chunk `33bd4707-12f5-48e8-ba91-6bfa90e4caf8` (D3); SUPPLIES, chunks `4debc9ba-6a6a-4155-b25a-7349ebad337a` (D1, final) then `672b381a-4b81-4b73-8b0d-35e9098cb8f2` (D5, superseded); SUPPLIES, chunk `44fcecf4-44f2-4441-9905-852312c74cf5` (D2).

Each p follows one statement per step; which of two parallel statements of the same fact the path carries is not fixed, but the evidence list for the step always holds all of them.

**Sensitivity:** `$fromName = 'Darius Quilmont'` (the S1 near miss, mentioned with the gas analyser in D2 chunk e1eeccad-9bef-473a-8e89-d494721d111f) returns 0 rows: his nearest route is 9 statements, beyond the bound of 4. `$routes = 1` returns only route 1. `$routes = 10` still returns 3 rows on Relate: of the ten paths the search keeps, six are the three routes above (each doubled by a parallel statement) and the other four are 4-step walks that pass through the gas analyser twice, which the query drops. A simple 4-step route does exist (Annika Teverholm → EW-310 pump assembly → Calderra Optics → VX-90 optical bench → Veyra VX-90 gas analyser) and appears when the literal 10 is raised to 40. Which 4-step paths fill the ten is left to the engine, so this figure may differ on Neo4j; the three routes of up to 3 hops do not. Swapping the ends returns the same three routes reversed, with the two 3-hop routes in the other order (sorted by names from the new start).

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Document.properties.title`: a metadata key this package adds; the library stores any metadata as strings and defines no title.
- TODO(review): inferred description — `nodes.Document.properties.category`: an added metadata key and its open list of values.
- TODO(review): inferred description — `nodes.Document.properties.status`: the `one_of` values `draft`, `final`, `superseded` and the rule that grounded answers cite `final` documents only are a stipulation of this package, not library behaviour.
- TODO(review): inferred description — `nodes.Document.properties.publishedDate`: an added metadata key, typed `ZONED DATETIME` at midnight UTC. On a graph written by the library, metadata values are strings, so a date comparison there needs `datetime()`; check the description says enough.
- TODO(review): inferred description — `nodes.Chunk.properties.id`: the library's configuration names `id` as the chunk id property, but at 1.24.0 its lexical graph builder writes only `text`, `index` and chunk metadata on the node, matching nodes by a temporary internal id it removes after the write. Confirm on a real pipeline run that chunks carry no `id` unless one is added (for example as chunk metadata), and that SKILL.md's instruction to store one is right.
- TODO(review): inferred description — `nodes.Person`: the scope (employee, contact, anyone named) is this package's reading; the library defines no entity labels of its own.
- TODO(review): inferred description — `nodes.Organization`: the scope (business unit, supplier, partner, customer, group).
- TODO(review): inferred description — `nodes.Product`: the scope, including components and parts.
- TODO(review): inferred description — `nodes.Topic`: the scope (programme, issue, investigation, audit, regulation).
- TODO(review): inferred description — `nodes.Document.aliases` (Source document).
- TODO(review): inferred description — `nodes.Chunk.aliases` (Passage, Text unit, Text segment).
- TODO(review): inferred description — `nodes.Topic.aliases` (Subject, Concept).
- TODO(review): inferred description — `relationships.fromDocument.aliases` (PART_OF).
- TODO(review): inferred description — `relationships.personFromChunk.aliases` (MENTIONS), and the note that some tools draw the link from chunk to entity.
- TODO(review): inferred description — `relationships.organizationFromChunk.aliases` (MENTIONS).
- TODO(review): inferred description — `relationships.productFromChunk.aliases` (MENTIONS).
- TODO(review): inferred description — `relationships.topicFromChunk.aliases` (MENTIONS).
- TODO(review): inferred description — `relationships.worksFor`: "works for or represents".
- TODO(review): inferred description — `relationships.worksOn`: "designs, builds, tests or manages".
- TODO(review): inferred description — `relationships.supplies`: "makes, sells or supplies, in house or under contract".
- TODO(review): inferred description — `relationships.componentOf`: "a component, module or part built into".
- TODO(review): inferred description — `relationships.partnersWith`: the direction carries no meaning.
- TODO(review): inferred description — `relationships.acquired`: the from organisation acquired the to organisation.
- TODO(review): inferred description — `relationships.responsibleFor`: "responsible for, owns or reports on".
- TODO(review): inferred description — `relationships.affectedBy`: "a recall, an audit, a regulation, a shortage".
- TODO(review): inferred description — `relationships.worksFor.properties.sourceChunk`: an added property, not written by the library (see the decision below).
- TODO(review): inferred description — `relationships.worksOn.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.supplies.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.componentOf.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.partnersWith.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.acquired.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.responsibleFor.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.affectedBy.properties.sourceChunk`.
- TODO(review): inferred description — `relationships.acquired.properties.date`: an added property; completion date as the chunk states it, at midnight UTC.
- TODO(review): inferred description — `relationships.fromDocument.from.count` (exactly one document per chunk), read from the library's lexical graph builder.
- TODO(review): inferred description — `relationships.nextChunk.from.max_count` and `relationships.nextChunk.to.max_count` (one chain per document), read from the library's lexical graph builder.
- TODO(review): inferred description — `relationships.personFromChunk.from.min_count`, `relationships.organizationFromChunk.from.min_count`, `relationships.productFromChunk.from.min_count` and `relationships.topicFromChunk.from.min_count` (every entity comes from at least one chunk).
- TODO(review): decision — four typed entity labels, one label per node. The library also writes `__Entity__` on every entity and `__KGBuilder__` on every node; the reference ontology declares neither, and the queries match entities with a label disjunction instead. Check that this mapping reads clearly in SKILL.md.
- TODO(review): decision — entity keys are `name`, matching the library's default resolver, where other packages in the collection key people and organisations on an identifier (`personId`). An entity resolved by name alone merges namesakes; confirm this is acceptable for the target users.
- TODO(review): decision — `sourceChunk` is a property, not a relationship, because the ontology graph spec cannot express a relationship to a relationship. The library itself records no source chunk on a relationship, and its writer merges relationships of one type between the same two nodes into one, so repeated statements of a fact collapse; check that the SKILL.md explanation of the substitute (a chunk both ends come `FROM_CHUNK`) is right.
- TODO(review): the reading-order bound of five chunks, the route bound of four statements and the ten paths in `SHORTEST 10` are starting points with no strong prior behind them.
- TODO(review): "Multi-hop answer path between two entities" runs on Relate 1.6.0. Run it once on Aura with the parameters above and check that the three routes of up to 3 hops come back; the 4-step walks the search keeps may differ, which does not change the result.
