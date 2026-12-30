# Public contributions

## Git identity

Choose a public GitHub login and the no-reply address shown in your GitHub email settings. Enable private email and the option to block pushes that expose your personal email. Check the effective author and committer privately before making a commit or an annotated tag. Environment variables can override repository settings.

```sh
git config --local user.name YOUR_GITHUB_LOGIN
git config --local user.email YOUR_GITHUB_NOREPLY_ADDRESS
git var GIT_AUTHOR_IDENT
git var GIT_COMMITTER_IDENT
```

The [pre-push check](../dev/git_privacy.py) verifies the author and committer of new commits relative to the named remote's tracking branches. It checks annotated taggers even on older commits. It expects GitHub logins and matching no-reply addresses, with an exception for GitHub's merge identity. Fetch the remote tracking branches before pushing. If a contributor uses a different identity, agree on public attribution with them before proceeding.

For the default hooks directory on Linux or macOS, install the hook once per clone. If a hook or a custom `core.hooksPath` already exists, integrate the check into your current hook manager instead. Keep the installed copy updated when the script changes.

```sh
hook=$(git rev-parse --git-path hooks)/pre-push
test ! -e "$hook" && install -m 755 dev/git_privacy.py "$hook"
```

Review commit messages, tag messages and staged changes manually for credentials and personal information. The identity check covers Git metadata. Changes to a checkout or its local configuration leave earlier commit objects, published tags and other clones intact.

## Artwork

Follow the [reference checklist](art/palette-production.md#2-verify-the-reference). Keep private captures outside the checkout. Check each published image, its metadata and the associated Studio export. Document reuse permissions separately from the source license. Run the [development checks](../README.md#development) before opening a PR.
