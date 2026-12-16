# Knowledge Graph for GraphRAG: Documents, Chunks and Entities

A reference ontology for grounding generated answers in an organisation's own documents. Every passage a retriever can return is joined to the people, organisations, products and topics it mentions and to the statements made about them, so an answer can follow facts across documents and cite where each one came from.

## Overview

### Retrieval-augmented generation and knowledge management

Retrieval-augmented generation (RAG) answers a question by finding relevant passages in a document collection and handing them to a large language model as context. The AI and data engineers who build these systems, and the knowledge-management teams who own the documents, share one concern: an answer must be correct, current and traceable to its source.

Passage search on its own has known limits:

- It finds text that resembles the question, not the chain of facts an answer needs when those facts sit in different documents.
- It cannot tell an approved document from a draft or an outdated one unless the documents carry that information.
- It returns passages, not the statements in them, so two documents that disagree are easy to miss.

GraphRAG adds a knowledge graph alongside the text. Documents are split into chunks, the passages a retriever returns. A language model extracts entities, and the relationships between them, from each chunk. Both stay linked to the chunks they came from. The open-source neo4j-graphrag library for Python builds this structure, and this reference ontology uses its default names for the document-and-chunk layer.

### What it helps with

Most of these questions need more than one passage to answer, or need to know where a passage came from.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| "How is this person connected to that product?" when no single passage says so | Statements extracted from different documents join entity to entity, so the shortest chains between two entities can be found and each step shown with its passage |
| Citing the source of every statement in an answer | Each extracted relationship records the chunk it was extracted from, and each chunk belongs to one document, so every statement leads to its passage and document |
| Keeping drafts and replaced documents out of grounded answers | Documents carry an approval status, so statements can be limited to those found in final documents |
| Spotting sources that disagree | Each statement is kept separately with its own values, so two documents giving different dates for one acquisition stay visible side by side |
| Giving a language model enough context around a retrieved passage | Chunks are chained in reading order within their document, so the passages either side of a hit can be added |
| Finding an entity and how much the documents say about it | Entities are linked to every chunk that mentions them, giving mention and document counts per entity |

## Ontology

The reference ontology has two layers. The lexical layer holds documents and the chunks they were split into: each chunk points to its document and to the chunk after it. The entity layer holds the people, organisations, products and topics extracted from the chunks, each linked to every chunk it came from, and joined to one another by eight kinds of extracted statement.

Each statement records the chunk it was extracted from, so there is one relationship per statement: a fact stated in three passages appears three times between the same two entities, once for each source. Embeddings are not part of the reference ontology; a vector index over chunk text can be added alongside it.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Document` | A source document ingested into the knowledge graph — a file, or text passed in directly — that was split into chunks; every chunk points to exactly one document |
| `Chunk` | A contiguous passage of one document's text: the unit that is embedded, retrieved and handed to the language model, and the unit entities and relationships are extracted from |
| `Person` | A person named in the documents: an employee, a supplier's or partner's contact, anyone the text names; one per distinct name once entity resolution has run |
| `Organization` | An organisation named in the documents: a business unit, a supplier, a partner, a customer, or the corporate group itself |
| `Product` | A product named in the documents: a finished product, or a component, module or part built into one |
| `Topic` | A subject the documents discuss: a programme, an issue, an investigation, an audit or a regulation |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Document` | `path` | STRING | Where the document came from, a file path or URI; it identifies the document |
| `Document` | `title` | STRING | The document's title, supplied as document metadata |
| `Document` | `category` | STRING | The kind of document, such as board minutes, a press release or meeting notes; an open list each organisation defines for itself |
| `Document` | `status` | STRING | Where the document stands in its approval lifecycle: `draft`, `final` (approved and current) or `superseded` (replaced by a later document) |
| `Document` | `publishedDate` | ZONED DATETIME | The date the document was issued, held as midnight UTC on that day; not the ingestion time |
| `Document` | `document_type` | STRING | How the document's text was obtained: `pdf`, `markdown` or `inline_text` (passed in as text) |
| `Document` | `createdAt` | ZONED DATETIME | When the ingestion pipeline wrote the document to the graph, in UTC |
| `Chunk` | `id` | STRING | Unique identifier of the chunk; extracted relationships name their source chunk by it |
| `Chunk` | `index` | INTEGER | Zero-based position of the chunk within its document |
| `Chunk` | `text` | STRING | The chunk's text, verbatim as split from the document |
| `Person` | `name` | STRING | The person's name as extracted; unique among people, because entity resolution merges people with the same name |
| `Organization` | `name` | STRING | The organisation's name as extracted; unique among organisations |
| `Product` | `name` | STRING | The product's name as extracted; unique among products |
| `Topic` | `name` | STRING | The topic's name as extracted; unique among topics |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `FROM_DOCUMENT` | `Chunk` → `Document` | The chunk was split from the document; every chunk has exactly one |
| `NEXT_CHUNK` | `Chunk` → `Chunk` | The second chunk immediately follows the first in the same document; each chunk has at most one next and one previous, and the chain never crosses documents |
| `FROM_CHUNK` | `Person` → `Chunk` | The person was extracted from the chunk, which mentions them; every person comes from at least one chunk |
| `FROM_CHUNK` | `Organization` → `Chunk` | The organisation was extracted from the chunk; every organisation comes from at least one chunk |
| `FROM_CHUNK` | `Product` → `Chunk` | The product was extracted from the chunk; every product comes from at least one chunk |
| `FROM_CHUNK` | `Topic` → `Chunk` | The topic was extracted from the chunk; every topic comes from at least one chunk |
| `WORKS_FOR` | `Person` → `Organization` | A chunk states that the person works for or represents the organisation |
| `WORKS_ON` | `Person` → `Product` | A chunk states that the person designs, builds, tests or manages the product |
| `SUPPLIES` | `Organization` → `Product` | A chunk states that the organisation makes, sells or supplies the product, in house or under contract |
| `COMPONENT_OF` | `Product` → `Product` | A chunk states that the first product is a component, module or part built into the second |
| `PARTNERS_WITH` | `Organization` → `Organization` | A chunk states that the two organisations work together under a partnership; the direction carries no meaning |
| `ACQUIRED` | `Organization` → `Organization` | A chunk states that the first organisation acquired the second |
| `RESPONSIBLE_FOR` | `Person` → `Topic` | A chunk states that the person is responsible for, owns or reports on the topic |
| `AFFECTED_BY` | `Product` → `Topic` | A chunk states that the product is affected by the topic, such as a recall, an audit, a regulation or a shortage |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `WORKS_FOR` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from; it tells apart statements of the same fact from different chunks |
| `WORKS_ON` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
| `SUPPLIES` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
| `COMPONENT_OF` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
| `PARTNERS_WITH` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
| `ACQUIRED` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
| `ACQUIRED` | `date` | ZONED DATETIME | The completion date of the acquisition as that chunk states it, held as midnight UTC; absent when the chunk gives no date, so conflicting sources stay visible |
| `RESPONSIBLE_FOR` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
| `AFFECTED_BY` | `sourceChunk` | STRING | The `id` of the chunk the statement was extracted from |
