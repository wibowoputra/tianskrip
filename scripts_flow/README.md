# Team Flow V2

A guarded Git + GitLab CI/CD workflow for selective releases, immutable
artifacts, controlled production promotion, hotfixes, rollback, and
redeployment.

The workflow keeps feature development independent, makes release
composition explicit, and keeps GitLab as the authoritative integration
and production gate.

## Core principles

1.  `main` is the production-safe source baseline.
2.  `develop` is an integration playground, not a production source.
3.  `release/*` is an exact production candidate assembled from
    explicitly selected features.
4.  `hotfix/*` starts from `main` and follows its own staging and
    production-promotion path.
5.  Shared branches are integrated through GitLab Merge Requests.
6.  Production artifacts are built once and promoted; production does
    not rebuild an approved artifact.
7.  Package Registry is the binary source of truth; Git tag / GitLab
    Release is the official release identity.
8.  Production deployment and recovery operations remain explicitly
    gated.

## Branch roles

  -----------------------------------------------------------------------
Branch                  Role                    Production meaning
  ----------------------- ----------------------- -----------------------
`main`                  Production-safe         Source state approved
baseline                for production

`feature/*`             Independent development Selectively releasable
unit

`develop`               Shared integration      Combination testing
only; never promoted
directly

`release/*`             Exact release candidate Final staging/UAT
candidate

`hotfix/*`              Emergency production    Production fix
correction              candidate

`resolution/*`          Temporary conflict      Isolates integration
workspace               conflict resolution
  -----------------------------------------------------------------------

## Installation / usage

``` bash
chmod +x scripts/flow.sh
./scripts/flow.sh status
```

Optional alias:

``` bash
alias flow="./scripts/flow.sh"
```

## Feature lifecycle

``` text
main
  |
  +-- feature/PAYMENT-123
          |
          +-- sync
          +-- validate
          +-- publish
          +-- integrate
                  |
                  +--> GitLab MR --> develop
```

Commands:

``` bash
flow feature start PAYMENT-123
# code + commit
flow feature sync
flow feature validate
flow feature publish
flow feature integrate
```

Feature synchronization rebases the personal feature branch onto
`origin/main`. `develop` must not be merged back into a feature branch.

## Release lifecycle

A release starts from `main` and receives only explicitly approved
features.

``` bash
flow release start 1.4.0
flow release add PAYMENT-123
flow release add MEMBER-321
flow release sync
flow release validate
flow release publish
```

The release pipeline then follows:

``` text
release/*
   |
   +--> selected tests
   +--> build WAR once
   +--> SHA-256 + build-info
   +--> Package Registry
   +--> deploy staging [MANUAL]
   +--> QA / business validation
```

After validation:

``` bash
flow release integrate
```

This prepares a GitLab MR from `release/<version>` to `main`; it does
not bypass GitLab policy.

After the MR is approved and merged:

``` bash
flow release promote <version>
```

Promotion creates the official version tag. The tag pipeline verifies
the already-published package, creates the GitLab Release record, and
exposes production deployment as a manual gate.

``` text
release/* --> Package Registry --> staging --> QA
                                      |
                                      v
                              MR release -> main
                                      |
                                      v
                            release promote <version>
                                      |
                                      v
                              tag v<version>
                                      |
                       +--------------+--------------+
                       |                             |
              verify release package        GitLab Release
                       |                             |
                       +--------------+--------------+
                                      |
                                      v
                          deploy-production [MANUAL]
```

## Build once, promote the same artifact

The production WAR must be the same binary that passed staging.

``` text
BUILD ONCE
   |
   +-- evcs.war
   +-- evcs.war.sha256
   +-- build-info.txt
   |
   v
Package Registry
   |
   +--> staging
   |
   +--> production
```

The checksum protects binary integrity and `build-info.txt` provides
traceability back to the source commit and pipeline.

### Package Registry vs GitLab Release

They have different responsibilities:

  -----------------------------------------------------------------------
Component                           Responsibility
  ----------------------------------- -----------------------------------
Package Registry                    Stores the deployable binary and
metadata (`evcs.war`, checksum,
build info)

Git tag                             Immutable source/release identity

GitLab Release                      Official release record that points
to the version/tag and package
assets
  -----------------------------------------------------------------------

A GitLab Release does not require a second production build. The binary
remains the same immutable package.

## Hotfix lifecycle

Hotfixes start from the production baseline and are validated in staging
before full production promotion.

``` bash
flow hotfix start PAYMENT-CALLBACK
# code + commit
flow hotfix sync
flow hotfix validate
flow hotfix publish
flow hotfix staging 1.4.0-hotfix.1
```

For a hotfix staging pipeline, GitLab uses:

``` text
HOTFIX_VERSION=1.4.0-hotfix.1
```

The pipeline follows:

``` text
hotfix/*
   |
   +--> selected-test
   +--> build-war
   +--> publish-package
   +--> deploy-staging [MANUAL]
   +--> QA / business validation
```

After validation:

``` bash
flow hotfix integrate
```

This creates the MR to `main`. After the hotfix is merged:

``` bash
flow hotfix promote 1.4.0-hotfix.1 PAYMENT-CALLBACK
```

The production tag points to the exact hotfix source commit that
produced the approved artifact. Production then verifies and deploys the
same package.

``` text
hotfix source commit
       |
       +--> build/package --> staging --> QA
       |
       +--> MR --> main
       |
       +--> hotfix promote
                |
                v
        v1.4.0-hotfix.1
                |
                v
       verify SAME package
                |
                v
       production [MANUAL]
```

## Production rollback and redeploy

There are two different recovery mechanisms.

### Immediate/local rollback

Used for fast recovery around a deployment. The deployment process keeps
a local previous WAR so a technical health-check failure can restore the
previous working binary without depending on GitLab, network access, or
Package Registry availability.

``` text
deploy new WAR
    |
healthcheck FAIL
    |
restore local backup
    |
restart / verify
```

### Controlled historical redeploy

Used when a known historical release needs to be deployed again. The
pipeline downloads the selected immutable package from Package Registry,
verifies its checksum, and exposes production deployment as a manual
gate.

``` text
REDEPLOY_VERSION=<existing-version>
        |
        v
verify-redeploy-package
        |
        v
deploy existing package [MANUAL]
```

Conceptually:

-   **Rollback** answers: "return immediately to the previous local
    working deployment."
-   **Redeploy** answers: "deploy this specific historical version from
    the artifact repository."

## CI/CD responsibility model

``` text
SOURCE IDENTITY
Git commit / branch
        |
        v
ARTIFACT IDENTITY
Package Registry + SHA-256 + build-info
        |
        v
RELEASE IDENTITY
Git tag + GitLab Release
        |
        v
DEPLOYMENT
staging / production
```

This separation makes a production binary traceable back to the exact
artifact, pipeline, and source commit.

## Manual gates

Production-sensitive jobs must remain explicit. Current intended gates
include:

-   staging deployment for release candidates;
-   staging deployment for hotfix candidates;
-   production deployment after release/hotfix promotion;
-   production redeployment of a historical package;
-   manual business-regression rollback where applicable.

Technical deployment failure may still use automatic local rollback
after health-check failure.

## Merge Request policy

`flow integrate` prepares integration through GitLab. It does not
directly mutate protected shared branches.

``` text
flow integrate
     |
     v
GitLab Merge Request
     |
     +-- CI
     +-- review
     +-- approval
     +-- protected branch policy
     |
     v
merge
```

GitLab remains the authoritative policy-enforcement layer; Team Flow
provides local workflow guardrails.

## Validation and safety rules

Team Flow enforces or assists with these rules:

-   working tree must be clean for sensitive operations;
-   feature/hotfix/release branch naming is validated;
-   feature branches synchronize from `main`, not `develop`;
-   personal rebased branches use `--force-with-lease`, never raw
    `--force`;
-   shared release history is synchronized with merge semantics rather
    than rebase;
-   release composition is explicit;
-   integration conflicts can be simulated before modifying shared
    branches;
-   GitLab Merge Requests remain the integration authority;
-   production artifacts are promoted, not rebuilt;
-   checksum verification is repeated before deployment;
-   production deployment is manually gated.

## Configuration

``` text
FLOW_MAIN_BRANCH=main
FLOW_INTEGRATION_BRANCH=develop
FLOW_REMOTE=origin
FLOW_AUTO_OPEN_MR=true
```

Example override:

``` bash
FLOW_INTEGRATION_BRANCH=integration ./scripts/flow.sh status
```

Disable automatic browser opening:

``` bash
FLOW_AUTO_OPEN_MR=false ./scripts/flow.sh feature integrate
```

## Current command summary

``` text
Feature:
  flow feature start <name>
  flow feature sync
  flow feature validate
  flow feature publish
  flow feature integrate

Release:
  flow release start <version>
  flow release add <feature-name>
  flow release remove <feature-name>
  flow release sync
  flow release validate
  flow release publish
  flow release integrate
  flow release promote <version>

Hotfix:
  flow hotfix start <name>
  flow hotfix sync
  flow hotfix validate
  flow hotfix publish
  flow hotfix staging <version>
  flow hotfix integrate
  flow hotfix promote <version> [hotfix-name]

Repository:
  flow status
```

Production redeploy is driven by an existing package version and the
GitLab `REDEPLOY_VERSION` pipeline variable. Keep the repository's
actual `flow --help` output authoritative if the command name is
subsequently refined.

## Progressive delivery - next direction (not yet the current baseline)

The next planned evolution is production beta / targeted rollout without
rebuilding the artifact.

Target concept:

``` text
                     Production traffic
                            |
                         NGINX
                       /       \
                 stable         beta
                   |              |
              stable pool      beta pool
                 v1.4.0         v1.5.0
```

The intended first implementation is audience-based beta routing rather
than random percentage canary routing. Selected beta users receive the
new production version while normal users remain on stable production.

A possible trusted signal is a release-channel marker such as:

``` text
X-Release-Channel: beta
```

The client-provided header must not be trusted directly. A trusted
authentication/gateway component must establish or verify beta
eligibility before Nginx routes the request.

Responsibility split:

``` text
CI/CD       -> places stable/beta artifact versions
Auth/Gateway-> establishes trusted beta eligibility
NGINX       -> routes stable vs beta traffic
Tomcat      -> runs the application; no routing decision
```

The same immutable artifact principle remains valid:

``` text
Package Registry evcs:<version>
       |
       +--> staging
       +--> beta production
       +--> stable production
```

Stable and beta application versions may coexist, therefore database
changes must remain backward compatible during the rollout window.
Expand/migrate/contract migration patterns should be preferred for
schema changes.

## Long-term direction

Team Flow currently lives inside the repository while the workflow is
validated in real development and release cycles. Once command
vocabulary and policy are stable, it can be extracted into an OS-level
CLI while repository-specific policy remains in the project.

The goal is not merely to create Git shortcuts. The goal is:

> **A developer-friendly guardrail around the team's Git and release
> policy, with traceable immutable artifacts and controlled production
> delivery.**
