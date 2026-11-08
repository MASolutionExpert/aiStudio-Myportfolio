import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import {
  requirePlatformOwner,
  PLATFORM_SESSION_COOKIE,
} from '@/src/core/auth';
import { db } from '@/src/lib/db';
import { env } from '@/src/core/config';
import {
  createClientAdminAction,
  logoutPlatformAction,
  triggerPlatformSyncAction,
} from './actions';
import {
  Shield,
  Server,
  Users,
  Activity,
  LogOut,
  RefreshCw,
  Database,
  Lock,
  HardDrive,
  Cpu,
  CheckCircle2,
  UserPlus,
} from 'lucide-react';

export const metadata = {
  title: 'Platform Operations Control | Master Spec v19.1',
  description: 'Software Owner & Infrastructure Control Panel',
};

export default async function PlatformDashboardPage() {
  const cookieStore = await cookies();
  const token = cookieStore.get(PLATFORM_SESSION_COOKIE)?.value;
  const owner = await requirePlatformOwner(token);

  if (!owner) {
    redirect('/platform/login');
  }

  // Query Client Admins
  let clientAdmins: Array<{ id: string; name: string; email: string; role: string; createdAt: Date }> = [];
  let auditLogs: Array<{ id: string; action: string; actorLabel: string; entity: string; createdAt: Date; ip?: string | null }> = [];
  let dbHealthy = false;

  try {
    const [admins, logs] = await Promise.all([
      db.user.findMany({
        where: { role: 'ADMIN' },
        orderBy: { createdAt: 'desc' },
        select: { id: true, name: true, email: true, role: true, createdAt: true },
      }),
      db.auditEvent.findMany({
        take: 10,
        orderBy: { createdAt: 'desc' },
      }),
    ]);
    clientAdmins = admins;
    auditLogs = logs;
    dbHealthy = true;
  } catch {
    dbHealthy = false;
  }

  const memoryUsage = process.memoryUsage();
  const heapMB = Math.round(memoryUsage.heapUsed / 1024 / 1024);
  const totalMB = Math.round(memoryUsage.heapTotal / 1024 / 1024);
  const uptimeMinutes = Math.floor(process.uptime() / 60);

  return (
    <div className="min-h-screen bg-[#050505] text-[#FAFAFA] p-6 lg:p-12 relative">
      {/* Background architectural grid */}
      <div
        className="absolute inset-0 pointer-events-none opacity-15"
        style={{
          backgroundImage:
            'linear-gradient(to right, rgba(226,55,43,0.1) 1px, transparent 1px), linear-gradient(to bottom, rgba(226,55,43,0.1) 1px, transparent 1px)',
          backgroundSize: '48px 48px',
        }}
      />

      <div className="max-w-7xl mx-auto space-y-8 relative z-10">
        {/* Header Bar */}
        <header className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-6 border-b border-white/10">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-lg bg-[#E2372B]/10 border border-[#E2372B]/30 flex items-center justify-center text-[#E2372B]">
              <Server className="w-5 h-5" />
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h1 className="text-xl font-bold tracking-tight text-white">Platform Operations Control</h1>
                <span className="text-[10px] font-mono px-2 py-0.5 rounded border border-[#E2372B]/30 bg-[#E2372B]/10 text-[#E2372B]">
                  TIER 1 • v19.1
                </span>
              </div>
              <p className="text-xs text-zinc-400">
                Software Owner Domain: <span className="font-mono text-zinc-200">@{owner.username}</span>
              </p>
            </div>
          </div>

          <div className="flex items-center gap-3">
            <form action={triggerPlatformSyncAction}>
              <button
                type="submit"
                className="inline-flex items-center gap-2 px-3 py-1.5 rounded-lg border border-white/10 hover:border-white/20 bg-white/5 text-xs font-mono text-zinc-300 hover:text-white transition-colors cursor-pointer"
              >
                <RefreshCw className="w-3.5 h-3.5 text-zinc-400" />
                <span>Sync Platform Owner</span>
              </button>
            </form>

            <form action={logoutPlatformAction}>
              <button
                type="submit"
                className="inline-flex items-center gap-2 px-3 py-1.5 rounded-lg border border-red-500/20 bg-red-500/10 hover:bg-red-500/20 text-xs font-mono text-red-400 transition-colors cursor-pointer"
              >
                <LogOut className="w-3.5 h-3.5" />
                <span>Terminate Session</span>
              </button>
            </form>
          </div>
        </header>

        {/* Diagnostics & Operational Status Cards */}
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>PROJECT MODE</span>
              <Shield className="w-4 h-4 text-[#E2372B]" />
            </div>
            <div className="text-base font-semibold text-white">Mode 1 — Lightweight</div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">Portfolio & CMS Modular Monolith</p>
          </div>

          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>DATABASE STATUS</span>
              <Database className="w-4 h-4 text-emerald-400" />
            </div>
            <div className="text-base font-semibold text-white flex items-center gap-2">
              <span className={`w-2 h-2 rounded-full ${dbHealthy ? 'bg-emerald-400' : 'bg-amber-400'}`} />
              {dbHealthy ? 'PostgreSQL Active' : 'Offline / Standby'}
            </div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">Prisma ORM Client Connected</p>
          </div>

          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>RUNTIME & UPTIME</span>
              <Cpu className="w-4 h-4 text-zinc-400" />
            </div>
            <div className="text-base font-semibold text-white">
              {process.version} ({uptimeMinutes}m)
            </div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">
              Heap: {heapMB}MB / {totalMB}MB ({process.arch})
            </p>
          </div>

          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>STORAGE DRIVER</span>
              <HardDrive className="w-4 h-4 text-zinc-400" />
            </div>
            <div className="text-base font-semibold text-white">Local Persistent</div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">
              Root: <span className="text-zinc-400">{env.STORAGE_ROOT}</span>
            </p>
          </div>
        </div>

        {/* Two-Column Grid: Client Admin Account Management & Security Audit Logs */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
          {/* Section 1: Client Admin Account Management */}
          <section className="rounded-xl border border-white/10 bg-[#0A0A0A] p-6 space-y-6">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Users className="w-4 h-4 text-[#E2372B]" />
                <h2 className="text-sm font-semibold tracking-wide uppercase font-mono text-zinc-200">
                  Client Admin Accounts (Tier 2)
                </h2>
              </div>
              <span className="text-xs font-mono text-zinc-500">{clientAdmins.length} registered</span>
            </div>

            {/* Existing Client Admins Table */}
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead>
                  <tr className="border-b border-white/10 text-zinc-500 font-mono">
                    <th className="pb-2">NAME</th>
                    <th className="pb-2">EMAIL</th>
                    <th className="pb-2">ROLE</th>
                    <th className="pb-2">CREATED</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-white/5 font-mono">
                  {clientAdmins.map((admin) => (
                    <tr key={admin.id} className="text-zinc-300">
                      <td className="py-2.5 font-medium text-white">{admin.name}</td>
                      <td className="py-2.5 text-zinc-400">{admin.email}</td>
                      <td className="py-2.5">
                        <span className="px-1.5 py-0.5 rounded text-[10px] bg-white/5 border border-white/10 text-zinc-300">
                          {admin.role}
                        </span>
                      </td>
                      <td className="py-2.5 text-zinc-500">{new Date(admin.createdAt).toLocaleDateString()}</td>
                    </tr>
                  ))}
                  {clientAdmins.length === 0 && (
                    <tr>
                      <td colSpan={4} className="py-6 text-center text-zinc-500">
                        No Client Admin accounts provisioned yet. Use the form below to create one.
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>

            {/* Create Client Admin Form */}
            <div className="pt-4 border-t border-white/10 space-y-3">
              <div className="flex items-center gap-2 text-xs font-mono text-zinc-300">
                <UserPlus className="w-3.5 h-3.5 text-[#E2372B]" />
                <span>Provision New Client Admin</span>
              </div>

              <form action={createClientAdminAction} className="space-y-3">
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[11px] font-mono text-zinc-400 mb-1">Full Name</label>
                    <input
                      name="name"
                      type="text"
                      required
                      placeholder="Mohammadreza Alborzi"
                      className="w-full bg-[#111111] border border-white/10 rounded-lg px-3 py-1.5 text-xs text-white placeholder-zinc-600 focus:outline-none focus:border-[#E2372B] font-mono"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] font-mono text-zinc-400 mb-1">Email Address</label>
                    <input
                      name="email"
                      type="email"
                      required
                      placeholder="admin@alborzi.dev"
                      className="w-full bg-[#111111] border border-white/10 rounded-lg px-3 py-1.5 text-xs text-white placeholder-zinc-600 focus:outline-none focus:border-[#E2372B] font-mono"
                    />
                  </div>
                </div>

                <div>
                  <label className="block text-[11px] font-mono text-zinc-400 mb-1">Temporary Password (Argon2id Hashed)</label>
                  <input
                    name="password"
                    type="password"
                    required
                    placeholder="••••••••••••••••"
                    className="w-full bg-[#111111] border border-white/10 rounded-lg px-3 py-1.5 text-xs text-white placeholder-zinc-600 focus:outline-none focus:border-[#E2372B] font-mono"
                  />
                </div>

                <button
                  type="submit"
                  className="w-full py-2 px-3 rounded-lg bg-white/10 hover:bg-white/15 border border-white/15 text-xs font-mono text-white transition-colors cursor-pointer flex items-center justify-center gap-2"
                >
                  <Lock className="w-3.5 h-3.5" />
                  <span>Create Client Admin Account</span>
                </button>
              </form>
            </div>
          </section>

          {/* Section 2: Security & Audit Event Viewer */}
          <section className="rounded-xl border border-white/10 bg-[#0A0A0A] p-6 space-y-6">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Activity className="w-4 h-4 text-[#E2372B]" />
                <h2 className="text-sm font-semibold tracking-wide uppercase font-mono text-zinc-200">
                  Security & Operational Audit Logs
                </h2>
              </div>
              <span className="text-xs font-mono text-zinc-500">Immutable Records</span>
            </div>

            <div className="space-y-3 max-h-[460px] overflow-y-auto pr-2">
              {auditLogs.map((log) => (
                <div key={log.id} className="p-3 rounded-lg border border-white/5 bg-[#111111] space-y-1 font-mono text-xs">
                  <div className="flex items-center justify-between">
                    <span className="font-semibold text-white flex items-center gap-1.5">
                      <CheckCircle2 className="w-3.5 h-3.5 text-[#E2372B]" />
                      {log.action}
                    </span>
                    <span className="text-[10px] text-zinc-500">
                      {new Date(log.createdAt).toLocaleTimeString()}
                    </span>
                  </div>
                  <div className="text-[11px] text-zinc-400 flex items-center justify-between">
                    <span>Actor: {log.actorLabel}</span>
                    <span>Entity: {log.entity}</span>
                  </div>
                </div>
              ))}
              {auditLogs.length === 0 && (
                <div className="py-12 text-center text-zinc-500 font-mono text-xs">
                  No security audit events recorded yet.
                </div>
              )}
            </div>
          </section>
        </div>
      </div>
    </div>
  );
}
