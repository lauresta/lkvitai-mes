// One JSON object per line on stderr (the HTTP transport does not use stdio, but stderr keeps stdout free should it ever be). The property names are
// the Serilog compact ones the .NET services write, so Vector / VictoriaLogs parse every service the same way: @t time, @m message, @l level (missing =
// Information), @x exception text; plus Module / Environment / Release as the .NET services' enrichers do.

type Event = Record<string, unknown>;

const text = (value: string | undefined): string | undefined => value?.trim() || undefined;

function levelOf(event: Event): string | undefined {
  if (event.msg === 'fatal') return 'Fatal';
  if (event.msg === 'error' || event.error instanceof Error) return 'Error';
  if (event.msg === 'token_refused') return 'Warning';
  if (event.msg === 'request' && typeof event.status === 'number') return event.status >= 500 ? 'Error' : event.status >= 400 ? 'Warning' : undefined;
  return undefined;
}

function messageOf(event: Event): string {
  if (event.msg === 'request') return `${String(event.method)} ${String(event.path)} ${String(event.status)} in ${String(event.ms)} ms`;
  return String(event.msg ?? '');
}

/** The log line (without the trailing newline) for an event; exported for tests. */
export function formatLog(event: Event, env: Readonly<Record<string, string | undefined>> = process.env, now: Date = new Date()): string {
  const { msg: _msg, error, ...rest } = event;
  const exception = error instanceof Error ? (error.stack ?? `${error.name}: ${error.message}`) : typeof error === 'string' ? error : undefined;
  const entry: Event = { '@t': now.toISOString(), '@m': messageOf(event) };
  const level = levelOf(event);
  if (level) entry['@l'] = level;
  if (exception) entry['@x'] = exception;
  Object.assign(entry, rest, { Module: 'mcp' });
  const environment = text(env.SENTRY_ENVIRONMENT);
  const release = text(env.SENTRY_RELEASE);
  if (environment) entry.Environment = environment;
  if (release) entry.Release = release;
  return JSON.stringify(entry);
}

export const stderrLog = (event: Event): void => void process.stderr.write(formatLog(event) + '\n');