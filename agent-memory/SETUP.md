# Post-import setup

One recommended statement. Every query in `QUERIES.cypher` except Keyword
search over messages and facts runs without it.

Rules for the agent running it:

- Explain the statement before running it, and confirm the target database
  first. It writes schema, not data.
- If the user declines it, say that Keyword search over messages and facts
  will fail with an error and that every other query is unaffected, then do
  not raise it again in the conversation.
- Do not improvise further indexes or constraints. The node-key constraints
  are created by Import from `ONTOLOGY.json`; recreating them conflicts with
  what is already there. No vector index belongs here: the reference ontology
  holds no embeddings (see `SKILL.md` for the optional vector step).

## Recommended: fulltext index over message text and fact statements

```cypher
/*
 * @name           Fulltext index over message text and fact statements
 * @description    Creates the memory_text fulltext index over
 *                 Message.content and over Fact.subject, Fact.predicate and
 *                 Fact.object, so one keyword search reaches both what was
 *                 said and what was learned from it.
 * @usage          Needed by Keyword search over messages and facts, which
 *                 fails with an error without it; no other query uses it.
 *                 The default analyser splits on hyphens and underscores,
 *                 so a hyphenated component name is matched as separate
 *                 words: search for it as a quoted phrase. Run once;
 *                 IF NOT EXISTS makes a repeat run a no-op. The index fills
 *                 in the background, so a search straight after creating it
 *                 can miss rows on a large memory.
 */
CREATE FULLTEXT INDEX memory_text IF NOT EXISTS
FOR (n:Message|Fact) ON EACH [n.content, n.subject, n.predicate, n.object];
```
