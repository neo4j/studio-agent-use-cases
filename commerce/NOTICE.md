# Notice

Commerce Orders reference ontology
Copyright 2026 Myplanet Internet Solutions Ltd.

Licensed under the Apache License, Version 2.0 (see `LICENSE.md`).

The Commerce Orders reference ontology draws on the following sources and is not endorsed by their authors.

## Sources

- **Universal Commerce Protocol (UCP).** Copyright 2026 UCP Authors. Apache License 2.0. <https://github.com/universal-commerce-protocol/ucp>. The order, line item, expectation, fulfilment event and adjustment structures, field names and status values are adapted from the UCP schemas.
- **Order Network eXchange (onX) reference schemas.** Copyright (c) 2025 Commerce Operations Foundation. MIT License. <https://github.com/commerce-operations-foundation/mcp-reference-server>. The customer, return and inventory entities and their field names are adapted from the onX schemas. Field names are kept as aliases.
- **GS1 Web Vocabulary.** Apache License 2.0. <https://ref.gs1.org/voc/>. The product identity approach (GTIN) follows GS1; referenced by concept only.
- **schema.org.** Creative Commons Attribution-ShareAlike 3.0 licence, credited to the schema.org community and its sponsors. <https://schema.org/docs/terms.html>. `Address` and `ProductVariant` link to the PostalAddress and Product terms; no definitions or text are copied.
- **Neo4j Ontology Graph Specification.** Apache License 2.0. <https://github.com/neo4j/ontology-graph-spec>. The reference ontology is written in this format.

The `Payment` entity is original to this reference ontology; neither UCP nor onX defines it.

## Changes from the sources

The reference ontology re-expresses UCP and onX concepts as graph nodes and relationships, renames the onX return entity to `ProductReturn`, and adds the `Payment` entity described in `ONTOLOGY.json`. Trademarks of the source projects are not licensed by this notice.

## MIT permission notice (onX)

Copyright (c) 2025 Commerce Operations Foundation

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
