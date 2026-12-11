// # Software Supply Chain: Dependencies, Vulnerabilities and Provenance — Query Guidance

// Cypher for the `software-supply-chain-security` use case. Every query references only labels, relationship types and properties defined in the reference ontology (`ONTOLOGY.json`). No query writes to the database.

// ## Prerequisites

// - Neo4j 5.21 or later with Cypher 5, for `SHORTEST` path selectors and quantified path patterns. No APOC or Graph Data Science required.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the bundled `sample-data/` CSVs, or the user's own SBOM, advisory, licence, maintainer and build data mapped onto the reference ontology.
// - Dependency walks follow `DEPENDS_ON` from an `Application` through `PackageVersion` nodes. Every walk skips a `DEPENDS_ON` whose `scope` is `excluded` (declared but removed by a resolution override, so not installed) and reads a missing `scope` as `required`.
// - Walks are bounded at eight `DEPENDS_ON` hops. Real dependency trees are usually shallower; a tree deeper than the bound makes a reachable version look unreachable, so raise the bound if a result looks incomplete.
// - `SHORTEST 1` returns one shortest route per pair of ends. Where several routes tie on length, which one comes back is up to the engine; the hop count and the ends do not change.
// - Depth counts `DEPENDS_ON` hops from the application: a direct dependency is at depth 1.
// - No `SETUP.md` statements are needed, and no query creates a label, relationship type or property.
// - Queries run from one application's dependency tree, through exposure and blast-radius questions, to portfolio-wide rankings.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Dependency footprint of an application

/*
 * @name           Dependency footprint of an application
 * @description    Walks one application's dependency tree and counts, for
 *                 each depth, the package versions it installs, the distinct
 *                 packages they belong to, and how many of those versions
 *                 carry at least one advisory. Each version is counted once,
 *                 at the depth of its shortest route.
 * @params         applicationId - Application.applicationId of the application.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per depth: depth (DEPENDS_ON hops from the
 *                 application, 1 = direct), versions, packages, and
 *                 vulnerableVersions. No rows when the applicationId does
 *                 not exist or the application declares no dependencies.
 * @usage          The first look at an application: how wide and how deep
 *                 its tree is, and where vulnerable versions sit. Most of a
 *                 tree is usually transitive, which is what a manifest alone
 *                 does not show. Follow with Transitive paths to vulnerable
 *                 package versions for the routes themselves.
 * @tags           dependency, sbom, footprint, aggregate
 * @sample         Bundled sample data only: $applicationId = 'APP-104'
 *                 (Mobile API Gateway) returns 6 rows, depths 1 to 6: 22,
 *                 84, 81, 30, 4 and 3 versions, with 2, 7, 3, 1, 1 and 0
 *                 vulnerable versions.
 */
MATCH (a:Application {applicationId: $applicationId})
MATCH p = SHORTEST 1 (a)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v:PackageVersion)
WITH length(p) AS depth, v
MATCH (v)-[:VERSION_OF]->(pkg:Package)
RETURN depth, count(v) AS versions, count(DISTINCT pkg) AS packages,
       count(CASE WHEN EXISTS { (v)-[:AFFECTED_BY]->(:Vulnerability) } THEN v END) AS vulnerableVersions
ORDER BY depth;

// ## Transitive paths to vulnerable package versions

/*
 * @name           Transitive paths to vulnerable package versions
 * @description    For one application, finds every package version in its
 *                 dependency tree that an advisory at or above a CVSS score
 *                 affects, and returns the shortest dependency chain that
 *                 pulls each one in.
 * @params         applicationId - Application.applicationId of the application.
 *                 minCvss - Lowest Vulnerability.cvssScore to report, 0.0 to
 *                     10.0. Start at 7.0, the lower bound of the high band in
 *                     CVSS v3, and lower it for a full inventory.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per affected version and advisory: vulnerabilityId,
 *                 severity, cvssScore, package, version, fixedVersion (null
 *                 when no fix is published), depth, via (the purls between
 *                 the application and the affected version), and p, the
 *                 route itself, for display. Ordered by cvssScore
 *                 descending, then depth.
 * @usage          Answers "how does this application pull in that vulnerable
 *                 version?" The via list is what an engineer needs to act:
 *                 the direct dependency to upgrade or override is its first
 *                 entry, and a deep route usually means waiting for, or
 *                 pushing, fixes through each package in between. The route
 *                 shown is the shortest; a version can also arrive by longer
 *                 ones (see Remediation choke points for a vulnerability).
 *                 An excluded dependency is not followed, so a version
 *                 removed by an override is not reported.
 * @tags           vulnerability, dependency, route, path
 * @sample         Bundled sample data only: $applicationId = 'APP-104',
 *                 $minCvss = 7.0 returns 5 rows; the first is the critical
 *                 x_SYN-2026-0161 in raidran 1.4.2 at depth 5, through
 *                 naetraeth, peazhairk, levrar-utils and daivraes-core,
 *                 fixed in 1.4.3.
 */
MATCH (a:Application {applicationId: $applicationId})
MATCH p = SHORTEST 1 (a)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v:PackageVersion)
WHERE EXISTS { (v)-[:AFFECTED_BY]->(:Vulnerability) }
MATCH (v)-[af:AFFECTED_BY]->(x:Vulnerability)
WHERE x.cvssScore >= $minCvss
MATCH (v)-[:VERSION_OF]->(pkg:Package)
RETURN x.vulnerabilityId AS vulnerabilityId, x.severity AS severity, x.cvssScore AS cvssScore,
       pkg.name AS package, v.version AS version, af.fixedVersion AS fixedVersion,
       length(p) AS depth, [n IN nodes(p)[1..-1] | n.purl] AS via, p
ORDER BY cvssScore DESC, depth, vulnerabilityId;

// ## Applications exposed to a vulnerability

/*
 * @name           Applications exposed to a vulnerability
 * @description    Starts from one advisory and finds every application whose
 *                 dependency tree installs a version it affects, with the
 *                 shortest route from the application to an affected version.
 * @params         vulnerabilityId - Vulnerability.vulnerabilityId of the advisory.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exposed application: applicationId,
 *                 application, tier, reaches (purl of the affected version
 *                 on the shortest route), fixedVersion, depth, via (the
 *                 purls in between), affectedVersionsReached (how many
 *                 affected versions the application installs), and p, the
 *                 route itself, for display. Ordered by tier, then depth.
 * @usage          The first question on the day an advisory lands: who is
 *                 exposed, how critical they are, and through what. When
 *                 several affected versions are reached, the row shows the
 *                 one with the shortest route. Excluded dependencies are not
 *                 followed, so an application that overrides the affected
 *                 version away is not listed.
 * @tags           vulnerability, exposure, route, path
 * @sample         Bundled sample data only: $vulnerabilityId =
 *                 'x_SYN-2026-0161' returns 2 rows, APP-104 (P0) and APP-111
 *                 (P1), each reaching raidran 1.4.2 at depth 5 by a
 *                 different route.
 */
MATCH (x:Vulnerability {vulnerabilityId: $vulnerabilityId})<-[af:AFFECTED_BY]-(v:PackageVersion)
MATCH p = SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v)
WITH a, v, af, p
ORDER BY length(p), v.purl
WITH a, collect(v)[0] AS v, collect(af)[0] AS af, collect(p)[0] AS p, count(*) AS affectedVersionsReached
RETURN a.applicationId AS applicationId, a.name AS application, a.tier AS tier,
       v.purl AS reaches, af.fixedVersion AS fixedVersion, length(p) AS depth,
       [n IN nodes(p)[1..-1] | n.purl] AS via, affectedVersionsReached, p
ORDER BY tier, depth, applicationId;

// ## Remediation choke points for a vulnerability

/*
 * @name           Remediation choke points for a vulnerability
 * @description    For one advisory, finds the package versions that every
 *                 route from an exposed application to an affected version
 *                 passes through: upgrading or removing one of them cuts
 *                 those applications off from the vulnerable code without
 *                 waiting for each application to change. Ranks them by how
 *                 many applications they cut off.
 * @params         vulnerabilityId - Vulnerability.vulnerabilityId of the advisory.
 *                 limit - Maximum rows. Start at 10, a reviewable list.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per choke point: package, version, purl,
 *                 applicationsCutOff, applications (their applicationIds),
 *                 and routes, the shortest route from each of those
 *                 applications through the choke point, for display.
 *                 Ordered by applicationsCutOff descending.
 * @usage          The removal is a predicate, not a change to the data: a
 *                 version counts as a choke point for an application when no
 *                 route of up to eight hops reaches an affected version
 *                 without it. The affected versions themselves are not
 *                 listed: replacing them is the fix this query looks for
 *                 alternatives to. An application with two independent
 *                 routes appears under no choke point, which is the point:
 *                 it needs two fixes. A bound that is too small can hide a
 *                 longer alternative route and overstate a choke point.
 * @tags           vulnerability, remediation, choke-point, failure, path
 * @sample         Bundled sample data only: $vulnerabilityId =
 *                 'x_SYN-2026-0094', $limit = 10 returns 4 rows:
 *                 skotaen-utils 1.2.0 cuts off 6 applications, vedriquim
 *                 3.4.0 cuts off 5, kaipabyk 1.1.0 and teazaen 2.0.0 one
 *                 each; APP-109 appears in none.
 */
MATCH (x:Vulnerability {vulnerabilityId: $vulnerabilityId})<-[:AFFECTED_BY]-(v:PackageVersion)
MATCH p = SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v)
WITH x, a, p
ORDER BY length(p)
WITH x, a, collect(p)[0] AS p
UNWIND nodes(p)[1..-1] AS c
WITH x, a, p, c
WHERE NOT EXISTS {
  MATCH SHORTEST 1 (a)((s)-[d:DEPENDS_ON]->(n) WHERE coalesce(d.scope, 'required') <> 'excluded' AND n <> c){1,8}(y:PackageVersion)-[:AFFECTED_BY]->(x)
}
WITH c, collect(a.applicationId) AS applications, collect(p) AS routes
MATCH (c)-[:VERSION_OF]->(pkg:Package)
RETURN pkg.name AS package, c.version AS version, c.purl AS purl,
       size(applications) AS applicationsCutOff, applications, routes
ORDER BY applicationsCutOff DESC, purl
LIMIT $limit;

// ## Blast radius of a compromised package

/*
 * @name           Blast radius of a compromised package
 * @description    Starts from one package, assumed compromised (a malicious
 *                 release, a hijacked account, a poisoned build), and walks
 *                 the dependency graph backwards to every application that
 *                 installs any version of it, with the shortest route.
 * @params         packageId - Package.packageId, the versionless package URL.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exposed application: applicationId,
 *                 application, tier, version (the version on the shortest
 *                 route), depth, via (the purls between the application and
 *                 that version), and p, the route itself, ending at the
 *                 package, for display. Ordered by tier, then depth.
 * @usage          Answers "if this package is compromised, who is exposed,
 *                 and through which of our direct dependencies?" A small
 *                 utility deep in the graph can reach more applications
 *                 than its own popularity suggests, which only the walk
 *                 shows. Where an application installs several versions, or
 *                 reaches the package by routes of equal length, the version
 *                 and route shown are one of them. Excluded dependencies are
 *                 not followed.
 * @tags           dependency, blast-radius, compromise, path
 * @sample         Bundled sample data only: $packageId =
 *                 'pkg:npm/grybael-kit' returns 12 rows, at depths 2, 3, 5
 *                 and 6; APP-116, whose only route is through an excluded
 *                 dependency, is not among them.
 */
MATCH (pkg:Package {packageId: $packageId})
MATCH p = SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v:PackageVersion)-[:VERSION_OF]->(pkg)
RETURN a.applicationId AS applicationId, a.name AS application, a.tier AS tier,
       v.version AS version, length(p) - 1 AS depth,
       [n IN nodes(p)[1..-2] | n.purl] AS via, p
ORDER BY tier, depth, applicationId;

// ## Blast radius of a compromised maintainer account

/*
 * @name           Blast radius of a compromised maintainer account
 * @description    Starts from one maintainer account, assumed taken over,
 *                 and finds every application that installs a version of
 *                 any package the account can publish, with the shortest
 *                 route from the application to the account.
 * @params         maintainerId - Maintainer.maintainerId of the account.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exposed application: applicationId,
 *                 application, tier, package and version (the ones on the
 *                 shortest route), depth (DEPENDS_ON hops to that version),
 *                 mfaEnabled for the account, and p, the route itself,
 *                 through VERSION_OF and MAINTAINS to the maintainer, for
 *                 display. Ordered by tier, then depth.
 * @usage          An account takeover reaches every package the account can
 *                 publish, so this is usually wider than the blast radius
 *                 of any one of its packages. When an application reaches
 *                 several of the account's packages at the same depth, the
 *                 one shown is not fixed. Excluded dependencies are not
 *                 followed.
 * @tags           maintainer, blast-radius, compromise, path
 * @sample         Bundled sample data only: $maintainerId = 'klacor45'
 *                 returns 15 rows: the 12 applications that reach
 *                 grybael-kit and 3 more that reach only grapek; mfaEnabled
 *                 is false.
 */
MATCH (m:Maintainer {maintainerId: $maintainerId})
MATCH p = SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v:PackageVersion)-[:VERSION_OF]->(pkg:Package)<-[:MAINTAINS]-(m)
RETURN a.applicationId AS applicationId, a.name AS application, a.tier AS tier,
       pkg.name AS package, v.version AS version, length(p) - 2 AS depth,
       m.mfaEnabled AS mfaEnabled, p
ORDER BY tier, depth, applicationId;

// ## Single-maintainer packages ranked by reach

/*
 * @name           Single-maintainer packages ranked by reach
 * @description    Finds packages that exactly one maintainer can publish and
 *                 ranks them by how many applications install a version of
 *                 them anywhere in their dependency trees: the accounts
 *                 whose loss or takeover would reach furthest.
 * @params         limit - Maximum rows. Start at 10, a reviewable list.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per single-maintainer package: package, ecosystem,
 *                 packageId, maintainer, mfaEnabled, applications (distinct
 *                 applications that install a version), shallowestDepth
 *                 (the fewest DEPENDS_ON hops from any of them), and
 *                 versionsInUse. Ordered by applications descending, then
 *                 packageId.
 * @usage          A ranking, not a path query: it walks every application's
 *                 tree once and counts. Read it with mfaEnabled: a
 *                 single-maintainer package whose account has no
 *                 multi-factor authentication is the sharper risk. Packages
 *                 with two or more maintainers are left out however far
 *                 they reach. Follow a row with Blast radius of a
 *                 compromised maintainer account for the routes.
 * @tags           maintainer, single-point-of-failure, ranking
 * @sample         Bundled sample data only: $limit = 10 returns 10 rows;
 *                 the first is grybael-kit (maintainer klacor45, mfaEnabled
 *                 false) with 12 applications, and every other row has 8.
 */
MATCH p = SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v:PackageVersion)
MATCH (v)-[:VERSION_OF]->(pkg:Package)
WHERE COUNT { (:Maintainer)-[:MAINTAINS]->(pkg) } = 1
WITH pkg, count(DISTINCT a) AS applications, min(length(p)) AS shallowestDepth,
     collect(DISTINCT v.version) AS versionsInUse
MATCH (m:Maintainer)-[:MAINTAINS]->(pkg)
RETURN pkg.name AS package, pkg.ecosystem AS ecosystem, pkg.packageId AS packageId,
       m.maintainerId AS maintainer, m.mfaEnabled AS mfaEnabled,
       applications, shallowestDepth, versionsInUse
ORDER BY applications DESC, packageId
LIMIT $limit;

// ## Copyleft licences in application dependency trees

/*
 * @name           Copyleft licences in application dependency trees
 * @description    Finds every application whose dependency tree installs a
 *                 package version under a licence at the given copyleft
 *                 levels, declared or concluded, and returns the shortest
 *                 route that brings it in.
 * @params         copyleftLevels - List of License.copyleft values to report:
 *                     none, weak, strong, network. Start with
 *                     ['strong', 'network'], the levels whose obligations can
 *                     reach a distributed or network-served application as a
 *                     whole; add 'weak' for a full inventory.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per application, version and licence: applicationId,
 *                 application, package, version, licenseId, copyleft,
 *                 acknowledgement (declared or concluded), depth, via (the
 *                 purls in between), and p, the route itself, for display.
 *                 Ordered by applicationId, then depth.
 * @usage          For an open-source programme office before distribution:
 *                 where copyleft enters, and through which direct
 *                 dependency. A concluded licence can differ from the
 *                 declared one, and both are reported, so check the
 *                 acknowledgement column. Excluded dependencies are not
 *                 followed. Whether an obligation actually applies depends
 *                 on how the application is distributed and linked: the
 *                 result is a list to review, not a legal finding.
 * @tags           licence, copyleft, dependency, path
 * @sample         Bundled sample data only: $copyleftLevels = ['strong',
 *                 'network'] returns 5 rows: APP-131, APP-134 and APP-138
 *                 through demyss (GPL-3.0-only) at depths 2, 3 and 4,
 *                 APP-135 through vraemil-core (GPL-2.0-or-later,
 *                 concluded) and APP-139 through dadaiflun 4.0.0
 *                 (AGPL-3.0-only).
 */
MATCH (l:License)<-[lu:LICENSED_UNDER]-(v:PackageVersion)
WHERE l.copyleft IN $copyleftLevels
MATCH p = SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v)
MATCH (v)-[:VERSION_OF]->(pkg:Package)
RETURN a.applicationId AS applicationId, a.name AS application,
       pkg.name AS package, v.version AS version,
       l.licenseId AS licenseId, l.copyleft AS copyleft, lu.acknowledgement AS acknowledgement,
       length(p) AS depth, [n IN nodes(p)[1..-1] | n.purl] AS via, p
ORDER BY applicationId, depth, package;

// ## Build provenance gaps in versions in use

/*
 * @name           Build provenance gaps in versions in use
 * @description    Lists package versions released on or after a date that
 *                 at least one application installs, and that have no
 *                 recorded build or no signed one, ranked by how many
 *                 applications install them.
 * @params         releasedSince - ISO 8601 timestamp; versions with
 *                     PackageVersion.releasedAt on or after it are checked.
 *                     Start at the date your organisation began requiring
 *                     signed builds, so older releases are not reported
 *                     against a rule that did not yet apply.
 *                 limit - Maximum rows. Start at 10, a reviewable list.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per version: package, version, purl, releasedAt,
 *                 gap ('no build recorded' or 'unsigned build'),
 *                 buildPlatforms (the platform of each unsigned build), and
 *                 applications (distinct applications that install it).
 *                 Ordered by applications descending, then purl.
 * @usage          A lookup filtered by a reachability check, not a path
 *                 query: a version nobody installs is left out. A version
 *                 with several builds counts as covered when any one of
 *                 them is signed. Lower releasedSince to see the legacy
 *                 backlog.
 * @tags           provenance, build, signing, lookup
 * @sample         Bundled sample data only: $releasedSince =
 *                 '2025-01-01T00:00:00Z', $limit = 10 returns 10 rows; the
 *                 first two are grybael-kit 2.0.0 (unsigned build) and
 *                 vedriquim 3.4.0 (no build recorded), each installed by 6
 *                 applications.
 */
MATCH SHORTEST 1 (a:Application)(()-[r:DEPENDS_ON]->() WHERE coalesce(r.scope, 'required') <> 'excluded'){1,8}(v:PackageVersion)
WHERE v.releasedAt >= datetime($releasedSince)
WITH v, count(DISTINCT a) AS applications
OPTIONAL MATCH (b:Build)-[:PRODUCED]->(v)
WITH v, applications, collect(b) AS builds
WHERE none(b IN builds WHERE b.signed)
MATCH (v)-[:VERSION_OF]->(pkg:Package)
RETURN pkg.name AS package, v.version AS version, v.purl AS purl, v.releasedAt AS releasedAt,
       CASE WHEN size(builds) = 0 THEN 'no build recorded' ELSE 'unsigned build' END AS gap,
       [b IN builds | b.platform] AS buildPlatforms, applications
ORDER BY applications DESC, purl
LIMIT $limit;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database (`SHOW CONSTRAINTS`), not to be run: recreating them conflicts with the constraints Import already made.

CREATE CONSTRAINT application_applicationId_key IF NOT EXISTS FOR (n:Application) REQUIRE n.applicationId IS NODE KEY;
CREATE CONSTRAINT package_packageId_key IF NOT EXISTS FOR (n:Package) REQUIRE n.packageId IS NODE KEY;
CREATE CONSTRAINT package_version_purl_key IF NOT EXISTS FOR (n:PackageVersion) REQUIRE n.purl IS NODE KEY;
CREATE CONSTRAINT vulnerability_vulnerabilityId_key IF NOT EXISTS FOR (n:Vulnerability) REQUIRE n.vulnerabilityId IS NODE KEY;
CREATE CONSTRAINT license_licenseId_key IF NOT EXISTS FOR (n:License) REQUIRE n.licenseId IS NODE KEY;
CREATE CONSTRAINT maintainer_maintainerId_key IF NOT EXISTS FOR (n:Maintainer) REQUIRE n.maintainerId IS NODE KEY;
CREATE CONSTRAINT build_buildId_key IF NOT EXISTS FOR (n:Build) REQUIRE n.buildId IS NODE KEY;
