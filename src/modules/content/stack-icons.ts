import {
  siApachekafka,
  siBun,
  siCloudflare,
  siDocker,
  siDrizzle,
  siFastapi,
  siGo,
  siGraphql,
  siKubernetes,
  siLinux,
  siNestjs,
  siNextdotjs,
  siNginx,
  siNodedotjs,
  siOpentelemetry,
  siPostgresql,
  siPrisma,
  siPython,
  siReact,
  siRedis,
  siRust,
  siSvelte,
  siTailwindcss,
  siTerraform,
  siTrpc,
  siTypescript,
  siVite,
  siVuedotjs,
  type SimpleIcon,
} from 'simple-icons';

export interface StackIconMeta {
  key: string;
  label: string;
  path: string;
  color: string;
}

const ICON_MAP: Record<string, SimpleIcon> = {
  typescript: siTypescript,
  nextjs: siNextdotjs,
  react: siReact,
  nodejs: siNodedotjs,
  go: siGo,
  rust: siRust,
  python: siPython,
  bun: siBun,
  nestjs: siNestjs,
  fastapi: siFastapi,
  graphql: siGraphql,
  trpc: siTrpc,
  tailwindcss: siTailwindcss,
  postgresql: siPostgresql,
  redis: siRedis,
  prisma: siPrisma,
  drizzle: siDrizzle,
  kafka: siApachekafka,
  docker: siDocker,
  kubernetes: siKubernetes,
  terraform: siTerraform,
  opentelemetry: siOpentelemetry,
  cloudflare: siCloudflare,
  svelte: siSvelte,
  vuejs: siVuedotjs,
  vite: siVite,
  nginx: siNginx,
  linux: siLinux,
};

function isDarkHex(hex: string): boolean {
  const clean = hex.replace('#', '');
  if (clean.length !== 6) return false;
  const r = parseInt(clean.slice(0, 2), 16);
  const g = parseInt(clean.slice(2, 4), 16);
  const b = parseInt(clean.slice(4, 6), 16);
  const luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  return luminance < 0.32;
}

export function resolveStackIcon(iconKey: string): StackIconMeta | null {
  const normalized = iconKey.trim().toLowerCase();
  const icon = ICON_MAP[normalized];
  if (!icon) return null;

  return {
    key: normalized,
    label: icon.title,
    path: icon.path,
    color: isDarkHex(icon.hex) ? '#EDEAE6' : `#${icon.hex}`,
  };
}

export const STACK_ICON_OPTIONS: Array<{ key: string; label: string }> = Object.entries(ICON_MAP).map(
  ([key, icon]) => ({
    key,
    label: icon.title,
  })
);
