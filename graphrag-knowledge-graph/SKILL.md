---
name: graphrag-knowledge-graph
description: A knowledge graph for retrieval-augmented generation (GraphRAG) — a lexical graph of source documents and their chunks in reading order, using the neo4j-graphrag Python library's default labels and properties, joined to the people, organisations, products and topics extracted from the chunks and to the relationships extracted between them, each recording the chunk it came from. For AI and data engineering teams building retrieval-augmented generation, and knowledge management. Provides a reference ontology, bundled synthetic sample data, and Cypher for a corpus overview, finding an entity by name, widening a chunk into its passage, acquisitions whose sources disagree on the date, the provenance of every statement about an entity filtered by document status, and multi-hop answer paths between two entities with the passages behind each step.
metadata:
  neo4j-card-title: "Knowledge Graph for GraphRAG: Documents, Chunks and Entities"
  neo4j-card-category: General
  neo4j-card-description: Documents, chunks and the entities and relationships extracted from them, joined so every answer can be traced to its passages and multi-hop questions can be answered across documents.
---

# Knowledge Graph for GraphRAG: Documents, Chunks and Entities

Use this skill for AI and data engineering teams building retrieval-augmented generation, and for knowledge-management teams, who need answers grounded in their own documents: what the corpus says about an entity and where, how two entities are connected through statements made in different documents, where sources disagree, and which passages to hand a language model.

Source references:

- <https://neo4j.com/docs/neo4j-graphrag-python/1.24.0/user_guide_kg_builder.html> — the knowledge graph builder: lexical graph, entity and relation extraction, entity resolution
- <https://neo4j.com/docs/neo4j-graphrag-python/1.24.0/types.html> — lexical graph configuration and its default names
- <https://neo4j.com/docs/neo4j-graphrag-python/current/> — neo4j-graphrag for Python, current documentation

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Extracted entities and relationships are machine readings of text and can be wrong or incomplete. Treat results as leads to check against the cited passages, not as established fact.

## Source ontology and license

The lexical graph follows the **neo4j-graphrag** Python library, version 1.24.0, published by Neo4j under the Apache License 2.0: its default labels, relationship types and property names, and its rule that entities with the same label and name are one entity. `reference` fields in `ONTOLOGY.json` link to the library's documentation and source. The entity labels, the extracted relationship types, `sourceChunk`, the acquisition `date` and the document metadata (`title`, `category`, `status`, `publishedDate`) are this package's own choice of what to extract, not the library's. The attribution, the library's NOTICE text, the licence, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: vector search finds passages that look like the question, but cannot follow a chain of facts spread across documents or say where each one came from. Joining chunks to the entities and relationships extracted from them lets an answer walk from fact to fact and cite the passage behind each step.
- The reference ontology uses the neo4j-graphrag library's lexical graph names, so a graph built with its knowledge graph builder lines up, and adds a source chunk on every extracted relationship.
- The bundled sample data is a synthetic corpus of a fictional manufacturing group's documents, with no embeddings, that deliberately seeds a multi-hop answer path, statements from draft and superseded documents, and a fact two sources date differently, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Lexical graph: `(Chunk {id, index, text})-[:FROM_DOCUMENT]->(Document {path, title, category, status, publishedDate, document_type, createdAt})`, and `(Chunk)-[:NEXT_CHUNK]->(Chunk)` chaining each document's chunks in reading order; `index` is the zero-based position. `status` is `draft`, `final` or `superseded`.
- Entities: `Person`, `Organization`, `Product` and `Topic`, each keyed on `name`, with `(entity)-[:FROM_CHUNK]->(Chunk)` for every chunk it was extracted from.
- Extracted statements: `(Person)-[:WORKS_FOR]->(Organization)`, `(Person)-[:WORKS_ON]->(Product)`, `(Organization)-[:SUPPLIES]->(Product)`, `(Product)-[:COMPONENT_OF]->(Product)`, `(Organization)-[:PARTNERS_WITH]->(Organization)` (direction carries no meaning), `(Organization)-[:ACQUIRED {date}]->(Organization)`, `(Person)-[:RESPONSIBLE_FOR]->(Topic)` and `(Product)-[:AFFECTED_BY]->(Topic)`. Each carries `sourceChunk`, the `id` of the chunk it was extracted from, and there is one relationship per statement: a fact stated in three chunks is three parallel relationships.
- Against a graph written by the library: it also labels entities `__Entity__` and every node `__KGBuilder__`, which the reference ontology leaves out (one label per node; the queries match entities with `:Person|Organization|Product|Topic`). Its writer keeps one relationship of a type between two entities and records no source chunk, so `sourceChunk` must be added at ingestion; without it, the nearest substitute is a chunk both ends come `FROM_CHUNK`, which shows co-mention, not a statement. Its default writer also stores no chunk identifier on the node; store one in `id`, the property the library reads chunk ids from.
- The library's default names `FROM_CHUNK` and `FROM_DOCUMENT` are kept rather than `MENTIONS` and `PART_OF`, which appear as aliases. Embeddings are not part of the reference ontology or the sample: a vector index over chunk text is an optional step for the user's own data only.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Passage`, `MENTIONS` or `PART_OF` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Source document | `Document` | A node per ingested document, with a field saying whether it may be cited (here `status`) |
| Retrieval unit | `Chunk`, `FROM_DOCUMENT`, `NEXT_CHUNK` | A node per passage with a stable id and its text, linked to its document and to the next passage in reading order |
| Extracted entity | `Person`, `Organization`, `Product`, `Topic` | A node per resolved entity, with a name unique within its label |
| Mention | `FROM_CHUNK` | A link from an entity to every passage it was extracted from, in either direction |
| Statement with provenance | The eight extracted relationship types and `sourceChunk` | One relationship per statement naming the passage it came from; without it, provenance falls back to co-mention |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the neo4j-graphrag library as a source, licensing, copyright or attribution, or exactly which of its names were used and how the reference ontology differs from it |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import. A vector index is the user's own optional step on their own data, never on the sample, which has no embeddings.
- Neo4j 5.21 or later (including Aura), Cypher 5: the route query uses the `SHORTEST k` path selector, and several queries use `COUNT {}` and `COLLECT {}` subqueries. No APOC, no GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$search` given for Find an entity by name) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Two queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- When an answer rests on a statement, quote its chunk text and name the document and its status. Prefer `final` documents; say so when a statement rests only on draft or superseded ones, and show both passages when sources disagree rather than picking one.
- Walks are bounded: five chunks either side in reading order, four statements and ten paths in the route search. A bound that is too small makes a route look absent. A route by fewest statements is the most direct chain of evidence, not proof of the relationship a question assumes.
- Out of scope: generating embeddings and creating vector indexes (no package in this collection covers it), and registered corporate ownership and control, which belongs to **Business Entities: Ownership and Control**. Point the user there rather than extending these queries.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
