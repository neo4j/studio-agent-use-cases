# Software Supply Chain: Dependencies, Vulnerabilities and Provenance

Trace how a vulnerable, compromised or copyleft open-source package reaches your applications through their dependency trees, and see which maintainers and builds you are trusting along the way.

## Overview

### Software supply chain security

Almost every application today is assembled from open-source packages, and each of those packages depends on others. An application's own manifest names a few dozen direct dependencies; what it actually installs is often several hundred package versions, most of them pulled in transitively, three, four or more hops away from anything a developer chose.

The teams responsible for that software — application and product security, platform engineering, and open-source programme offices — have to answer questions that cut across the whole tree:

- When a new security advisory is published, which applications install an affected version, and through which chain of dependencies?
- When a package or a maintainer's account is compromised, how far does the damage reach?
- Which licences, including copyleft licences that carry obligations on distribution, are buried in a product?
- Can each release be traced to a build that signed what it produced?

A software bill of materials (SBOM) lists the components; the hard part is following the connections between them. A flat list shows that a vulnerable version is present, but not the chain of packages that brings it in, which is what an engineer has to change.

### What it helps with

The reference ontology turns bills of materials, advisories, licences, maintainer lists and build records into one connected structure, so exposure, blast radius and provenance questions become walks along dependency chains.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| An advisory lands and nobody knows which products are affected | Walks every application's dependency tree to the affected versions and returns the shortest chain for each, ranked by the application's criticality |
| An engineer knows a vulnerable version is present but not why | Shows the route from the application, through each intermediate package, to the vulnerable version, so the right direct dependency can be upgraded or overridden |
| Too many applications to fix one by one | Finds the intermediate versions that every route to the vulnerability passes through, where one upgrade cuts off many applications at once |
| A package or maintainer account is reported compromised | Walks dependencies backwards from the package, or from every package the account can publish, to the applications that install them |
| Critical code depends on one person | Ranks packages that a single maintainer can publish by how many applications reach them, alongside whether that account uses multi-factor authentication |
| Copyleft obligations hidden deep in a dependency tree | Finds where licences at a chosen copyleft level enter each application's tree, distinguishing licences the authors declared from ones a review concluded |
| Releases in use that cannot be traced to a trusted build | Lists recent versions that applications install with no recorded build or no signed one |
| Dependencies declared but deliberately not installed | Every walk skips a dependency marked as excluded by a resolution override, so it neither raises false alarms nor hides a real route |

## Ontology

The reference ontology centres on the package version: the concrete release an application installs. Applications depend on versions, and versions depend on other versions, forming the dependency tree every question walks. Each version belongs to a package, may be affected by advisories, carries one or more licences and may have been produced by a build; packages are published by maintainers. Its vocabulary follows the CycloneDX bill-of-materials standard and the Open Source Vulnerability (OSV) format, with SPDX relationship names recognised as alternatives; maintainers and builds are additions those standards do not describe in this form.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Application` | A deployed business application, owned by a business unit and ranked by criticality, whose bill of materials names the versions it depends on directly; where every dependency walk starts |
| `Package` | A named software package in one ecosystem, independent of any release: what a registry hosts and a maintainer publishes, identified by its version-free package URL |
| `PackageVersion` | One released version of a package, the concrete artefact that gets installed; dependencies, vulnerabilities, licences and builds attach here because they change between releases |
| `Vulnerability` | A published security advisory: one weakness, how severe it is, and the versions it affects |
| `License` | A software licence, identified by its SPDX identifier and classified by how far its share-alike obligation reaches |
| `Maintainer` | A person's account with the right to publish new versions of a package to its registry |
| `Build` | A recorded build run that produced a version's published artefact, with where it ran and whether its output was signed |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Application` | `applicationId` | String | Unique identifier for the application in the application portfolio or CMDB |
| `Application` | `name` | String | Business name of the application; required |
| `Application` | `tier` | String | Business criticality tier, `P0` (most critical) to `P3` (least), assigned by the business; required |
| `Application` | `businessUnit` | String | Business unit accountable for the application, used to route findings; free-form |
| `Package` | `packageId` | String | Package URL (purl) without a version, qualifiers or subpath; stable across releases |
| `Package` | `name` | String | Package name as its registry shows it (for Maven, group and artifact joined by a colon); required |
| `Package` | `ecosystem` | String | Ecosystem the package is published in, as an OSV ecosystem name such as `npm`, `PyPI` or `Maven`; decides how versions are ordered; required |
| `PackageVersion` | `purl` | String | Package URL of this version: the package's purl, then `@` and the version |
| `PackageVersion` | `version` | String | Version string as the ecosystem publishes it, compared by the ecosystem's own ordering rules; required |
| `PackageVersion` | `releasedAt` | Date and time | When the version was published to its registry, in UTC |
| `Vulnerability` | `vulnerabilityId` | String | Advisory identifier: the publishing database's prefix, a hyphen and its own id; local or private advisories carry the `x_` prefix |
| `Vulnerability` | `summary` | String | One-line statement of the weakness |
| `Vulnerability` | `severity` | String | Qualitative severity: `critical`, `high`, `medium`, `low`, `info`, `none` or `unknown` |
| `Vulnerability` | `cvssScore` | Decimal | CVSS base score from 0.0 to 10.0, higher being more severe; the CVSS version is not recorded |
| `Vulnerability` | `publishedAt` | Date and time | When the advisory was first published, in UTC |
| `License` | `licenseId` | String | SPDX licence identifier, short form, case-sensitive |
| `License` | `name` | String | Full name of the licence; required |
| `License` | `copyleft` | String | How far the share-alike obligation reaches: `none` (permissive), `weak` (changes to the licensed files or library must be shared), `strong` (the whole distributed work must use the same licence) or `network` (as strong, and also triggered by offering the software over a network); a reading of the licence terms, not legal advice; required |
| `Maintainer` | `maintainerId` | String | Account name of the maintainer on the package registry |
| `Maintainer` | `mfaEnabled` | True or false | Whether the account has multi-factor authentication turned on; empty when not known |
| `Build` | `buildId` | String | Unique identifier for the build record |
| `Build` | `platform` | String | Kind of environment that ran the build: a third-party hosted CI service, the maintainers' own CI runners, or a maintainer's own machine; other labels may appear |
| `Build` | `signed` | True or false | Whether the build's output carries a verifiable signature or signed provenance attestation; required |
| `Build` | `finishedAt` | Date and time | When the build finished, in UTC |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `DEPENDS_ON` | `Application` → `PackageVersion` | A version the application declares directly in its manifest or bill of materials. An application may have many; a version may be a direct dependency of many applications or none |
| `DEPENDS_ON` | `PackageVersion` → `PackageVersion` | A version this version depends on, as resolved; the edge transitive walks follow. A version may depend on many and be depended on by many, or none |
| `VERSION_OF` | `PackageVersion` → `Package` | The package a release belongs to. Every version belongs to exactly one package; every package has at least one version |
| `AFFECTED_BY` | `PackageVersion` → `Vulnerability` | The version is affected by the advisory. A version may have many advisories or none; an advisory may affect many versions, of one package or several |
| `LICENSED_UNDER` | `PackageVersion` → `License` | A licence that applies to the version. Every version is expected to carry its declared licence; a concluded one may sit beside it and differ. A licence may apply to many versions |
| `MAINTAINS` | `Maintainer` → `Package` | The maintainer can publish versions of the package. Every maintainer maintains at least one package and every package has at least one maintainer; a package with only one depends on that single account |
| `PRODUCED` | `Build` → `PackageVersion` | The version a build produced. Every build produces exactly one version; a version may have several builds or none, and one with no build, or none signed, has no verifiable provenance |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `DEPENDS_ON` (`Application` → `PackageVersion`) | `scope` | String | How the declared dependency is resolved: `required` (installed), `optional` (installed only when a feature or platform calls for it) or `excluded` (declared but removed by a resolution override, so not installed); missing means required, and walks skip excluded dependencies |
| `DEPENDS_ON` (`PackageVersion` → `PackageVersion`) | `scope` | String | The same three values with the same meaning, for a version's own dependency |
| `AFFECTED_BY` | `fixedVersion` | String | The earliest version of the same package without the weakness; empty when no fix is published |
| `LICENSED_UNDER` | `acknowledgement` | String | Whose word the licence rests on: `declared` (stated by the package's authors) or `concluded` (found by analysing the code, the reviewer's view of what applies); a version may carry one of each; required |
