# Studio Agent Use Cases

This public repository hosts the versioned skill packages used by Neo4j Studio Agent use cases.

## Repository layout

```text
.
├── catalog.json
├── <skill-id>/
│   ├── SKILL.md
│   ├── ONTOLOGY.json
│   ├── QUERIES.cypher
│   ├── human_description.md
│   ├── TESTS.md
│   └── ...SETUP.md, supporting files and sample-data/
└── skills/create-solution-package/   # the skill that builds, tests and updates packages, and defines the package format
```

`catalog.json` contains directory of file. It declares `schemaVersion: 1`; each entry contains a `skillId` and the complete, sorted list of files relative to that skill's repository-root directory.

Every skill must have:

- a safe, unique kebab-case directory name matching the `name` in `SKILL.md` frontmatter;
- a non-empty `SKILL.md` body and the required Neo4j card metadata;
- a parseable `ONTOLOGY.json` — the package's reference ontology in the ontology graph spec, declaring the pinned spec URI (`https://neo4j.com/docs/ontology-graph-spec/1.0.0/schema.json`) as its `schema` and the directory name as its `id`; and
- every sample CSV referenced by the reference ontology, with the columns it declares.

The full package format — `QUERIES.cypher`, `TESTS.md`, `human_description.md`, `SETUP.md` and the validation suite — is defined by the create-solution-package skill in [`skills/create-solution-package/`](skills/create-solution-package/SKILL.md). Legacy `GRAPH_MODEL.json` packages are no longer accepted.

## Development

Python code is formatted and linted with [Ruff](https://docs.astral.sh/ruff/). You need Python 3.12 or newer and pnpm. After cloning, run once:

```sh
pnpm run setup
```

This creates a local `.venv/` and installs the Ruff version pinned in `requirements-dev.txt`, which is the same version CI uses.

| Command | Purpose |
| ------- | ------- |
| `pnpm run format` | Format all Python files. |
| `pnpm run format:check` | Report unformatted files without changing them. |
| `pnpm run lint` | Lint and apply automatic fixes. |

Run the validator unit tests with `python3 -m unittest discover -s tests`.

CI reads the Ruff version from `requirements-dev.txt`, so upgrading Ruff only means changing that file and re-running `pnpm run setup`.

## SKILL.md frontmatter

Each `SKILL.md` starts with YAML frontmatter. Use-case display fields live under `metadata`:

```yaml
---
name: example-skill
description: One-line description of what this skill helps with.
metadata:
  neo4j-card-title: Example Skill
  neo4j-card-category: General
  neo4j-card-description: Short card summary shown in Studio Agent.
---
```

| Field | Description |
| ----- | ----------- |
| `name` | Skill id. Must match the skill directory name (kebab-case). |
| `description` | Skill description used by the agent. |
| `metadata.neo4j-card-title` | Display title on the use-case card. |
| `metadata.neo4j-card-category` | Display category used to group related use cases. A closed set, matched exactly: `Retail Banking`, `Investment Banking`, `Asset Management`, `Insurance`, `Healthcare & Life Sciences`, `Manufacturing & Supply Chain`, `Cybersecurity`, `Commerce`, `General`. An unlisted value is rejected and the package is dropped from the catalog. |
| `metadata.neo4j-card-description` | Short summary shown on the use-case card. |

## Raw files

The catalog and skill files are available through GitHub's raw-content endpoint:

```text
https://raw.githubusercontent.com/neo4j/studio-agent-use-cases/<ref>/catalog.json
https://raw.githubusercontent.com/neo4j/studio-agent-use-cases/<ref>/<skill-id>/<relative-file>
```

`<ref>` can be `main`, `stage`, or `prod` for development and manual testing. Resolve files listed in a catalog relative to the repository-root `<skillId>/` directory.

## Environment branches and promotion

| Branch  | Environment | Purpose                                     |
| ------- | ----------- | ------------------------------------------- |
| `main`  | Development | Source of truth for new and updated skills. |
| `staging` | Staging     | Skills being validated before release.      |
| `production`  | Production  | Approved skills available to production.    |

Changes move in one direction:

```text
main -> staging -> production
```

1. Develop on a short-lived branch and open a pull request into `main`.
2. Use [Promote main to staging](https://github.com/neo4j/studio-agent-use-cases/compare/staging...main?expand=1).
3. Validate the skills in staging.
4. Use [Promote staging to production](https://github.com/neo4j/studio-agent-use-cases/compare/production...staging?expand=1).
5. Complete required checks and approvals, then create a merge commit.

Do not commit directly to `staging` or `production`. Apply fixes to `main` and promote them through the same sequence. Promotion pull requests must use merge commits: squash or rebase merges break ancestry between the long-lived branches and can make later promotions include previously released changes.

## Catalog format

`catalog.json` is the machine-readable index of published skills. Schema version `1` looks like this:

```json
{
  "schemaVersion": 1,
  "skills": [
    {
      "skillId": "example-skill",
      "files": {
        "graph": "ONTOLOGY.json",
        "markdown": "SKILL.md",
        "skill": [
          "sample-data/example.csv",
          "human_description.md",
          "QUERIES.cypher",
          "TESTS.md"
        ]
      }
    }
  ]
}
```

| Field | Type | Description |
| ----- | ---- | ----------- |
| `schemaVersion` | number | Catalog schema version. Currently `1`. |
| `skills` | array | One entry per skill package in the repository. |
| `skills[].skillId` | string | Directory name of the skill at the repository root (kebab-case). |
| `skills[].files.graph` | string | Path to the reference ontology, relative to the skill directory. Always `ONTOLOGY.json`. |
| `skills[].files.markdown` | string | Path to the skill card markdown, relative to the skill directory. Always `SKILL.md`. |
| `skills[].files.skill` | string[] | Every other file in the skill directory, relative to it: sample CSVs first, then the rest, each group sorted case-insensitively. Includes docs, Cypher, and sample CSVs. |

Resolve any path in `files` as `<skillId>/<path>` from the repository root. When adding or updating a skill, keep `catalog.json` in sync with the files that skill actually ships — `python3 skills/create-solution-package/scripts/catalog_entry.py . <skillId> --write` rebuilds one entry from its folder.
