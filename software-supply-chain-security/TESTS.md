# Software Supply Chain: Dependencies, Vulnerabilities and Provenance — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.21+ database (Aura or local). No APOC or GDS is needed; `SHORTEST` and quantified path patterns need 5.21 or later.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all twelve CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand. `affected_versions.csv` leaves `fixedVersion` empty where no fix is published; an empty cell becomes no property.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the seven node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Application.name`, `Application.tier`, `Package.name`, `Package.ecosystem`, `PackageVersion.version`, `License.name`, `License.copyleft`, `Build.signed` and `LICENSED_UNDER.acknowledgement`; note whether Import creates existence constraints for them.
6. `LICENSED_UNDER` is imported with `acknowledgement` as its relationship key, so a version that carries the same licence both declared and concluded gets two relationships. Check there are 4,415 `LICENSED_UNDER` relationships, not 3,849.

## Sample-data profile

### How the data was made

The CSVs come from a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261210, Python standard library only); regenerating gives byte-identical files. A companion script (`expectations.py`) recomputes every figure below from the CSVs alone, with its own breadth-first search, so the figures in this file are derived from the CSVs, and the Relate test run agrees with them.

All names and identifiers are synthetic: package and maintainer names are generated syllables, Maven group ids sit under `org.example`, and advisories use the OSV local-database prefix (`x_SYN-<year>-<nnnn>`). No real CVE or GHSA id, package name or person appears.

- **Packages** are spread over three ecosystems (npm, Maven, PyPI) and four levels. Level-0 packages depend on nothing; a package at level n depends only on packages at lower levels in its own ecosystem, so the version graph is acyclic and background trees stay shallow. Popularity within a level follows a Zipf curve, so a few packages are used everywhere and most are used rarely.
- **Versions:** one to six per package, released between January 2019 and November 2026. A version depends on the latest release of each dependency published before it (three times in four), otherwise an earlier one.
- **Scopes:** 3 % of version-to-version edges are `excluded` and 4 % `optional`; 12 % of applications' direct edges are `excluded` and 5 % `optional`. The rest are `required`.
- **Applications:** 40, numbered `APP-101` to `APP-140`: 18 npm, 12 Maven and 10 PyPI. Each declares 12 to 28 direct dependencies in its own ecosystem. Installed trees (excluded edges skipped) range from 57 to 230 versions. Most versions sit within four hops of an application; the deepest shortest route in any tree is 6 hops.
- **Maintainers:** 900, one to four per package. Any background package with a single maintainer that 9 or more applications reach was given a co-maintainer, so the seeded utility is the clear top of the single-maintainer ranking.
- **Licences:** each package takes one permissive or weak-copyleft licence by ecosystem (MIT, ISC, Apache 2.0, BSD, 0BSD, Unlicense, MPL 2.0, EPL 2.0, LGPL); 15 % of versions also carry the same licence as `concluded`. Strong and network copyleft appear only where seeded, and on five background packages that no application reaches at all.
- **Builds:** versions released from 2025-01-01 have a build 93 % of the time, signed 90 % of the time; older versions 55 % and 50 %. Recent background versions that five or more applications install always have a signed build, so the seeded gaps lead the provenance query.
- **Advisories:** 118 background advisories on randomly chosen versions, plus the two seeded ones. Background severities and scores are consistent with each other (CVSS v3 bands); 66 of the 169 affected-version rows have no fixed version.

### Counts

| Label | Nodes |
| ----- | ----- |
| `Application` | 40 |
| `Package` | 1,500 |
| `PackageVersion` | 3,848 |
| `Vulnerability` | 120 |
| `License` | 15 |
| `Maintainer` | 900 |
| `Build` | 2,402 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `DEPENDS_ON` (`Application` → `PackageVersion`) | 835 | `application_dependencies.csv` |
| `DEPENDS_ON` (`PackageVersion` → `PackageVersion`) | 13,624 | `version_dependencies.csv` |
| `VERSION_OF` | 3,848 | `package_versions.csv` |
| `AFFECTED_BY` | 169 | `affected_versions.csv` |
| `LICENSED_UNDER` | 4,415 | `version_licenses.csv` |
| `MAINTAINS` | 3,004 | `package_maintainers.csv` |
| `PRODUCED` | 2,402 | `builds.csv` |

The entry's target scale was 4,000 versions and 15,000 dependency edges; the generator produces 3,848 and 14,459, close enough that the seeded depths and the background density stay as designed.

Scope on application edges: required 693, excluded 101, optional 41. On version edges: required 12,694, excluded 407, optional 523.

Packages by ecosystem: npm 650, Maven 470, PyPI 380. Advisories by severity: medium 45, high 40, low 28, critical 7. `LICENSED_UNDER` by acknowledgement: declared 3,848 (one per version), concluded 567. `LICENSED_UNDER` by the licence's copyleft level: none 4,050, weak 351, strong 11, network 3. Builds: 1,472 signed, 930 unsigned; platforms hosted-ci 1,380, self-hosted-ci 762, workstation 260. Maintainers with MFA on: 627 of 900. Packages with exactly one maintainer: 642, of which 308 are installed by at least one application.

No relationship CSV repeats an endpoint pair, except `version_licenses.csv`, where 566 versions carry the same licence twice (declared and concluded), told apart by `acknowledgement`.

### Seeded signals

All seeded packages are npm or PyPI and are kept out of the background's random choices, so no background route passes through them by accident.

| Signal | Where | Query that finds it |
| ------ | ----- | ------------------- |
| Critical advisory at depth 5, two applications, two routes | `x_SYN-2026-0161` (critical, 9.8, fixed in 1.4.3) affects raidran 1.4.1 and 1.4.2. APP-104 → naetraeth 4.3.7 → peazhairk 3.1.9 → levrar-utils 1.2.0 → daivraes-core 2.2.0 → raidran 1.4.2. APP-111 → plaelear 1.6.7 → siozhais 1.2.6 → tonais 4.9.6 → zicoun 1.6.9 → raidran 1.4.2. | Transitive paths to vulnerable package versions; Applications exposed to a vulnerability |
| Near miss: vulnerable version declared but excluded | APP-116 → vesaepylt 4.5.8 → skysliox 5.9.0 → nutrul-shim 5.6.8 → zhiobex 5.0.7, which declares raidran 1.4.2 as `excluded` and depends on the fixed raidran 1.4.3 as `required` | Applications exposed to a vulnerability (APP-116 absent) |
| Remediation choke points | `x_SYN-2026-0094` (high, 7.5, fixed in 1.0.0) affects cryvourk 0.9.0 and 0.9.1. Every route from APP-102, APP-103, APP-106, APP-108 and APP-113 runs vedriquim 3.4.0 → skotaen-utils 1.2.0 → cryvourk; APP-115's runs teazaen 2.0.0 → skotaen-utils 1.2.0; APP-117's runs kaipabyk 1.1.0 → cryvourk 0.9.0. | Remediation choke points for a vulnerability |
| Near miss: two independent routes | APP-109 reaches cryvourk 0.9.1 through goukloux 2.0.1 and, separately, through vedriquim 3.4.0, so no single version cuts it off | Remediation choke points for a vulnerability (APP-109 under no row) |
| Small utility used by 12 of 40 applications | grybael-kit (single maintainer klacor45, MFA off), reached through four chains: qualoux-kit 2.0.4 at depth 2 (APP-101, APP-105, APP-107, APP-110); sloquedol 1.3.2 at depth 3 (APP-112, APP-114, APP-118, and APP-110 again); hivriox 2.4.1 at depth 5 (APP-103, APP-104, APP-106); dounylt 0.9.7 at depth 6 (APP-108, APP-113) | Blast radius of a compromised package; Single-maintainer packages ranked by reach |
| Near miss: utility reached only through an excluded edge | APP-116 declares qualoux-kit 2.0.4 as `excluded` | Blast radius of a compromised package (APP-116 absent) |
| Maintainer with a second package | klacor45 also maintains grapek, reached at depth 2 through flouklir 1.0.4 by APP-101, APP-102, APP-116 and APP-117, and druzem, which nothing installs | Blast radius of a compromised maintainer account |
| Near miss for the single-maintainer ranking | beskom-utils (maintainers kliklix88 and zyslyx59) is installed by 18 applications, more than any single-maintainer package, and is left out | Single-maintainer packages ranked by reach |
| Strong copyleft at depths 2, 3 and 4 | demyss 2.0.0 and 2.1.0, GPL-3.0-only: APP-131 via dreabal 3.1.1; APP-134 via kloflios-core 4.0.9 → vraesoul 3.4.2; APP-138 via trocucyth-utils 1.8.9 → sasun 4.2.8 → truquus 0.8.2 (to demyss 2.0.0) | Copyleft licences in application dependency trees |
| Concluded licence differs from declared | vraemil-core 0.8.0 declares MIT, concluded GPL-2.0-or-later; APP-135 via sticrix-utils 1.2.3 | Copyleft licences in application dependency trees |
| Relicensing between versions | dadaiflun 3.2.0 is MIT (direct dependency of APP-132, APP-133, APP-135, APP-136, APP-137); dadaiflun 4.0.0 is AGPL-3.0-only (APP-139 via mucrith 0.4.2) | Copyleft licences in application dependency trees |
| Near miss: copyleft excluded | crisark 1.0.0, GPL-2.0-only, declared by APP-140 as `excluded` | Copyleft licences in application dependency trees (APP-140 absent) |
| Near miss: copyleft nobody installs | vrioplu, lustain-client (GPL-3.0-only), traefys, zoufouv-runtime (GPL-2.0-only), daegraerk (AGPL-3.0-only) | Copyleft licences in application dependency trees (absent) |
| Recent release with an unsigned build | grybael-kit 2.0.0, released 2025-08-19, built on a workstation, unsigned | Build provenance gaps in versions in use |
| Recent release with no build | vedriquim 3.4.0, released 2025-02-11 | Build provenance gaps in versions in use |
| Near miss: old release with no build | beskom-utils 1.7.3, released 2021-04-07, installed by 18 applications, before the 2025-01-01 cut-off | Build provenance gaps in versions in use (absent at the cut-off) |

## Dependency footprint of an application

- **Parameters:** `$applicationId = 'APP-104'`.
- **Invariant:** one row per depth from 1 up to the application's deepest installed version, in ascending order; every version is counted once, at its shortest depth; excluded edges are not followed. For APP-104 the critical seeded version (raidran 1.4.2) is one of the vulnerable versions at depth 5.
- **Expected:** 6 rows (derived from the CSVs, matched by the Relate run):

  | depth | versions | packages | vulnerableVersions |
  | ----- | -------- | -------- | ------------------ |
  | 1 | 22 | 22 | 2 |
  | 2 | 84 | 77 | 7 |
  | 3 | 81 | 76 | 3 |
  | 4 | 30 | 26 | 1 |
  | 5 | 4 | 4 | 1 |
  | 6 | 3 | 3 | 0 |

  224 versions in all, 14 of them vulnerable.
- **Sensitivity:** an applicationId that does not exist returns no rows. Following excluded edges as well (dropping the scope filter) would add versions; the filter is what makes the footprint the installed tree rather than the declared one.

## Transitive paths to vulnerable package versions

- **Parameters:** `$applicationId = 'APP-104'`, `$minCvss = 7.0`.
- **Invariant:** every row's route starts at APP-104, follows only non-excluded `DEPENDS_ON`, and ends at a version affected by the row's advisory, with cvssScore at least `$minCvss`; the route is a shortest one. The seeded critical `x_SYN-2026-0161` is returned at depth 5 through naetraeth 4.3.7, peazhairk 3.1.9, levrar-utils 1.2.0 and daivraes-core 2.2.0, and comes first (highest score).
- **Expected:** 5 rows, in this order:

  | vulnerabilityId | severity | cvssScore | package | version | fixedVersion | depth | via |
  | --------------- | -------- | --------- | ------- | ------- | ------------ | ----- | --- |
  | x_SYN-2026-0161 | critical | 9.8 | raidran | 1.4.2 | 1.4.3 | 5 | naetraeth@4.3.7, peazhairk@3.1.9, levrar-utils@1.2.0, daivraes-core@2.2.0 |
  | x_SYN-2025-0005 | high | 8.3 | vusoflith | 2.1.0 | null | 2 | crazheal@2.1.0 |
  | x_SYN-2026-0049 | high | 8.2 | caslund | 1.5.5 | 2.0.0 | 2 | vidyk@1.3.4 |
  | x_SYN-2022-0034 | high | 7.6 | klebrix | 1.3.9 | null | 1 | (none: direct) |
  | x_SYN-2025-0055 | high | 7.1 | nykim | 1.3.0 | null | 2 | vidyk@1.3.4 |

  Every route here is the only shortest one, so the paths are fixed.
- **Sensitivity:** `$minCvss = 0.0` returns 15 rows (14 vulnerable versions, one of them affected by two advisories). `$applicationId = 'APP-111'` with 7.0 also returns `x_SYN-2026-0161` at depth 5, by the second seeded route.

## Applications exposed to a vulnerability

- **Parameters:** `$vulnerabilityId = 'x_SYN-2026-0161'`.
- **Invariant:** returns exactly APP-104 and APP-111, each reaching raidran 1.4.2 at depth 5, by routes that share no intermediate version. APP-116, whose chain reaches raidran 1.4.2 only through an excluded edge, is not returned.
- **Expected:** 2 rows: APP-104 (P0, Mobile API Gateway), via naetraeth 4.3.7, peazhairk 3.1.9, levrar-utils 1.2.0, daivraes-core 2.2.0; APP-111 (P1, Marketing Microsites), via plaelear 1.6.7, siozhais 1.2.6, tonais 4.9.6, zicoun 1.6.9. fixedVersion 1.4.3 and affectedVersionsReached 1 on both.
- **Sensitivity:** `$vulnerabilityId = 'x_SYN-2026-0094'` returns 8 rows: APP-117 (P0, depth 2 via kaipabyk 1.1.0 to cryvourk 0.9.0), APP-108 and APP-113 (P0, depth 3), APP-109 (P1, depth 2 via goukloux 2.0.1), APP-102, APP-103, APP-106 (P2, depth 3 via vedriquim 3.4.0 and skotaen-utils 1.2.0) and APP-115 (P2, depth 3 via teazaen 2.0.0 and skotaen-utils 1.2.0). A background advisory such as `x_SYN-2023-0093` returns 1 row.

## Remediation choke points for a vulnerability

- **Parameters:** `$vulnerabilityId = 'x_SYN-2026-0094'`, `$limit = 10`.
- **Invariant:** skotaen-utils 1.2.0 is first, cutting off APP-102, APP-103, APP-106, APP-108, APP-113 and APP-115; vedriquim 3.4.0 cuts off the same set less APP-115; kaipabyk 1.1.0 cuts off only APP-117 and teazaen 2.0.0 only APP-115. APP-109 appears in no row's applications. No affected version (cryvourk) is listed.
- **Expected:** 4 rows, in this order: skotaen-utils 1.2.0 (6), vedriquim 3.4.0 (5), kaipabyk 1.1.0 (1), teazaen 2.0.0 (1). The applications list in each row is a set; its order is not fixed. Each row's routes holds one route per listed application, each passing through the row's version.
- **Sensitivity:** `$vulnerabilityId = 'x_SYN-2026-0161'` returns 8 rows, each cutting off one application: the four intermediate versions of APP-104's chain and the four of APP-111's; with `$limit = 5` which five of these tied rows come back follows purl order (daivraes-core, levrar-utils, naetraeth, peazhairk, plaelear).

## Blast radius of a compromised package

- **Parameters:** `$packageId = 'pkg:npm/grybael-kit'`.
- **Invariant:** returns exactly the 12 seeded applications — APP-101, APP-103, APP-104, APP-105, APP-106, APP-107, APP-108, APP-110, APP-112, APP-113, APP-114, APP-118 — and not APP-116 (excluded edge). Depths are fixed by the seeded chains: 2 for the qualoux-kit group, 3 for the sloquedol group, 5 for the hivriox group, 6 for the dounylt group, and APP-110, which is in two groups, at 2.
- **Expected:** 12 rows, ordered by tier then depth:

  | applicationId | tier | version | depth | via |
  | ------------- | ---- | ------- | ----- | --- |
  | APP-101 | P0 | 1.1.0 | 2 | qualoux-kit@2.0.4 |
  | APP-110 | P0 | 1.1.0 | 2 | qualoux-kit@2.0.4 |
  | APP-114 | P0 | 2.0.0 | 3 | sloquedol@1.3.2, brybror-parse@3.4.6 |
  | APP-118 | P0 | 2.0.0 | 3 | sloquedol@1.3.2, brybror-parse@3.4.6 |
  | APP-104 | P0 | 1.0.0 | 5 | hivriox@2.4.1, faivrom@0.5.4, slezhion@2.7.9, gekozas@1.2.9 |
  | APP-108 | P0 | 2.0.0 | 6 | dounylt@0.9.7, brygion@1.7.9, drekleark@1.9.3, deagilt-lite@2.5.2, slioklyss@0.2.5 |
  | APP-113 | P0 | 2.0.0 | 6 | as APP-108 |
  | APP-112 | P1 | 2.0.0 | 3 | sloquedol@1.3.2, brybror-parse@3.4.6 |
  | APP-105 | P2 | 1.1.0 | 2 | qualoux-kit@2.0.4 |
  | APP-107 | P2 | 1.1.0 | 2 | qualoux-kit@2.0.4 |
  | APP-103 | P2 | 1.0.0 | 5 | as APP-104 |
  | APP-106 | P2 | 1.0.0 | 5 | as APP-104 |

  Each of these is the only shortest route for its application, so the paths are fixed.
- **Sensitivity:** `$packageId = 'pkg:npm/beskom-utils'` (the two-maintainer near miss) returns 18 rows. `pkg:npm/druzem` returns no rows: nothing installs it.

## Blast radius of a compromised maintainer account

- **Parameters:** `$maintainerId = 'klacor45'`.
- **Invariant:** returns the 12 applications of the package blast radius plus APP-102, APP-116 and APP-117, which reach only grapek; 15 in all. Every route ends `VERSION_OF` a package and `MAINTAINS` from klacor45. mfaEnabled is false on every row. druzem contributes nothing.
- **Expected:** 15 rows. Depth and package per application: APP-101 depth 2 (grybael-kit and grapek tie at depth 2; which one is shown is not fixed), APP-110 2 grybael-kit, APP-117 2 grapek, APP-114 3, APP-118 3, APP-104 5, APP-108 6, APP-113 6, APP-112 3 (all grybael-kit), APP-102 2 grapek, APP-105 2, APP-107 2 (grybael-kit), APP-116 2 grapek, APP-103 5, APP-106 5 (grybael-kit). grapek is reached at version 0.3.0 through flouklir 1.0.4.
- **Sensitivity:** APP-116 appears here although the package blast radius for grybael-kit leaves it out: it reaches the same account through a different package. A maintainer of only background packages, such as `croplen50`, returns their packages' footprint.

## Single-maintainer packages ranked by reach

- **Parameters:** `$limit = 10`.
- **Invariant:** grybael-kit is first, with 12 applications, maintainer klacor45 and mfaEnabled false; every row has exactly one maintainer; beskom-utils (two maintainers, 18 applications) is never returned; rows are ordered by applications descending, then packageId.
- **Expected:** 10 rows: grybael-kit (12, shallowestDepth 2), then nine packages with 8 applications each, in packageId order: org.example.peabryss:gaquux-runtime, org.example.piolaess:pouvystil-runtime, org.example.troflex:butros (Maven), brybror-parse, forior, levrar-utils, mostoul-parse, muticolt (npm), breabrath (PyPI). Fifteen packages tie at 8; the tie-break by packageId decides which nine appear.
- **Sensitivity:** with no effective limit the query returns 308 rows, one per single-maintainer package that any application installs. The tie at 8 is wide because the generator gave every single-maintainer background package reaching 9 or more applications a co-maintainer, to keep the seeded utility clear at the top; on real data expect a smoother tail.

## Copyleft licences in application dependency trees

- **Parameters:** `$copyleftLevels = ['strong', 'network']`.
- **Invariant:** returns APP-131, APP-134 and APP-138 through demyss (GPL-3.0-only, declared), APP-135 through vraemil-core 0.8.0 (GPL-2.0-or-later, concluded), and APP-139 through dadaiflun 4.0.0 (AGPL-3.0-only); never APP-140 (crisark excluded), never the applications that install only dadaiflun 3.2.0 (MIT), and never a package no application installs.
- **Expected:** 5 rows:

  | applicationId | package | version | licenseId | copyleft | acknowledgement | depth | via |
  | ------------- | ------- | ------- | --------- | -------- | --------------- | ----- | --- |
  | APP-131 | demyss | 2.1.0 | GPL-3.0-only | strong | declared | 2 | dreabal@3.1.1 |
  | APP-134 | demyss | 2.1.0 | GPL-3.0-only | strong | declared | 3 | kloflios-core@4.0.9, vraesoul@3.4.2 |
  | APP-135 | vraemil-core | 0.8.0 | GPL-2.0-or-later | strong | concluded | 2 | sticrix-utils@1.2.3 |
  | APP-138 | demyss | 2.0.0 | GPL-3.0-only | strong | declared | 4 | trocucyth-utils@1.8.9, sasun@4.2.8, truquus@0.8.2 |
  | APP-139 | dadaiflun | 4.0.0 | AGPL-3.0-only | network | declared | 2 | mucrith@0.4.2 |
- **Sensitivity:** adding `'weak'` returns 409 rows (MPL, EPL and LGPL are common in the background) and takes noticeably longer; `['network']` alone returns APP-139 only.

## Build provenance gaps in versions in use

- **Parameters:** `$releasedSince = '2025-01-01T00:00:00Z'`, `$limit = 10`.
- **Invariant:** every row is a version released on or after the cut-off that at least one application installs, with no build or only unsigned builds. grybael-kit 2.0.0 (unsigned build) and vedriquim 3.4.0 (no build recorded) are the first two rows, each with 6 applications. beskom-utils 1.7.3 (released 2021) is not returned.
- **Expected:** 10 rows: grybael-kit 2.0.0 (unsigned, workstation, 6), vedriquim 3.4.0 (no build, 6), fecraetix-lite 3.10.0 (unsigned, 4), gaiciv 3.6.5 (no build, 4), fesem 2.9.1 (unsigned, 3), org.example.briozhor:zhyplaes 4.9.0, org.example.hubrailt:maifaex-api 1.2.3, org.example.toplyv:treazyl 4.8.5, zouklouss 1.6.9 (unsigned, 2 each), and org.example.diogeass:leaflex 1.2.1 (unsigned, 1, first by purl of the eight versions with 1).
- **Sensitivity:** with no effective limit the cut-off returns 18 rows. `$releasedSince = '2000-01-01T00:00:00Z'` returns 784 rows, headed by beskom-utils 1.7.3 (no build recorded, 18 applications): older releases are the backlog, not a breach of a rule that did not apply yet.

## Review items

Inferred annotations, aliases and value lists not confirmed by a domain owner. Each needs a reviewer to confirm or correct the wording in `ONTOLOGY.json` (and the same wording where `SKILL.md`, `QUERIES.cypher` or `human_description.md` repeats it).

- TODO(review): inferred description — `nodes.Package.properties.packageId`: the `pattern` (versionless purl, no `@`) and the reading that the key is the purl without version, qualifiers or subpath.
- TODO(review): inferred description — `nodes.PackageVersion.properties.purl`: the `pattern` (purl with `@version`) and that the versioned purl is the key.
- TODO(review): inferred description — `nodes.PackageVersion.properties.releasedAt`: publication time to the registry, in UTC.
- TODO(review): inferred description — `nodes.Vulnerability.properties.cvssScore`: a 0.0–10.0 CVSS base score with the CVSS version not recorded.
- TODO(review): inferred description — `nodes.Vulnerability.properties.severity`: lower-case CycloneDX severity values as the `one_of`.
- TODO(review): inferred description — `nodes.License.properties.copyleft`: the four-level classification (`none`, `weak`, `strong`, `network`) and its `one_of` are this package's own, not taken from a standard.
- TODO(review): inferred description — `nodes.Maintainer`: account-level reading (one node per registry account) and the alias `Publisher`.
- TODO(review): inferred description — `nodes.Maintainer.properties.mfaEnabled`: empty means not known.
- TODO(review): inferred description — `nodes.Build`: simplified provenance record and the alias `Build provenance`.
- TODO(review): inferred description — `nodes.Build.properties.platform`: the three labels `hosted-ci`, `self-hosted-ci`, `workstation`, kept as an open set without `one_of`.
- TODO(review): inferred description — `nodes.Build.properties.signed`: signature or signed provenance attestation, either counts.
- TODO(review): inferred description — `relationships.appDependsOn.properties.scope` and `relationships.versionDependsOn.properties.scope`: CycloneDX's component scope placed on the dependency edge, and a missing value read as `required`.
- TODO(review): inferred description — `relationships.licensedUnder.properties.acknowledgement`: concluded read as the reviewer's view of what actually applies.
- TODO(review): inferred description — `relationships.maintains`: `min_count: 1` at both ends.
- TODO(review): inferred description — `relationships.produced`: `from.count: 1` (one version per build).
- TODO(review): inferred description — `relationships.versionOf`: `to.min_count: 1` (every package has a version).
- TODO(review): inferred description — aliases `Library` (`nodes.Package`), `Component` and `Release` (`nodes.PackageVersion`), `Advisory` and `Security advisory` (`nodes.Vulnerability`), `Package URL` (`packageId`, `purl`).
