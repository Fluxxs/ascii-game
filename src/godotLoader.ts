// Boots the embedded Godot 4.8 web export (single threaded) from data inlined in the bundle.
import wasmUrl from "./engine/godot.wasm.gz?url";
import pckUrl from "./engine/godot.pck.gz?url";
import engineSource from "./engine/godot.engine.txt?raw";
import audioWorklet from "./engine/audio.worklet.txt?raw";
import positionWorklet from "./engine/position.worklet.txt?raw";

type EngineInstance = { startGame: (config: Record<string, unknown>) => Promise<void> };
type EngineCtor = {
  new (config: Record<string, unknown>): EngineInstance;
  getMissingFeatures?: (opts: { threads: boolean }) => string[];
};

declare global {
  interface Window {
    __GodotEngine?: EngineCtor;
  }
}

async function gunzip(dataUrl: string): Promise<ArrayBuffer> {
  // decoded by hand so that strict content security policies cannot block data: fetches
  const binary = atob(dataUrl.slice(dataUrl.indexOf(",") + 1));
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  // some servers or dev tools may already have inflated the payload
  if (bytes[0] !== 0x1f || bytes[1] !== 0x8b) return bytes.buffer;
  const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"));
  return new Response(stream).arrayBuffer();
}

function blobScript(source: string): string {
  return URL.createObjectURL(new Blob([source], { type: "text/javascript" }));
}

let started: Promise<void> | null = null;

export function startGame(canvas: HTMLCanvasElement, onStatus: (text: string) => void): Promise<void> {
  started ??= boot(canvas, onStatus);
  return started;
}

async function boot(canvas: HTMLCanvasElement, onStatus: (text: string) => void) {
  if (typeof DecompressionStream === "undefined") {
    throw new Error("This browser is too old: DecompressionStream is missing.");
  }
  onStatus("unpacking engine");
  const [wasm, pck] = await Promise.all([gunzip(wasmUrl), gunzip(pckUrl)]);

  const realFetch = window.fetch.bind(window);
  window.fetch = (input: RequestInfo | URL, init?: RequestInit) => {
    const url = input instanceof Request ? input.url : String(input);
    if (url.endsWith("godot.wasm")) {
      return Promise.resolve(new Response(wasm.slice(0), { headers: { "Content-Type": "application/wasm" } }));
    }
    if (url.endsWith("godot.pck")) return Promise.resolve(new Response(pck.slice(0)));
    return realFetch(input, init);
  };

  if (typeof AudioWorklet !== "undefined") {
    const audioUrl = blobScript(audioWorklet);
    const positionUrl = blobScript(positionWorklet);
    const addModule = AudioWorklet.prototype.addModule;
    AudioWorklet.prototype.addModule = function (url: string | URL, options?: WorkletOptions) {
      const name = String(url);
      if (name.endsWith("audio.position.worklet.js")) return addModule.call(this, positionUrl, options);
      if (name.endsWith("audio.worklet.js")) return addModule.call(this, audioUrl, options);
      return addModule.call(this, url, options);
    };
  }

  const script = document.createElement("script");
  script.textContent = `${engineSource}\n;window.__GodotEngine = Engine;`;
  document.body.appendChild(script);
  const Engine = window.__GodotEngine;
  if (!Engine) throw new Error("The engine script could not run (inline scripts blocked?).");
  const missing = Engine.getMissingFeatures?.({ threads: false }) ?? [];
  if (missing.length) throw new Error("Missing browser features: " + missing.join(", "));

  onStatus("starting");
  const engine = new Engine({
    canvas,
    executable: "godot",
    canvasResizePolicy: 2,
    focusCanvas: true,
    args: [],
    emscriptenPoolSize: 8,
    godotPoolSize: 4,
    fileSizes: { "godot.wasm": wasm.byteLength, "godot.pck": pck.byteLength },
  });
  await engine.startGame({});
}
