'use client';

import React from 'react';

/**
 * 1. Live Typing Code Window Visual
 */
export function CodeWindowVisual() {
  return (
    <div className="relative h-32 w-full overflow-hidden rounded-xl border border-hairline bg-ink-950 p-3 font-mono text-[11px] select-none">
      {/* Window Controls */}
      <div className="flex items-center gap-1.5 border-b border-hairline/60 pb-2 mb-2">
        <span className="h-2 w-2 rounded-full bg-crimson-500/80" />
        <span className="h-2 w-2 rounded-full bg-yellow-500/80" />
        <span className="h-2 w-2 rounded-full bg-emerald-500/80" />
        <span className="ml-2 text-[9px] text-muted tracking-wider">distributed-engine.ts</span>
      </div>

      <div className="flex flex-col gap-1 text-muted">
        <div className="flex items-center gap-2">
          <span className="text-crimson-400">const</span>
          <span className="text-bone">cluster</span>
          <span>=</span>
          <span className="text-emerald-400">new</span>
          <span className="text-yellow-300">ResilientNode</span>();
        </div>
        <div className="flex items-center gap-2">
          <span className="text-muted/60 pl-3">await</span>
          <span className="text-bone">cluster</span>.<span className="text-yellow-300">settleBatch</span>(
          <span className="text-crimson-400">idempotencyKey</span>
          );
        </div>
        <div className="flex items-center gap-2">
          <span className="text-emerald-400">{'// SLA: 99.999% verified'}</span>
          <span className="inline-block h-3 w-1.5 bg-crimson-500 animate-pulse" />
        </div>
      </div>
    </div>
  );
}

/**
 * 2. Animated Waveform & Low-Latency Pulse Visual
 */
export function WaveformVisual() {
  const bars = [40, 75, 30, 95, 60, 85, 45, 100, 65, 80, 50, 90, 35, 70, 85, 60];

  return (
    <div className="relative h-32 w-full flex items-end justify-between gap-1.5 rounded-xl border border-hairline bg-ink-950 p-4 select-none overflow-hidden">
      <div className="absolute top-3 left-4 flex items-center gap-2">
        <span className="h-1.5 w-1.5 rounded-full bg-emerald-400 animate-ping" />
        <span className="font-mono text-[9px] uppercase tracking-wider text-muted">
          P99 LATENCY // 7.8MS
        </span>
      </div>

      {bars.map((height, i) => (
        <div
          key={i}
          className="w-full rounded-t-sm bg-gradient-to-t from-crimson-950 via-crimson-600 to-crimson-400 transition-all duration-300"
          style={{
            height: `${height}%`,
            animation: `waveform-bounce 1.${(i % 5) + 2}s ease-in-out infinite alternate`,
            animationDelay: `${i * 0.08}s`,
          }}
        />
      ))}

      <style jsx>{`
        @keyframes waveform-bounce {
          0% { transform: scaleY(0.3); opacity: 0.6; }
          100% { transform: scaleY(1); opacity: 1; }
        }
      `}</style>
    </div>
  );
}

/**
 * 3. Server Rack Telemetry Visual
 */
export function ServerRackVisual() {
  return (
    <div className="relative h-32 w-full flex flex-col justify-between rounded-xl border border-hairline bg-ink-950 p-3 select-none">
      {[1, 2, 3].map((rack) => (
        <div
          key={rack}
          className="flex items-center justify-between rounded-lg border border-hairline/80 bg-ink-900/90 px-3 py-1.5"
        >
          <div className="flex items-center gap-2">
            <span
              className={`h-2 w-2 rounded-full ${
                rack === 1 ? 'bg-emerald-400' : rack === 2 ? 'bg-crimson-500' : 'bg-bone'
              } animate-pulse`}
            />
            <span className="font-mono text-[10px] text-bone font-medium">
              CLUSTER_NODE_0{rack}
            </span>
          </div>

          <div className="flex items-center gap-3">
            <div className="h-1.5 w-20 rounded-full bg-white/5 overflow-hidden">
              <div
                className="h-full bg-crimson-500 rounded-full"
                style={{ width: `${rack * 30 + 15}%` }}
              />
            </div>
            <span className="font-mono text-[9px] text-muted">
              {rack * 24 + 18}% CPU
            </span>
          </div>
        </div>
      ))}
    </div>
  );
}

/**
 * 4. Rotating Dotted Wireframe Globe / Network Cluster Visual
 */
export function GlobeVisual() {
  return (
    <div className="relative h-32 w-full flex items-center justify-center rounded-xl border border-hairline bg-ink-950 p-2 select-none overflow-hidden">
      <svg
        className="h-28 w-28 animate-[spin_24s_linear_infinite]"
        viewBox="0 0 100 100"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
      >
        <circle cx="50" cy="50" r="44" stroke="rgba(226, 55, 43, 0.25)" strokeWidth="1" strokeDasharray="3 3" />
        <ellipse cx="50" cy="50" rx="44" ry="18" stroke="rgba(255, 255, 255, 0.2)" strokeWidth="1" />
        <ellipse cx="50" cy="50" rx="18" ry="44" stroke="rgba(226, 55, 43, 0.4)" strokeWidth="1" />
        <line x1="6" y1="50" x2="94" y2="50" stroke="rgba(255, 255, 255, 0.15)" strokeWidth="1" />
        <line x1="50" y1="6" x2="50" y2="94" stroke="rgba(226, 55, 43, 0.2)" strokeWidth="1" />
        
        {/* Network Active Nodes */}
        <circle cx="28" cy="36" r="2.5" fill="#E2372B" />
        <circle cx="72" cy="64" r="2.5" fill="#EDEAE6" />
        <circle cx="50" cy="50" r="3" fill="#FF6A55" />
        <circle cx="68" cy="30" r="2" fill="#E2372B" />
        <circle cx="32" cy="68" r="2" fill="#EDEAE6" />
      </svg>

      <div className="absolute bottom-2 left-3 font-mono text-[9px] uppercase tracking-wider text-muted">
        GLOBAL MESH // ACTIVE
      </div>
    </div>
  );
}
