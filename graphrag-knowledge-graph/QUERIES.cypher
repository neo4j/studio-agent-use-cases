// # Knowledge Graph for GraphRAG — Query Guidance

// Cypher for the `graphrag-knowledge-graph` use case. Every query references
// only labels, relationship types and properties defined in the reference
// ontology (`ONTOLOGY.json`), and no query writes to the database. The queries
// start with what the corpus holds and how to find an entity in it, then
// retrieve context around a chunk, surface sources that disagree, and finally
// answer the two questions a graph adds to retrieval: where each statement
// about an entity comes from, and how two entities are connected through
// statements made in different documents.

// ## Prerequisites

// - **Neo4j 5.21 or later (including Aura), Cypher 5.** The route query uses
//   a quantified path pattern with the `SHORTEST k` path selector; several
//   queries use `COUNT {}` and `COLLECT {}` subqueries and label
//   disjunctions such as `:Person|Organization|Product|Topic`. No APOC, no GDS
//   and no vector index.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own documents mapped onto the
//   reference ontology. No `SETUP.md` statements are needed.
// - The node keys in `ONTOLOGY.json` make `Document.path` and `Chunk.id`
//   unique, and `name` unique within each entity label, so every query
//   anchored on one of them starts from an index seek.
// - **Statements, not facts.** Each extracted relationship is one statement
//   from one chunk, named by its `sourceChunk`. A fact stated in several
//   chunks is several parallel relationships between the same two entities.
//   Queries that walk entity to entity collapse them; queries that cite
//   sources keep them apart.
// - **Internal labels.** A graph written by the neo4j-graphrag library also
//   labels every entity `__Entity__` and every node `__KGBuilder__`. The
//   label disjunctions below match such nodes all the same, and label
//   columns leave out any label that starts with `__`.
// - **Variable-length bounds cannot be parameterised in Cypher.** The reading
//   order walk is bounded at five chunks either side, and the route search at
//   four statements and ten paths. Raise the literal when a result stops at
//   exactly the bound.
// - Anchors are parameters, never hardcoded values. Take an entity's exact
//   name from "Find an entity by name" and a chunk's id from a retriever hit
//   or an earlier query. Do not invent names or ids.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the
// user's database differs — their own ontology, a modified one, or a database
// that predates this package — the queries are patterns to rebuild, not
// Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`)
//    rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no
//    counterpart means the pattern below it has no analogue — say so rather
//    than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe
//    what the rewritten query actually does.

// ## Corpus overview by category and status

/*
 * @name           Corpus overview by category and status
 * @description    Summarises the ingested corpus: for each document category
 *                 and status, the number of documents, the chunks they were
 *                 split into (FROM_DOCUMENT), the entity mentions extracted
 *                 from those chunks (FROM_CHUNK), and the earliest and latest
 *                 publishedDate.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per category and status: category, status,
 *                 documents, chunks, mentions, earliest and latest
 *                 publishedDate. Category or status is null for documents
 *                 ingested without that metadata.
 * @usage          A first look after an import. Mentions per chunk is a rough
 *                 measure of how much extraction found; a category whose
 *                 chunks yield few mentions is one the extraction schema may
 *                 not cover. Draft and superseded counts show how much of the
 *                 corpus an answer limited to final documents leaves out.
 * @tags           corpus, document, chunk, overview, aggregation
 * @sample         Bundled sample data only: returns 25 rows over 10
 *                 categories; 200 documents, 6108 chunks and 16985 mentions
 *                 in all.
 */
MATCH (d:Document)
WITH d,
     COUNT { (c:Chunk)-[:FROM_DOCUMENT]->(d) } AS chunks,
     COUNT { MATCH (e)-[:FROM_CHUNK]->(:Chunk)-[:FROM_DOCUMENT]->(d) RETURN e } AS mentions
RETURN d.category AS category, d.status AS status, count(d) AS documents,
       sum(chunks) AS chunks, sum(mentions) AS mentions,
       min(d.publishedDate) AS earliest, max(d.publishedDate) AS latest
ORDER BY category, status;

// ## Find an entity by name

/*
 * @name           Find an entity by name
 * @description    Finds extracted entities (Person, Organization, Product,
 *                 Topic) whose name contains a search string, ignoring case,
 *                 with how often and where each is mentioned and how many
 *                 extracted statements it takes part in.
 * @params         search - Part of a name, matched case-insensitively anywhere
 *                     in it. Use what the user typed.
 *                 limit - Maximum rows. Start at 25: enough to see the
 *                     intended entity among others with similar names.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per matching entity: name, labels (without any
 *                 label starting with `__`), mentions (chunks it comes from),
 *                 documents (distinct documents those chunks belong to) and
 *                 statements (extracted relationships, in either direction),
 *                 most mentioned first.
 * @usage          Run this before the queries that take an exact name. Entity
 *                 resolution merges only identical names within a label, so
 *                 two rows for one real-world thing (a short and a long form
 *                 of a name) are unresolved duplicates; say so rather than
 *                 picking one silently.
 * @tags           entity, search, lookup
 * @sample         Bundled sample data only: $search = 'Calderra', $limit = 25
 *                 returns 1 row: Calderra Optics (Organization), 10 mentions
 *                 in 5 documents, 10 statements.
 */
MATCH (e:Person|Organization|Product|Topic)
WHERE toLower(e.name) CONTAINS toLower($search)
WITH e,
     [l IN labels(e) WHERE NOT l STARTS WITH '__'] AS labels,
     COUNT { (e)-[:FROM_CHUNK]->(:Chunk) } AS mentions,
     COUNT { MATCH (e)-[:FROM_CHUNK]->(:Chunk)-[:FROM_DOCUMENT]->(d:Document) RETURN DISTINCT d } AS documents,
     COUNT { (e)-[:WORKS_FOR|WORKS_ON|SUPPLIES|COMPONENT_OF|PARTNERS_WITH|ACQUIRED|RESPONSIBLE_FOR|AFFECTED_BY]-() } AS statements
RETURN e.name AS name, labels, mentions, documents, statements
ORDER BY mentions DESC, name
LIMIT $limit;

// ## Chunks around a chunk in reading order

/*
 * @name           Chunks around a chunk in reading order
 * @description    Returns a chunk together with its neighbours in the same
 *                 document, following NEXT_CHUNK backwards and forwards, with
 *                 the entities each chunk mentions. The usual way to widen a
 *                 retrieved chunk into a passage a reader can follow.
 * @params         chunkId - The id of the chunk to centre on, from a retriever
 *                     hit or an earlier query.
 *                 window - How many chunks to take on each side. Integer from
 *                     0 to 5, the walk's fixed bound. Start at 1 and widen
 *                     while the passage still reads as one topic.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per chunk in reading order: the document's title,
 *                 index, offset from the anchor (negative before it, 0 for
 *                 the anchor itself), chunkId, text, and the names of the
 *                 entities it mentions.
 * @usage          NEXT_CHUNK never crosses documents, so the window stops at
 *                 the start or end of the document and returns fewer rows
 *                 there. The walk is bounded at five chunks either side; a
 *                 window above 5 returns no more than 5.
 * @tags           chunk, reading order, context, lookup
 * @sample         Bundled sample data only: $chunkId =
 *                 '44fcecf4-44f2-4441-9905-852312c74cf5', $window = 2 returns
 *                 5 rows, indexes 16 to 20 of "Orlenvale Analytics product
 *                 brief, April 2025"; the anchor at index 18 mentions Calderra
 *                 Optics and Veyra VX-90 gas analyser.
 */
MATCH (anchor:Chunk {id: $chunkId})-[:FROM_DOCUMENT]->(d:Document)
MATCH p = (anchor)-[:NEXT_CHUNK]-{0,5}(c:Chunk)
WITH d, anchor, c, length(p) AS distance
WHERE distance <= $window
RETURN d.title AS document, c.index AS index,
       CASE WHEN c.index < anchor.index THEN -distance ELSE distance END AS offset,
       c.id AS chunkId, c.text AS text,
       COLLECT { MATCH (e)-[:FROM_CHUNK]->(c) RETURN e.name ORDER BY e.name } AS entities
ORDER BY index;

// ## Acquisitions stated with conflicting dates

/*
 * @name           Acquisitions stated with conflicting dates
 * @description    Finds acquisitions whose statements disagree on the date:
 *                 pairs of organisations joined by ACQUIRED statements that
 *                 carry more than one distinct date. Lists every dated
 *                 statement of each such acquisition with the chunk and
 *                 document it came from.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per dated statement: acquirer, acquired,
 *                 distinctDates (how many different dates the statements
 *                 give), statedDate, the source document's title, status and
 *                 publishedDate, chunkId and the chunk's text.
 * @usage          A statement without a date does not count as a conflict.
 *                 Two documents disagreeing is a finding for a person to
 *                 resolve, not something to settle by taking the newest:
 *                 show both passages and their documents' status. The same
 *                 pattern applies to any property an extracted relationship
 *                 carries; ACQUIRED's date is the only one in the reference
 *                 ontology.
 * @tags           acquisition, conflict, provenance, data quality, lookup
 * @sample         Bundled sample data only: returns 2 rows, both for Orlenvale
 *                 Group's acquisition of Orlenvale Rail Monitoring:
 *                 2021-06-30 from a press release and 2021-09-30 from board
 *                 minutes.
 */
MATCH (a:Organization)-[r:ACQUIRED]->(b:Organization)
WHERE r.date IS NOT NULL
WITH a, b, collect(DISTINCT r.date) AS dates, collect(r) AS statements
WHERE size(dates) > 1
UNWIND statements AS r
MATCH (c:Chunk {id: r.sourceChunk})-[:FROM_DOCUMENT]->(d:Document)
RETURN a.name AS acquirer, b.name AS acquired, size(dates) AS distinctDates,
       r.date AS statedDate, d.title AS document, d.status AS status,
       d.publishedDate AS published, c.id AS chunkId, c.text AS text
ORDER BY acquirer, acquired, statedDate, published, chunkId;

// ## Answer provenance for an entity

/*
 * @name           Answer provenance for an entity
 * @description    Returns what the graph states about one entity, each
 *                 statement with the passage it was extracted from and that
 *                 passage's document, keeping only documents in the accepted
 *                 statuses. The subgraph around the entity that grounds an
 *                 answer about it: entity, statement, chunk, document.
 * @params         name - The exact name of the entity, as "Find an entity by
 *                     name" returns it.
 *                 statuses - Document statuses to accept as sources, a list
 *                     drawn from draft, final and superseded. Start with
 *                     ['final'] for an answer that must rest on approved
 *                     sources; add the others to see what else the corpus
 *                     says.
 *                 maxFacts - Maximum rows. Start at 25 and raise for a heavily
 *                     mentioned entity; the newest documents come first.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per statement: fact (subject, relationship type,
 *                 object), the other entity's labels and name, sources (how
 *                 many accepted statements give the same fact), the
 *                 document's title, status and publishedDate, chunkId, the
 *                 chunk's text, and p, the path from the other entity
 *                 through the statement to the entity, its chunk and the
 *                 document, for display.
 * @usage          Cite the chunk text, not the fact string: the passage is
 *                 the evidence. A fact with sources above 1 is corroborated
 *                 by several passages. A fact that disappears when statuses
 *                 is narrowed rests only on draft or superseded documents.
 *                 The path joins the statement to its chunk through the
 *                 entity's FROM_CHUNK link, which an extraction pipeline
 *                 writes for every chunk an entity comes from; a statement
 *                 whose chunk has no such link is left out.
 * @tags           provenance, entity, chunk, document, grounding, path
 * @sample         Bundled sample data only: $name = 'Calderra Optics',
 *                 $statuses = ['final'], $maxFacts = 25 returns 8 rows for 7
 *                 facts; Annika Teverholm WORKS_FOR Calderra Optics has 2
 *                 sources. With all three statuses it returns 10 rows, adding
 *                 a draft partnership with Halvene Coatings and a superseded
 *                 statement that Calderra Optics supplies the EW-310 pump
 *                 assembly.
 */
MATCH (e:Person|Organization|Product|Topic {name: $name})
MATCH p = (n)-[r:WORKS_FOR|WORKS_ON|SUPPLIES|COMPONENT_OF|PARTNERS_WITH|ACQUIRED|RESPONSIBLE_FOR|AFFECTED_BY]-(e)
          -[:FROM_CHUNK]->(c:Chunk)-[:FROM_DOCUMENT]->(d:Document)
WHERE c.id = r.sourceChunk AND d.status IN $statuses
WITH n, r, c, d, p,
     COUNT {
       MATCH (n)-[r2]-(e)-[:FROM_CHUNK]->(c2:Chunk)-[:FROM_DOCUMENT]->(d2:Document)
       WHERE type(r2) = type(r) AND startNode(r2) = startNode(r)
         AND c2.id = r2.sourceChunk AND d2.status IN $statuses
       RETURN r2
     } AS sources
RETURN startNode(r).name + ' ' + type(r) + ' ' + endNode(r).name AS fact,
       [l IN labels(n) WHERE NOT l STARTS WITH '__'] AS otherLabels, n.name AS other,
       sources, d.title AS document, d.status AS status, d.publishedDate AS published,
       c.id AS chunkId, c.text AS text, p
ORDER BY published DESC, fact, chunkId
LIMIT $maxFacts;

// ## Multi-hop answer path between two entities

/*
 * @name           Multi-hop answer path between two entities
 * @description    Finds how two entities are connected through extracted
 *                 statements — the shortest routes of up to four statements,
 *                 in any direction, over WORKS_FOR, WORKS_ON, SUPPLIES,
 *                 COMPONENT_OF, PARTNERS_WITH, ACQUIRED, RESPONSIBLE_FOR and
 *                 AFFECTED_BY — and returns each route with the passages
 *                 behind every step. Answers a question no single chunk
 *                 answers when the steps come from different documents.
 * @params         fromName - The exact name of the entity to start from, as
 *                     "Find an entity by name" returns it.
 *                 toName - The exact name of the entity to reach.
 *                 routes - How many distinct routes to return, fewest steps
 *                     first. Integer from 1 to 10. Start at 3.
 * @prerequisites  None beyond the imported reference ontology. Neo4j 5.21 or
 *                 later for SHORTEST.
 * @returns        One row per route: hops, route (entity names from start to
 *                 end), steps (for each step, the fact and its evidence: the
 *                 chunkId, document title, document status and text of every
 *                 statement of that fact, newest document first) and p, the
 *                 route itself, for display.
 * @usage          A route by fewest statements is the most direct chain of
 *                 evidence, not proof that the two are related in the way a
 *                 question assumes; read every step's evidence before using
 *                 it in an answer. Statements of the same fact, and walks
 *                 that pass through an entity twice, count as separate paths
 *                 in the search for ten and are dropped afterwards, so fewer
 *                 distinct routes than exist may come back; raise the
 *                 literal 10 if routes look missing. No row means no route
 *                 of four steps or fewer; raise the bound of 4 before
 *                 concluding the two are unconnected, and expect a busier
 *                 result. Entities mentioned in the same chunk without an
 *                 extracted statement between them are not connected here.
 * @tags           route, multi-hop, provenance, shortest path, path
 * @sample         Bundled sample data only: $fromName = 'Annika Teverholm',
 *                 $toName = 'Veyra VX-90 gas analyser', $routes = 3 returns
 *                 3 rows, all through Calderra Optics: 2 hops (WORKS_FOR,
 *                 then SUPPLIES), then 3 hops via VX-90 optical bench and 3
 *                 hops via EW-310 pump assembly. $fromName = 'Darius
 *                 Quilmont' returns 0 rows.
 */
MATCH (a:Person|Organization|Product|Topic {name: $fromName})
MATCH (b:Person|Organization|Product|Topic {name: $toName})
WHERE a <> b
MATCH p = SHORTEST 10 (a)-[:WORKS_FOR|WORKS_ON|SUPPLIES|COMPONENT_OF|PARTNERS_WITH|ACQUIRED|RESPONSIBLE_FOR|AFFECTED_BY]-{1,4}(b)
WITH p, [n IN nodes(p) | elementId(n)] AS ids
WHERE all(i IN range(0, size(ids) - 2) WHERE NOT ids[i] IN ids[i + 1..])
WITH ids, [r IN relationships(p) | [type(r), elementId(startNode(r))]] AS steps, collect(p) AS paths
WITH head(paths) AS p
WITH p, length(p) AS hops, [n IN nodes(p) | n.name] AS route
ORDER BY hops, route
LIMIT $routes
UNWIND range(0, hops - 1) AS i
WITH p, hops, route, i, relationships(p)[i] AS r
WITH p, hops, route, i, r, COLLECT {
  MATCH (x)-[s]->(y)
  WHERE x = startNode(r) AND y = endNode(r) AND type(s) = type(r)
  MATCH (c:Chunk {id: s.sourceChunk})-[:FROM_DOCUMENT]->(d:Document)
  RETURN {chunkId: c.id, document: d.title, status: d.status, text: c.text}
  ORDER BY d.publishedDate DESC, c.id
} AS evidence
ORDER BY hops, route, i
WITH p, hops, route,
     collect({step: i + 1, fact: startNode(r).name + ' ' + type(r) + ' ' + endNode(r).name,
              evidence: evidence}) AS steps
RETURN hops, route, steps, p
ORDER BY hops, route;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT path_Document_key IF NOT EXISTS FOR (n:Document) REQUIRE (n.path) IS NODE KEY;
CREATE CONSTRAINT id_Chunk_key IF NOT EXISTS FOR (n:Chunk) REQUIRE (n.id) IS NODE KEY;
CREATE CONSTRAINT name_Person_key IF NOT EXISTS FOR (n:Person) REQUIRE (n.name) IS NODE KEY;
CREATE CONSTRAINT name_Organization_key IF NOT EXISTS FOR (n:Organization) REQUIRE (n.name) IS NODE KEY;
CREATE CONSTRAINT name_Product_key IF NOT EXISTS FOR (n:Product) REQUIRE (n.name) IS NODE KEY;
CREATE CONSTRAINT name_Topic_key IF NOT EXISTS FOR (n:Topic) REQUIRE (n.name) IS NODE KEY;
