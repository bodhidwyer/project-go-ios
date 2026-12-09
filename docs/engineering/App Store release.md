---
type: engineering
updated: 2026-12-09
tags: [release, app-store, ci]
---

# App Store release

Stride reaches the App Store through GitHub's Macs, not through xtool. xtool builds and installs the app from WSL, but it only signs with a development certificate, and App Store Connect only accepts builds signed with a distribution certificate and an App Store provisioning profile. Xcode can do that signing on a Mac, and the `testflight` job in `.github/workflows/ios.yml` runs it there.

That build also has the parts xtool can't produce: the Apple Watch app, compiled asset catalogs, and the App Intents metadata that Siri, Shortcuts and interactive widgets read.

## One-time setup

1. **Register the bundle ID.** In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), add an App ID for the app's bundle ID (the `PRODUCT_BUNDLE_IDENTIFIER` of the app target in `project.yml`). Tick the capabilities the README lists. Xcode registers the Watch app and extensions on the first upload, but App Store Connect needs the app's own ID before the next step.
2. **Create the app in App Store Connect.** My Apps, the plus button, New App: iOS, the name, a primary language, that bundle ID, and any SKU. App names are unique across the store, so if the name is taken, App Store Connect says so here.
3. **Sign the agreements.** Business, Paid Applications agreement, with tax and banking. In-app purchases don't load, even in TestFlight, until it's active.
4. **Make an API key for GitHub.** Users and Access, Integrations, App Store Connect API, Team Keys, plus. Give it the **Admin** role: Apple only lets Admin keys use the cloud-managed distribution certificate that `xcodebuild` signs with. Download the `.p8` (Apple lets you download it once) and note the key ID and the issuer ID above the list. This is a separate key from the App Manager key xtool can use on the PC.
5. **Add four repository secrets.** On GitHub: Settings, Secrets and variables, Actions, New repository secret.

| Secret | Value |
|---|---|
| `APPLE_TEAM_ID` | the 10-character team ID from the Membership page |
| `ASC_KEY_ID` | the API key's ID |
| `ASC_ISSUER_ID` | the issuer ID |
| `ASC_KEY_P8` | the whole contents of `AuthKey_<id>.p8`, including the BEGIN and END lines |

The team ID stays out of the repo on purpose: the repo is public, and the workflow reads it from the secret.

## Uploading a build

GitHub: Actions, **iOS build and test**, Run workflow, pick the branch, tick **testflight**. From a terminal with the GitHub CLI:

```bash
gh workflow run ios.yml --ref main -f testflight=true
```

The `test` and `package` jobs run first. Only if both pass does `testflight` archive the app, sign it for the App Store and upload it. The build number is the workflow's run number, so every upload is new to App Store Connect. The version shown to users is `MARKETING_VERSION` in `project.yml`. Apple usually finishes processing within 30 minutes, then the build appears under TestFlight.

## How the key is kept safe

- The key lives only in GitHub's encrypted secrets. GitHub hides secret values in logs, and doesn't hand them to workflows started from forks.
- Only people with write access to the repo can start the workflow, and it never runs on its own.
- The job writes the key to the runner's temp folder with owner-only permissions and deletes it at the end, pass or fail. GitHub throws the runner away after the job.
- If the key leaks, revoke it in App Store Connect (Users and Access, Integrations) and make a new one. Nothing else needs to change apart from the two key secrets.

## When it fails

- **Missing repository secrets**: the first step names the ones that aren't set.
- **Cloud signing permission error**: the key isn't Admin.
- **No profiles for 'id' were found** or **bundle identifier is not available**: the App ID from step 1 doesn't exist yet, or another team owns that bundle ID. Bundle IDs are unique across all developers.
- **No suitable application records were found**: the app from step 2 doesn't exist yet, or it uses a different bundle ID.
- **The bundle version must be higher than the previously uploaded version**: an earlier build used a higher number. Raise `MARKETING_VERSION`, or run the workflow until the run number passes it.
