# dl.sanketsaurav.com

Downloads for my command line tools. Homebrew formulas and the install scripts
both point here.

| URL | What it is | Changes |
| --- | --- | --- |
| `/<project>/install.sh` | Installer for macOS and Linux | Every release |
| `/<project>/latest` | The current version, such as `v1.2.3` | Every release, last |
| `/<project>/v1.2.3/` | Archives, `checksums.txt` and its signature | Never |

- `worker/` serves the domain. Each project has its own R2 bucket, so each
  repo's upload credential works for that project only.
- `install.sh` is the installer template.
- `publish.sh` uploads a release, updates the formula in this tap, and moves
  `latest` last. `.github/workflows/publish.yml` runs it for a project's
  release workflow.

A release that fails partway can be rerun. Publishing different files under a
version that is already out is refused. Prereleases (`v1.2.3-rc.1`) and
versions older than `latest` are uploaded, but don't move `latest` or the
formula.

## Adding a project

The name has to match in all of these: the binary, the archives
(`<project>_<version>_<os>_<arch>.tar.gz`, for darwin and linux on amd64 and
arm64), the bucket (`<project>-releases`) and the URL. The tool needs a
`version` command.

1. Add a binding to `worker/wrangler.toml`, then create the bucket and deploy:

   ```sh
   npx wrangler@4 r2 bucket create <project>-releases
   cd dl/worker && npx wrangler@4 deploy
   ```

2. In the Cloudflare dashboard, under **R2 > API Tokens > Manage**, create an
   Account API token with **Object Read & Write**, applied to that bucket only.

3. Create a deploy key that lets the project push its formula here, and only
   here. This stores the private half as a secret and keeps no copy:

   ```sh
   dir=$(mktemp -d)
   ssh-keygen -q -t ed25519 -N "" -C "<project> releases" -f "$dir/key"
   gh repo deploy-key add "$dir/key.pub" --repo sanketsaurav/homebrew-tap --title "<project> releases" --allow-write
   gh secret set HOMEBREW_TAP_KEY --repo sanketsaurav/<project> < "$dir/key"
   rm -r "$dir"
   ```

4. Add these Actions secrets to the project's repo:

   | Secret | Value |
   | --- | --- |
   | `R2_ACCOUNT_ID` | The Cloudflare account ID |
   | `R2_ACCESS_KEY_ID` | From step 2 |
   | `R2_SECRET_ACCESS_KEY` | From step 2 |

5. In its release workflow, upload GoReleaser's archives and `checksums.txt*`
   as an artifact named `dist`, then call the publish workflow:

   ```yaml
   publish:
     needs: goreleaser
     uses: sanketsaurav/homebrew-tap/.github/workflows/publish.yml@main
     with:
       project: <project>
       description: One line for the Homebrew formula
       homepage: https://github.com/sanketsaurav/<project>
     secrets:
       R2_ACCOUNT_ID: ${{ secrets.R2_ACCOUNT_ID }}
       R2_ACCESS_KEY_ID: ${{ secrets.R2_ACCESS_KEY_ID }}
       R2_SECRET_ACCESS_KEY: ${{ secrets.R2_SECRET_ACCESS_KEY }}
       HOMEBREW_TAP_KEY: ${{ secrets.HOMEBREW_TAP_KEY }}
   ```
