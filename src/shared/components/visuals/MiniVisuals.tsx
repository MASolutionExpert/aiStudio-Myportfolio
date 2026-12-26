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
            animationDelay: `${(i * 0.08).toFixed(2)}s`,
          }}
        />
      ))}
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
            <div className="h-1.5 w-20 rounded-full bg-line/5 overflow-hidden">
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
 * 4. Orbit: idea, product and growth circling the business core (CSS only).
 */
export function GlobeVisual() {
  return (
    <div
      className="relative h-32 w-full overflow-hidden rounded-xl border border-hairline bg-ink-950 select-none"
      aria-hidden="true"
    >
      <div className="orbit">
        <svg viewBox="0 0 240 112" fill="none">
          <ellipse cx="120" cy="56" rx="100" ry="38" className="orbit-ring" />
          <ellipse cx="120" cy="56" rx="58" ry="22" className="orbit-ring orbit-ring-flow" />
        </svg>
        <span className="orbit-halo" />
        <span className="orbit-core">ROI</span>
        {['IDEA', 'PRODUCT', 'GROWTH'].map((label, i) => (
          <span key={label} className="orbit-chip" style={{ animationDelay: `${-4 * i}s` }}>
            {label}
          </span>
        ))}
        <span className="orbit-dot" />
        <span className="orbit-dot" style={{ animationDelay: '-3s' }} />
      </div>
    </div>
  );
}
