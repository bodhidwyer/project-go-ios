import React from "react";
import {
  AbsoluteFill,
  Easing,
  Img,
  Sequence,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import "@fontsource/inter/400.css";
import "@fontsource/inter/600.css";
import "@fontsource/inter/800.css";
import "@fontsource/inter/900.css";
import { night, paperCanvas, signalBlue } from "./theme";

export const FPS = 30;
export const FILM_FRAMES = 60 * FPS;

const font = "Inter, sans-serif";

// Scene lengths in seconds. They add up to 60.
const scenes = [
  { id: "open", seconds: 5 },
  { id: "steps", seconds: 8 },
  { id: "water", seconds: 7 },
  { id: "plan", seconds: 8 },
  { id: "insights", seconds: 7 },
  { id: "streak", seconds: 8 },
  { id: "themes", seconds: 8 },
  { id: "close", seconds: 9 },
] as const;

export const ProductFilm: React.FC = () => {
  let from = 0;
  return (
    <AbsoluteFill style={{ backgroundColor: night.canvas, fontFamily: font }}>
      {scenes.map((scene) => {
        const duration = scene.seconds * FPS;
        const start = from;
        from += duration;
        return (
          <Sequence key={scene.id} from={start} durationInFrames={duration}>
            <Scene id={scene.id} duration={duration} />
          </Sequence>
        );
      })}
      <SampleDataNote />
    </AbsoluteFill>
  );
};

const Scene: React.FC<{ id: (typeof scenes)[number]["id"]; duration: number }> = ({ id, duration }) => {
  switch (id) {
    case "open":
      return <Opening />;
    case "steps":
      return (
        <ScreenScene
          duration={duration}
          image="night-today.png"
          kicker="Today"
          title={"Every step,\nstraight from\nApple Health."}
          accent={night.volt}
        />
      );
    case "water":
      return (
        <ScreenScene
          duration={duration}
          image="night-water.png"
          kicker="Water"
          title={"One tap\nper glass."}
          accent={night.water}
          side="right"
        />
      );
    case "plan":
      return (
        <ScreenScene
          duration={duration}
          image="night-plan.png"
          kicker="Walking plans"
          title={"Builds up\nno more than\n10% a week."}
          accent={night.volt}
        />
      );
    case "insights":
      return (
        <ScreenScene
          duration={duration}
          image="night-insights.png"
          kicker="Insights"
          title={"Week. Month.\nYear."}
          accent={night.volt}
          side="right"
        />
      );
    case "streak":
      return <StreakScene duration={duration} />;
    case "themes":
      return <ThemesScene />;
    case "close":
      return <Closing />;
  }
};

// MARK: Pieces

const useEnter = (delay = 0) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return spring({ frame: frame - delay, fps, config: { damping: 200, mass: 0.8 } });
};

const Phone: React.FC<{ image: string; width?: number; style?: React.CSSProperties }> = ({ image, width = 560, style }) => (
  <div
    style={{
      width,
      height: width * (2622 / 1206),
      borderRadius: width * 0.13,
      padding: width * 0.025,
      background: "#1d1d22",
      boxShadow: "0 40px 120px rgba(0,0,0,0.55), inset 0 0 0 2px #34343c",
      ...style,
    }}
  >
    <Img
      src={staticFile(`screens/${image}`)}
      style={{ width: "100%", height: "100%", borderRadius: width * 0.11, display: "block", objectFit: "cover" }}
    />
  </div>
);

const TrackBar: React.FC<{ progress: number; color: string; segments?: number; width?: number }> = ({
  progress,
  color,
  segments = 24,
  width = 820,
}) => {
  const gap = 8;
  const segment = (width - gap * (segments - 1)) / segments;
  return (
    <div style={{ display: "flex", gap, width }}>
      {Array.from({ length: segments }, (_, i) => {
        const amount = Math.min(1, Math.max(0, progress * segments - i));
        return (
          <div key={i} style={{ width: segment, height: 22, borderRadius: 11, background: night.rule, overflow: "hidden" }}>
            <div style={{ width: `${amount * 100}%`, height: "100%", background: color, borderRadius: 11 }} />
          </div>
        );
      })}
    </div>
  );
};

const Kicker: React.FC<{ children: React.ReactNode; color: string }> = ({ children, color }) => (
  <div style={{ color, fontSize: 34, fontWeight: 800, letterSpacing: 6, textTransform: "uppercase" }}>{children}</div>
);

const Title: React.FC<{ text: string; size?: number; color?: string }> = ({ text, size = 96, color = night.text }) => (
  <div style={{ color, fontSize: size, fontWeight: 900, lineHeight: 1.02, letterSpacing: -2, whiteSpace: "pre-line" }}>
    {text}
  </div>
);

// MARK: Scenes

const Opening: React.FC = () => {
  const frame = useCurrentFrame();
  const enter = useEnter(4);
  const progress = interpolate(frame, [20, 120], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.out(Easing.cubic) });
  return (
    <AbsoluteFill style={{ justifyContent: "center", padding: 130 }}>
      <div style={{ opacity: enter, transform: `translateY(${(1 - enter) * 40}px)` }}>
        <Kicker color={night.secondary}>Steps and water</Kicker>
        <div style={{ height: 24 }} />
        <Title text={"PROJECT\nGO"} size={190} />
        <div style={{ height: 70 }} />
        <TrackBar progress={progress} color={night.volt} />
      </div>
    </AbsoluteFill>
  );
};

const ScreenScene: React.FC<{
  duration: number;
  image: string;
  kicker: string;
  title: string;
  accent: string;
  side?: "left" | "right";
}> = ({ duration, image, kicker, title, accent, side = "left" }) => {
  const frame = useCurrentFrame();
  const text = useEnter(2);
  const phone = useEnter(8);
  const out = interpolate(frame, [duration - 12, duration], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const drift = interpolate(frame, [0, duration], [0, -40]);
  const direction = side === "left" ? 1 : -1;
  return (
    <AbsoluteFill style={{ opacity: out }}>
      <div style={{ position: "absolute", top: 170, left: 110, right: 110, opacity: text, transform: `translateY(${(1 - text) * 30}px)` }}>
        <Kicker color={accent}>{kicker}</Kicker>
        <div style={{ height: 20 }} />
        <Title text={title} size={88} />
      </div>
      <div
        style={{
          position: "absolute",
          bottom: -180 + drift,
          left: side === "left" ? 330 : 190,
          transform: `translateX(${(1 - phone) * 300 * direction}px) rotate(${(1 - phone) * 4 * direction}deg)`,
          opacity: phone,
        }}
      >
        <Phone image={image} />
      </div>
    </AbsoluteFill>
  );
};

const StreakScene: React.FC<{ duration: number }> = ({ duration }) => {
  const frame = useCurrentFrame();
  const text = useEnter(2);
  const left = useEnter(8);
  const right = useEnter(18);
  const out = interpolate(frame, [duration - 12, duration], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  return (
    <AbsoluteFill style={{ opacity: out }}>
      <div style={{ position: "absolute", top: 170, left: 110, right: 110, opacity: text }}>
        <Kicker color={night.highlight}>Streaks and badges</Kicker>
        <div style={{ height: 20 }} />
        <Title text={"Today stays\nopen till\nmidnight."} size={88} />
      </div>
      <div style={{ position: "absolute", bottom: -120, left: 40, transform: `translateY(${(1 - left) * 300}px) rotate(-5deg)`, opacity: left }}>
        <Phone image="night-streak.png" width={480} />
      </div>
      <div style={{ position: "absolute", bottom: -190, right: 40, transform: `translateY(${(1 - right) * 300}px) rotate(5deg)`, opacity: right }}>
        <Phone image="night-achievements.png" width={480} />
      </div>
    </AbsoluteFill>
  );
};

const ThemesScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const text = useEnter(2);
  const themes = [
    { image: "night-today.png", bg: night.canvas, name: "Night" },
    { image: "paper-today.png", bg: paperCanvas, name: "Paper" },
    { image: "signal-today.png", bg: signalBlue, name: "Signal" },
    { image: "focus-today.png", bg: "#000000", name: "Focus" },
  ];
  // The backdrop follows whichever theme is in front.
  const index = Math.min(themes.length - 1, Math.floor(interpolate(frame, [30, 200], [0, themes.length], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })));
  const current = themes[index];
  return (
    <AbsoluteFill style={{ backgroundColor: current.bg, transition: "none" }}>
      <div style={{ position: "absolute", top: 170, left: 110, opacity: text }}>
        <Kicker color={current.name === "Paper" ? "#1F7A3A" : night.volt}>Four themes</Kicker>
        <div style={{ height: 20 }} />
        <Title text={current.name} size={120} color={current.name === "Paper" ? "#111114" : night.text} />
      </div>
      {themes.map((theme, i) => {
        const enter = spring({ frame: frame - 30 - i * 42, fps, config: { damping: 200 } });
        return (
          <div
            key={theme.name}
            style={{
              position: "absolute",
              bottom: -200,
              left: 140 + i * 80,
              opacity: enter,
              transform: `translateY(${(1 - enter) * 500}px)`,
              zIndex: i,
            }}
          >
            <Phone image={theme.image} />
          </div>
        );
      })}
    </AbsoluteFill>
  );
};

const Closing: React.FC = () => {
  const lines = ["Every feature free.", "No ads.", "No account.", "Your data stays on your phone."];
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const brand = spring({ frame: frame - 150, fps, config: { damping: 200 } });
  return (
    <AbsoluteFill style={{ justifyContent: "center", padding: 110 }}>
      {lines.map((line, i) => {
        const enter = spring({ frame: frame - 6 - i * 20, fps, config: { damping: 200 } });
        return (
          <div key={line} style={{ opacity: enter, transform: `translateY(${(1 - enter) * 30}px)`, marginBottom: 18 }}>
            <Title text={line} size={i === 0 ? 92 : 72} color={i === 0 ? night.volt : night.text} />
          </div>
        );
      })}
      <div style={{ height: 120 }} />
      <div style={{ opacity: brand }}>
        <Title text="PROJECT GO" size={120} />
        <div style={{ height: 40 }} />
        <TrackBar progress={brand} color={night.volt} />
      </div>
    </AbsoluteFill>
  );
};

/** The screens use fixture data from the simulator; say so on screen. */
const SampleDataNote: React.FC = () => {
  const frame = useCurrentFrame();
  const visible = frame > 5 * FPS && frame < 51 * FPS;
  return visible ? (
    <div style={{ position: "absolute", bottom: 48, width: "100%", display: "flex", justifyContent: "center" }}>
      <div style={{ background: "rgba(11,11,15,0.82)", color: night.secondary, fontSize: 24, fontWeight: 600, padding: "10px 22px", borderRadius: 999 }}>
        Screens shown with sample data
      </div>
    </div>
  ) : null;
};
