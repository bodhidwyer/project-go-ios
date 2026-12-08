import React from "react";
import { Composition } from "remotion";
import { ProductFilm, FILM_FRAMES, FPS } from "./ProductFilm";

export const Root: React.FC = () => (
  <Composition
    id="ProductFilm"
    component={ProductFilm}
    durationInFrames={FILM_FRAMES}
    fps={FPS}
    width={1080}
    height={1920}
  />
);
