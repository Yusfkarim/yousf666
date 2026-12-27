# Vercel mirror

The APK is served from two independent places, because some networks block one
of them:

| Host | Link |
| --- | --- |
| Vercel (`arcode-apk`) | <https://arcode-apk.vercel.app/arcode-mobile-1.0.5.apk> |
| GitHub raw | <https://github.com/Yusfkarim/yousf666/raw/main/docs/arcode-mobile-1.0.5.apk> |
| jsDelivr CDN | <https://cdn.jsdelivr.net/gh/Yusfkarim/yousf666@main/docs/arcode-mobile-1.0.5.apk> |
| Statically CDN | <https://cdn.statically.io/gh/Yusfkarim/yousf666/main/docs/arcode-mobile-1.0.5.apk> |

## How the Vercel deployment is built

Vercel project `arcode-apk` (team `yusfkarim2001-1023s-projects`) is a static
deployment; it has no Git link, so the files are uploaded per deployment:

- `index.html` — the landing page (`docs/index.html` at the repository root).
  Its download link is relative, so it resolves to the APK on the same host.
- `setup-apk.mjs` — the build step in this folder.

Project settings: framework `eleventy` (unused build preset), install command
`echo skip-install`, build command `node setup-apk.mjs`, output directory
`apk-out`. The build downloads the signed APK from `docs/` on `main` (falling
back to jsDelivr and githack), checks it is at least 150 KB, and writes it next
to the landing page into `apk-out` — so the deployed file is byte-identical to
the one in the repository.

Reference build log from the published deployment:

```
Running "install" command: `echo skip-install`...
saved 202029 bytes from https://github.com/Yusfkarim/yousf666/raw/main/docs/arcode-mobile-1.0.5.apk
Build Completed in /vercel/output [710ms]
```

## Releasing a new version

1. Build and publish as usual (`tools/release.sh`) so the new APK is in `docs/`.
2. Update `APK_FILE` / the hard-coded file name in `setup-apk.mjs` and the link
   in `docs/index.html`.
3. Redeploy the project with the new `index.html` and `setup-apk.mjs`
   (Vercel CLI `vercel deploy --prod`, or the Vercel connector's
   `create_deployment` with `files`).

Note: the per-team hostname `arcode-apk-yusfkarim2001-1023s-projects.vercel.app`
is behind Vercel authentication; `arcode-apk.vercel.app` is the public alias and
the one to share.
