export type LogLevel = 'info' | 'warn' | 'error' | 'debug';

export interface LogEntry {
  timestamp: string;
  level: LogLevel;
  message: string;
  requestId?: string;
  path?: string;
  method?: string;
  statusCode?: number;
  durationMs?: number;
  metadata?: Record<string, unknown>;
  error?: {
    name: string;
    message: string;
    // Stack is only logged internally in non-production environments
    stack?: string;
  };
}

class StructuredLogger {
  private isProd = process.env.NODE_ENV === 'production';

  private format(entry: LogEntry): string {
    return JSON.stringify(entry);
  }

  log(level: LogLevel, message: string, meta: Partial<LogEntry> = {}) {
    const entry: LogEntry = {
      timestamp: new Date().toISOString(),
      level,
      message,
      ...meta,
    };

    // Sanitize stack in production for defense in depth
    if (this.isProd && entry.error?.stack) {
      delete entry.error.stack;
    }

    const output = this.format(entry);

    switch (level) {
      case 'error':
        console.error(output);
        break;
      case 'warn':
        console.warn(output);
        break;
      case 'debug':
        if (!this.isProd) console.debug(output);
        break;
      default:
        console.log(output);
        break;
    }
  }

  info(message: string, meta: Partial<LogEntry> = {}) {
    this.log('info', message, meta);
  }

  warn(message: string, meta: Partial<LogEntry> = {}) {
    this.log('warn', message, meta);
  }

  error(message: string, meta: Partial<LogEntry> = {}) {
    this.log('error', message, meta);
  }

  debug(message: string, meta: Partial<LogEntry> = {}) {
    this.log('debug', message, meta);
  }
}

export const logger = new StructuredLogger();

/**
 * Warn when a repository catches a DB/cache error and silently serves fallback
 * (seed/default) content, so runtime outages are visible in logs instead of masked.
 */
export function warnDbFallback(source: string, error: unknown): void {
  logger.warn(`Repository read failed; serving fallback defaults`, {
    metadata: { source, error: String(error) },
  });
}
