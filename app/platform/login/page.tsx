import { loginPlatformAction } from '../actions';
import Link from 'next/link';
import { Shield, KeyRound, Server, ArrowLeft, Terminal } from 'lucide-react';

export const metadata = {
  title: 'Platform Operations Access | Version 19.1',
  description: 'Restricted Platform Owner operational interface.',
};

export default function PlatformLoginPage() {
  return (
    <div className="min-h-screen bg-[#050505] text-[#FAFAFA] flex flex-col items-center justify-center p-4 selection:bg-[#E2372B]/30 relative overflow-hidden">
      {/* Background architectural grid */}
      <div
        className="absolute inset-0 pointer-events-none opacity-20"
        style={{
          backgroundImage:
            'linear-gradient(to right, rgba(226,55,43,0.1) 1px, transparent 1px), linear-gradient(to bottom, rgba(226,55,43,0.1) 1px, transparent 1px)',
          backgroundSize: '48px 48px',
        }}
      />

      <div className="w-full max-w-md z-10">
        <div className="mb-6 flex items-center justify-between">
          <Link
            href="/"
            className="inline-flex items-center gap-2 text-xs font-mono text-[#888888] hover:text-[#FAFAFA] transition-colors"
          >
            <ArrowLeft className="w-3.5 h-3.5" />
            <span>RETURN TO PUBLIC PORTAL</span>
          </Link>

          <span className="text-[10px] font-mono px-2 py-0.5 rounded border border-[#E2372B]/30 bg-[#E2372B]/10 text-[#E2372B]">
            TIER 1 • PLATFORM OWNER
          </span>
        </div>

        <div className="rounded-xl border border-white/10 bg-[#0A0A0A]/90 p-8 shadow-2xl backdrop-blur-md relative">
          <div className="absolute top-0 left-0 right-0 h-1 bg-gradient-to-r from-transparent via-[#E2372B] to-transparent rounded-t-xl" />

          <div className="flex items-center gap-3 mb-6">
            <div className="w-10 h-10 rounded-lg bg-[#E2372B]/10 border border-[#E2372B]/30 flex items-center justify-center text-[#E2372B]">
              <Server className="w-5 h-5" />
            </div>
            <div>
              <h1 className="text-lg font-semibold tracking-tight text-white flex items-center gap-2">
                Platform Operations
                <span className="text-[10px] font-mono text-zinc-500">v19.1</span>
              </h1>
              <p className="text-xs text-zinc-400">Software Owner & Infrastructure Control</p>
            </div>
          </div>

          <form action={loginPlatformAction} className="space-y-4">
            <div>
              <label className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5">
                Operator Username
              </label>
              <div className="relative">
                <Shield className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  name="username"
                  type="text"
                  required
                  placeholder="platform_owner"
                  defaultValue="platform_owner"
                  className="w-full bg-[#111111] border border-white/10 rounded-lg pl-9 pr-3 py-2 text-sm text-white placeholder-zinc-600 focus:outline-none focus:border-[#E2372B] transition-colors font-mono"
                />
              </div>
            </div>

            <div>
              <div className="flex items-center justify-between mb-1.5">
                <label className="block text-xs font-mono text-zinc-400 uppercase tracking-wider">
                  Master Password
                </label>
                <span className="text-[10px] font-mono text-zinc-500">Argon2id Protected</span>
              </div>
              <div className="relative">
                <KeyRound className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  name="password"
                  type="password"
                  required
                  placeholder="••••••••••••••••"
                  className="w-full bg-[#111111] border border-white/10 rounded-lg pl-9 pr-3 py-2 text-sm text-white placeholder-zinc-600 focus:outline-none focus:border-[#E2372B] transition-colors font-mono"
                />
              </div>
            </div>

            <button
              type="submit"
              className="w-full mt-2 py-2.5 px-4 rounded-lg bg-[#E2372B] hover:bg-[#c92f24] text-white font-mono text-xs font-medium uppercase tracking-wider transition-all duration-200 flex items-center justify-center gap-2 shadow-lg shadow-[#E2372B]/20 cursor-pointer"
            >
              <Terminal className="w-4 h-4" />
              <span>Authenticate Operator</span>
            </button>
          </form>

          <div className="mt-6 pt-6 border-t border-white/5 space-y-2 text-[11px] font-mono text-zinc-500">
            <div className="flex items-center justify-between">
              <span>Security Domain:</span>
              <span className="text-zinc-400">/platform (Tier 1)</span>
            </div>
            <div className="flex items-center justify-between">
              <span>Session Isolation:</span>
              <span className="text-zinc-400">platform_session</span>
            </div>
            <div className="flex items-center justify-between">
              <span>Client Admin:</span>
              <Link href="/admin/login" className="text-[#E2372B] hover:underline">
                Go to /admin/login →
              </Link>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
