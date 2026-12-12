# Stride website

The marketing page, privacy policy and support page for Stride. Plain HTML, one stylesheet and one script, with no build step and nothing loaded from other sites.

```
web/
  index.html          landing page
  privacy/index.html  privacy policy (link this from App Store Connect)
  support/index.html  support page (App Store Connect's Support URL)
  404.html            GitHub Pages "not found" page
  assets/
    site.css          styles; colours match the app's night theme
    site.js           reveal-on-scroll, rings, the recovery demo, the coach chat
    fonts/            Geist and Geist Mono (SIL Open Font License, see OFL.txt)
    img/              app screenshots (sample data), icon, social card
```

## Preview locally

```sh
cd web && python3 -m http.server 8000
```

Then open http://localhost:8000.

## Publishing

`.github/workflows/pages.yml` deploys `web/` to GitHub Pages whenever it changes on `main`, or when run by hand. Turn it on once in the repo's Settings > Pages > Build and deployment > Source: **GitHub Actions**. The site then lives at:

- https://bodhidwyer.github.io/project-go-ios/
- https://bodhidwyer.github.io/project-go-ios/privacy/
- https://bodhidwyer.github.io/project-go-ios/support/

## Things to update at launch

- The App Store link: replace the two "Get Stride" buttons' `#get` target and the "Join the beta" button in `index.html`, and the beta paragraph in `support/index.html`.
- The Stride Plus list in `index.html` if feature names change in the app (`Features/Store`).
- The privacy policy whenever the app asks for a new permission or sends anything new off the phone. Keep its date current.

## Rules the pages follow

- Every number on the page comes from a real screenshot or from the scoring code in `Packages/ProjectGoKit`. The recovery demo is a straight port of `RecoveryScore.swift`; if that file changes, change `recovery()` in `site.js` too.
- No prices on the page. The app reads them from the App Store.
- A strict Content Security Policy is set in each page's `<meta>`: no inline styles or scripts, no third-party requests.
- Motion stops under Reduce Motion.
