# Poker Daily

A reproducible full-stack poker training application. Every day, a player submits an exact mixed strategy for a solver-backed poker decision and receives server-scored GTO feedback.

This repository is the deployment assembly. Application source remains independently versioned and is pinned with Git submodules:

- [`frontend`](https://github.com/AnvithPabba/GTO-Poker-Daily-Spots-Front-End)
- [`backend`](https://github.com/AnvithPabba/GTO-Poker-Daily-Spots-Back-End)
- [`database`](https://github.com/AnvithPabba/GTO-Poker-Daily-Spots-DB)

It intentionally does not include TexasSolver, parsing code, raw solver output, credentials, or visitor data.

## Run the entire application

Requirements: Git, Docker Desktop, and Node.js 22+.

```bash
git clone --recurse-submodules https://github.com/AnvithPabba/GTO-Poker-Daily-Spots.git
cd GTO-Poker-Daily-Spots
./scripts/dev-up.sh
```

Open <http://localhost:4173>. The script:

1. initializes the pinned submodules;
2. creates a Git-ignored `.env` with random local passwords;
3. starts PostgreSQL;
4. applies every migration;
5. imports the deterministic demo spot;
6. starts the API, worker, and frontend.

The demo contains two hands with different strategy vectors, so submission and exact-hand scoring can be reproduced without the native solver.

Useful commands:

```bash
docker compose ps
docker compose logs -f api worker
docker compose down
./scripts/check.sh
```

With the stack running, verify the complete public flow through the frontend
proxy:

```bash
node scripts/verify-flow.mjs
```

For a non-default frontend port:

```bash
VERIFY_BASE_URL=http://127.0.0.1:4273 node scripts/verify-flow.mjs
```

`docker compose down` preserves PostgreSQL. `docker compose down -v` irreversibly deletes the local development database and should be used only for an intentional clean rebuild.

## Architecture

```mermaid
flowchart LR
    Browser[Browser] --> Frontend

    subgraph FrontendRepo[Front-End submodule]
      Frontend[Frontend / Nginx]
    end

    subgraph BackendRepo[Back-End submodule]
      API[Express API]
      Worker[Queue worker]
    end

    subgraph DatabaseRepo[DB submodule]
      Migrations[Prisma migrations]
      Snapshot[Validated demo snapshot]
    end

    Frontend -->|/api/v1| API
    API --> PG[(PostgreSQL)]
    Worker --> PG
    Migrations --> PG
    Snapshot --> PG
```

The browser receives only `SpotVersion.publicPayload`. Server-side scoring reads `privateSolutionPayload` directly from PostgreSQL after a valid attempt is submitted.

### Product tour

These screenshots use the repository's deterministic synthetic demo—no
production solutions, accounts, or visitor data are included.

| Daily home | Solver-backed decision |
| --- | --- |
| ![Poker Daily homepage showing today's progress and play action](docs/screenshots/home.png) | ![Poker challenge with hand history, table, cards, and strategy inputs](docs/screenshots/challenge.png) |
| **13×13 exact-hand selector** | **Scored result** |
| ![Thirteen by thirteen poker range selector for adding an exact hand](docs/screenshots/range-selector.png) | ![Attempt result with score, submitted range, and action comparison](docs/screenshots/results.png) |

## Update components

Each submodule pointer is an exact commit. To advance all three to their current `main` branches:

```bash
./scripts/update-components.sh
./scripts/check.sh
git add frontend backend database
git commit -m "chore: update application components"
git push
```

This records exactly which frontend, backend, and database versions were deployed together.

## Update database content

The database repository is currently public. Its committed snapshot is synthetic; committing real `privateSolutionPayload` values would reveal future answers. Production content must remain in the ignored `database/snapshots/private/` directory unless the database repository is made private.

After making the database repository private, use its documented export flow:

```bash
cd database
DATABASE_URL='postgresql://...' pnpm snapshot:export -- \
  --output snapshots/published-spots.json \
  --allow-public-solutions
pnpm snapshot:validate -- --input snapshots/published-spots.json
git add snapshots/published-spots.json
git commit -m "data: update published poker spots"
git push

cd ..
git add database
git commit -m "data: deploy updated poker spots"
git push
```

Accounts, guest identities, sessions, attempts, request metadata, and admin audit events are always excluded by the exporter.

## Security boundary

- `.env` is generated locally, mode `0600`, and ignored by Git and Docker build contexts.
- Docker ports bind to `127.0.0.1` by default.
- API and worker use separate least-privilege PostgreSQL roles.
- Admin endpoints are disabled by default.
- No solver binary, solver archive, or developer filesystem path enters an image.
- Production GTO snapshots are ignored while the database repository is public.

Run the tracked-content security audit before every public push:

```bash
./scripts/security-check.sh
```

It rejects committed environment files, private database snapshots, visitor or
attempt records, solver artifacts, machine-specific paths, private keys, common
access-token formats, and credential-bearing GitHub URLs. This is a preventive
repository check; continue to use GitHub secret scanning and dependency alerts
as defense in depth.
