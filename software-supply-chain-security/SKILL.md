---
name: software-supply-chain-security
description: Software supply chain security for application security, product security, platform engineering and open-source programme office teams. Relates applications to the package versions they depend on, directly and transitively, and each version to its package, security advisories, declared and concluded licences, maintainers and builds. Traces the dependency chain that pulls a vulnerable version into an application, lists the applications an advisory, a compromised package or a hijacked maintainer account reaches, finds the single dependency whose upgrade cuts off the most exposure, ranks single-maintainer packages by reach, shows where copyleft licences enter a dependency tree, and lists versions in use without signed build provenance. Vocabulary from CycloneDX 1.7 and the Open Source Vulnerability (OSV) format, with SPDX 3.0.1 relationship names as aliases.
metadata:
  neo4j-card-title: "Software Supply Chain: Dependencies, Vulnerabilities and Provenance"
  neo4j-card-category: Cybersecurity
  neo4j-card-description: Trace how vulnerable, compromised or copyleft packages reach your applications through their dependency trees, and find the maintainers and builds you are trusting.
---

# Software Supply Chain: Dependencies, Vulnerabilities and Provenance

Use this skill for application and product security, platform engineering and open-source programme office work on software dependencies: SBOM analysis, advisory triage, compromised-package response, maintainer risk, licence compliance and build provenance.

Source references:

- <https://neo4j.com/developer/industry-use-cases/cybersecurity/software-supply-chain-security/>
- <https://cyclonedx.org/docs/1.7/json/>
- <https://ossf.github.io/osv-schema/>
- <https://github.com/spdx/spdx-3-model/tree/3.0.1>

The sample data is synthetic: packages, maintainers, advisories and builds are invented, and no identifier refers to a real CVE, GHSA or package. Results are leads for an engineer to check, not a complete vulnerability assessment, and licence results are not legal advice.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: most of what an application installs arrives transitively, several hops below what its manifest names, so "are we exposed?" and "who is exposed?" are path questions — the chain that pulls a version in is what an engineer has to change.
- The sample: synthetic applications and their dependency trees across npm, Maven and PyPI, with seeded patterns the queries look for — a critical advisory buried several hops deep, a small single-maintainer utility many applications depend on, copyleft entering a tree, and recent releases without signed builds.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own SBOM and advisory data, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- `Application` declares `DEPENDS_ON` to the `PackageVersion`s in its SBOM; each `PackageVersion` `DEPENDS_ON` others, which is the chain every walk follows. `scope` on `DEPENDS_ON` is `required`, `optional` or `excluded`; an `excluded` dependency is declared but not installed, and every query skips it.
- `PackageVersion` (key `purl`, the versioned package URL) is `VERSION_OF` one `Package` (key `packageId`, the versionless purl, with `ecosystem`). Versions are `AFFECTED_BY` `Vulnerability` advisories (`severity`, `cvssScore`, and `fixedVersion` on the relationship) and `LICENSED_UNDER` `License`s (`copyleft` level; `acknowledgement` on the relationship says declared or concluded).
- `Maintainer` `MAINTAINS` `Package` (`mfaEnabled` on the account); `Build` `PRODUCED` one `PackageVersion` (`signed`, `platform`).
- `Maintainer`, `MAINTAINS` and `Build` are additions to the source standards, which have no maintainer or simplified build record. `scope` sits on the dependency edge rather than on the component, so one version can be installed by one application and excluded by another. `Application` follows the reference ontology of the Attack Path Analysis package.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias often names the user's equivalent label), and never contradict them.
- Out of scope: host and network reachability belongs to the Attack Path Analysis package, and adversary techniques and defensive coverage to Threat-Informed Defence: ATT&CK Techniques and Control Coverage. Point the user there rather than rebuilding those queries here.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Dependency root | `Application` | An identifier and a criticality ranking, with dependency edges to the versions it declares |
| Resolved component | `PackageVersion` | A versioned identity (purl or name and version) and directed dependency edges to other versions, with a way to mark a dependency as not installed |
| Component identity across releases | `Package` | A version-free identity that groups releases, so a compromise or a maintainer applies to every version |
| Finding on a version | `Vulnerability`, `License` | An edge from the exact version it applies to, carrying a score or a classification to filter on |
| Publish authority | `Maintainer` | An edge to each package the account can publish; an MFA flag sharpens the ranking |
| Provenance record | `Build` | An edge to the version it produced and a signed flag |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the CycloneDX, OSV or SPDX sources, licensing, copyright or attribution, or exactly what was taken from each standard and how it was changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Queries need Neo4j 5.21 or later (`SHORTEST` and quantified path patterns). No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of the `@sample` anchor (for example its `$applicationId`) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself (the choke-point query returns `routes`, a list of them). Show it as a graph where the client can draw one, alongside the table of names.
- Dependency walks are bounded at eight `DEPENDS_ON` hops and return one shortest route per pair of ends. A route by fewest hops is one way the version arrives, not the only one; where routes tie, which one is shown is not fixed. If a tree is deeper than the bound, raise it.
- Copyleft results are a list for review: whether an obligation applies depends on how the application is distributed and linked. Do not present them as legal conclusions.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
