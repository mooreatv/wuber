# Releasing Wuber Reborn

A release is a version tag. Push one only after the maintainer's yes.

1. In a pull request, set the version in `Wuber/Wuber.toc` (`## Version`) and `Wuber/Core/Base.lua` (`W.VERSION`): the same plain number, without a `v`. Players' copies compare it, so it is written in the files and not filled in by the packager. Regenerate `ARCHITECTURE.md` (`lua5.1 tools/map.lua --write`) and `docs/localisation/KEYS.md` (`lua5.1 tools/i18n/i18n.lua keysmd`) if the code changed.
2. Check: `lua5.1 tools/check.lua`, the suite (`WUBER_LUA=lua5.1 bash tools/suite-par.sh .`), `lua5.1 tools/layout-check.lua`, and `python scrub-check.py . --patterns scrub-patterns.public.txt` with 0 hits. Try the build in the game.
3. Merge, then tag main with an annotated tag and push it:

       git tag -a v<x.y.z> -m "v<x.y.z>" origin/main
       git push origin v<x.y.z>

4. `.github/workflows/packaging.yaml` runs [BigWigsMods/packager](https://github.com/BigWigsMods/packager) with `pkgmeta.yaml`. It stops if the tag and the two files disagree. Else it builds the zip, makes the GitHub release and uploads to CurseForge (the repository secret `CF_API_KEY`; without it, only GitHub). The changelog is the list of commits since the last tag.
5. If the release added or removed a code file, add its pack to the /reload proof in the next pull request: `python tools/reload-pack.py --add <x.y.z>` and the steps in `docs/RELOAD-PROOF.md`, "Adding a release".

To try the packaging without publishing, run the packager's `release.sh` in a clone: `bash release.sh -d -z -m pkgmeta.yaml` (the result is in `.release/`).

The CurseForge page text is not uploaded: edit it on the site.

## Commit and branch text
`git config core.hooksPath tools/hooks` turns on two hooks that run the same public-text check: `commit-msg` (the message) and `pre-push` (the branch name, which must look like `claude/<words>`, `author/<words>` or `google/<words>`, and every commit being pushed). Set `WUBER_TEXT_PATTERNS` to the private word list file to check that list too.

## What is NOT shipped
The zip holds the folder `Wuber/` only. These stay in the repository and never go in the release:
- `tests/`, `tools/`, `lab/` (the in-game test addon), `docs/`, `brand/`, `release/`, `.github/`
- `ARCHITECTURE.md`, `AGENTS.md`, `ROLES.md`, `CODE-RULES.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `README.md`
- `tools/RitualRides/` (a retired stub), scrub tools and patterns, anything generated under `tests/out/`
- Large logo art in `brand/` and test copies of textures under `tests/`

A new file or folder at the top of the repository goes in the `ignore` list of `pkgmeta.yaml`.

## The original author's way
Not used here: `tools/release.sh`, `tools/release.ps1`, `tools/release-warm.py`, `tools/release-body.py`, `release/CHANGELOG-*.md`, `docs/release-notes-*.md` and the workflow `addon-hosts` (by hand only now, so that nothing is uploaded twice).
