# PROJECT GO product film

A 60-second vertical film (1080 × 1920, 30 fps) made with [Remotion](https://www.remotion.dev). The screens are real simulator screenshots from the QA run on `f78656b`, taken with fixture data, and the film says so on screen.

```bash
cd video
npm install
npm run studio   # preview and edit
npm run render   # writes out/project-go-film.mp4
```

On a machine without Chrome, pass `--browser-executable` to a headless Chrome.

Licence: Remotion is free for individuals and companies of up to three people. A bigger team needs a Remotion company licence.

Scene order and timings are at the top of `src/ProductFilm.tsx`. To refresh the screens, run the screenshot workflow and copy the PNGs from the `qa-screenshots` branch into `public/screens/`.
