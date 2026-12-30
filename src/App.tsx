import { useRef, useState } from "react";
import { startGame } from "./godotLoader";

type Phase = "idle" | "loading" | "running" | "error";

export default function App() {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [phase, setPhase] = useState<Phase>("idle");
  const [status, setStatus] = useState("");

  const launch = async () => {
    if (!canvasRef.current) return;
    setPhase("loading");
    // full screen + landscape on phones; both are optional and may be refused
    if (window.matchMedia("(pointer: coarse)").matches) {
      try {
        await document.documentElement.requestFullscreen();
        const orientation = screen.orientation as ScreenOrientation & { lock?: (o: string) => Promise<void> };
        await orientation.lock?.("landscape");
      } catch {
        /* not supported here */
      }
    }
    try {
      await startGame(canvasRef.current, setStatus);
      setPhase("running");
      canvasRef.current.focus();
    } catch (error) {
      setStatus(error instanceof Error ? error.message : String(error));
      setPhase("error");
    }
  };

  return (
    <main className="fixed inset-0 overflow-hidden bg-[#03060a] font-mono text-emerald-100 select-none">
      <canvas
        id="canvas"
        ref={canvasRef}
        tabIndex={0}
        onContextMenu={(e) => e.preventDefault()}
        className="block h-full w-full touch-none outline-none"
      />
      {phase !== "running" && (
        <div className="absolute inset-0 flex flex-col items-center justify-center gap-6 bg-[#03060a] p-6 text-center">
          <p className="text-xs tracking-[0.5em] text-emerald-500/70">#@%*+=:. .:=+*%@#</p>
          <h1 className="text-4xl font-bold tracking-widest text-emerald-300 sm:text-6xl">ASCII 3D SURVIVOR</h1>
          <p className="max-w-md text-sm text-slate-400">
            A 3D action roguelike made in Godot 4.8. Survive three alien planets, rendered entirely in coloured text.
          </p>
          {phase === "idle" && (
            <button
              onClick={launch}
              className="border-2 border-emerald-400 bg-emerald-950/60 px-10 py-4 text-xl font-bold tracking-widest hover:bg-emerald-800/60"
            >
              ▶ LAUNCH
            </button>
          )}
          {phase === "loading" && <p className="animate-pulse text-emerald-300">{status || "loading"}…</p>}
          {phase === "error" && <p className="max-w-lg text-red-400">Could not start: {status}</p>}
          <p className="max-w-lg text-xs leading-relaxed text-slate-500">
            Desktop: WASD move · drag or Q/E rotate · wheel zoom · Esc pause
            <br />
            Touch: left thumb moves · right side rotates · pinch zooms (landscape)
          </p>
        </div>
      )}
    </main>
  );
}
