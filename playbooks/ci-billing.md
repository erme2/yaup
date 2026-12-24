# CI blocked by billing

Approved in `plans/2026-12-24-ci-billing-local-checks.yaml`. When a PR's CI fails, find out why before deciding anything. If GitHub did not run the job because the account is out of credits, run the same checks locally and decide the approval on that result. Merge rules do not change: a PR whose required checks are red for billing is merged by the owner, not by Efesto or Dioniso.

## 1. Is it billing?

A billing non-run is a failed job with no steps, and GitHub's annotation on it says so:

```sh
gh pr checks <pr> --repo <owner>/<repo>
# for each failed check, take the job id from its URL (.../job/<id>):
gh api repos/<owner>/<repo>/check-runs/<id>/annotations --jq '.[].message'
```

It is billing only when the message is "The job was not started because recent account payments have failed or your spending limit needs to be increased…" and `gh run view <run-id> --json jobs --jq '.jobs[].steps | length'` is `0` for that job. Anything else (a step that ran and failed, a timeout, a cancelled run) is a real result: follow `playbooks/ci-failure.md`.

## 2. Run the PR's CI locally

Use a throwaway worktree of the PR's exact head merged with the current base, so the result matches what GitHub would test:

```sh
git -C repos/<repo> fetch origin
git -C repos/<repo> worktree add --detach /private/tmp/<repo>-<pr>-ci origin/<head-branch>
cd /private/tmp/<repo>-<pr>-ci && git merge --no-edit origin/<base>
```

Record both SHAs (`git rev-parse origin/<head-branch> origin/<base>`). Never run these in the owner's checkout, and remove the worktree, containers and volumes afterwards. Run a repository's commands below in one shell, in order, starting from the worktree root. A step that works in a subfolder is wrapped in `( … )`, so its `cd` does not carry into the next step, while variables exported by an earlier step (such as Pane's `APP_KEY`) still reach the later ones, as they do in the workflow. They mirror each PR workflow on `main` as of 2026-12-24. If the workflow on the PR's base differs, follow the workflow and update this file.

### Pane (`.github/workflows/pr-tests.yml`, PHP 8.5)

```sh
env APP_ENV=testing composer install --no-interaction --prefer-dist --no-progress --optimize-autoloader
composer audit --locked --no-interaction
cp .env.testing .env
export APP_KEY="base64:$(openssl rand -base64 32)"
composer analyse
./bash/test.sh -o no -f no
```

Integration job: once per engine, in a throwaway container (`mysql:8.4` and `mariadb:11.4`, root password `root`, a free local port):

```sh
./bash/refresh.sh -c yes -t yes -s yes -v no -o no -f testing
env PANE_IT_DB_ENGINE=<mysql|mariadb> PANE_IT_DB_HOST=127.0.0.1 PANE_IT_DB_PORT=<port> PANE_IT_DB_ROOT_PASSWORD=root \
  php artisan test --env=testing --filter='RealPrefixUnprefixedTablesTest|SweeglyCrudTest' --fail-on-skipped
```

MySQL only: the `locks` group, as the workflow's last step does (create `pane_locks`, then with `DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_PORT=<port> DB_DATABASE=pane_locks DB_USERNAME=root DB_PASSWORD=root` run the two `migrate` commands, the `TestTableSeeder` seed and `php artisan test --env=testing --group=locks`).

### Sweegly (`.github/workflows/ci.yml`, Node 24)

```sh
data/tests/migrate_test.sh
bash data/tests/maps_test.sh
(cd app && npm ci && npm test)
(cd app && echo '/// <reference types="expo/types" />' > expo-env.d.ts && npx tsc --noEmit)
```

The workflow does not run `data/tests/schema_test.sh`. Run it as well when the PR changes `data/migrations/`, against a throwaway MariaDB container (see the script's header; it needs `dbmate`).

### sweegly-home (`.github/workflows/ci.yml`, Node 22)

```sh
npm ci && npm run check && npm run build
deploy/protected-paths.sh check dist
deploy/release-notes.sh "$(node -p "require('./package.json').version")" >/dev/null
```

The version-bump step is only a notice; report it, it does not fail.

### Latte (`.github/workflows/pr-tests.yml`, Node 24)

```sh
npm ci && npm test && npm run lint && npm run build
```

### deploy (`.github/workflows/checks.yml`, Python 3.12)

```sh
python3 -m unittest discover -s tests -v
shellcheck -x scripts/*.sh local/*.sh      # or: docker run --rm -v "$PWD:/mnt" -w /mnt koalaman/shellcheck:stable -x scripts/*.sh local/*.sh
actionlint -color                          # v1.7.7 as in the workflow; docker image rhysd/actionlint:1.7.7 works too
```

### Omango (`.github/workflows/build.yml`, macOS)

```sh
swift --version
bash ./scripts/build-app.sh && lipo -archs build/Omango.app/Contents/MacOS/Omango
bash ./scripts/build-app-intel.sh && lipo -archs build/intel/Omango.app/Contents/MacOS/Omango
```

The release job runs only on tags; never run it locally.

### Yaup (`.github/workflows/ci.yml`)

```sh
composer install --no-interaction --prefer-dist
composer test && composer analyse && composer format:check && composer validate:composer && composer audit
composer install --no-dev --no-interaction --prefer-dist --optimize-autoloader && php -d phar.readonly=0 tools/build-phar.php
```

CI runs a PHP version matrix; locally one version is enough, and the record says which one. Reinstall dev dependencies afterwards.

### When the local toolchain differs from the workflow

Use the language version the workflow pins. If the local one is newer and a tool refuses it (for example PHP 8.6: Pane's dependencies do not install, and php-cs-fixer stops), run the step in a container of the pinned version instead, and say so in the record. For PHP, an image like this matches the extensions the GitHub runner provides to Pane and Yaup:

```dockerfile
FROM php:8.5-cli
RUN apt-get update && apt-get install -y --no-install-recommends git unzip libzip-dev libicu-dev libpng-dev libjpeg-dev libfreetype6-dev \
 && docker-php-ext-configure gd --with-jpeg --with-freetype \
 && docker-php-ext-install zip intl pdo_mysql bcmath gd && rm -rf /var/lib/apt/lists/*
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
```

For Pane's integration job, put the database containers and the PHP container on one throwaway Docker network and use the database container's name as `PANE_IT_DB_HOST` with port 3306. A failure caused by the local setup (a missing extension, the wrong version) is fixed in the setup and run again; it is neither a pass nor a finding.

## 3. Post the Local CI record

Post one PR comment headed `Local CI` before deciding on approval:

```
Local CI (GitHub Actions did not start: billing)
Head <sha> merged with <base> <sha>, in a throwaway worktree.
Tool versions: <php/node/python/swift as used>

| Workflow step | Command | Result |
|---|---|---|
| ... | ... | pass / fail (first error) |

Not run locally: <step> (<reason>), or "none".
```

## 4. Decide

- Approve only when the review is clean and every local step passed on that exact head and base. The approval names the Local CI comment.
- A step that fails locally is a real failure, never "billing". For example, `composer audit` advisories remain a merge blocker until fixed.
- A step that cannot run locally is listed as not run. Say whether the change depends on it; when it does, do not approve, and say what is missing.
- If the head or base moves, the record no longer applies: run it again.
