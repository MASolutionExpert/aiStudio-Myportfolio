'use client';

import React, { useEffect, useState } from 'react';

interface TimeClockProps {
  timezone?: string;
  locationLabel?: string;
}

export function TimeClock({
  timezone = 'America/Los_Angeles',
  locationLabel = 'SF, USA',
}: TimeClockProps) {
  const [timeStr, setTimeStr] = useState<string>('--:--:-- PST');

  useEffect(() => {
    const updateTime = () => {
      try {
        const now = new Date();
        const formatted = new Intl.DateTimeFormat('en-US', {
          timeZone: timezone,
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit',
          hour12: false,
          timeZoneName: 'short',
        }).format(now);
        setTimeStr(formatted);
      } catch {
        setTimeStr(new Date().toLocaleTimeString());
      }
    };

    updateTime();
    const interval = setInterval(updateTime, 1000);
    return () => clearInterval(interval);
  }, [timezone]);

  return (
    <div className="flex items-center gap-2 font-mono text-xs text-muted">
      <span className="relative flex h-2 w-2">
        <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-crimson-400 opacity-75" />
        <span className="relative inline-flex h-2 w-2 rounded-full bg-crimson-500" />
      </span>
      <span className="uppercase text-bone font-medium">{locationLabel}</span>
      <span className="text-hairline-bright">•</span>
      <span suppressHydrationWarning className="tabular-nums tracking-wider text-bone font-semibold">{timeStr}</span>
    </div>
  );
}
