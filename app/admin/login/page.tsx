import { loginAdminAction } from '../actions';
import Link from 'next/link';
import { Shield, KeyRound, Mail, ArrowLeft, LogIn } from 'lucide-react';

export const metadata = {
  title: 'Client Admin Login | CMS Portal',
  description: 'Client administrator login portal for content and consultation management.',
};

export default function AdminLoginPage() {
  return (
    <div className="min-h-screen bg-[#050505] text-[#FAFAFA] flex flex-col items-center justify-center p-4 selection:bg-[#E2372B]/30 relative overflow-hidden">
      {/* Background architectural grid */}
      <div
        className="absolute inset-0 pointer-events-none opacity-20"
        style={{
          backgroundImage:
            'linear-gradient(to right, rgba(255,255,255,0.05) 1px, transparent 1px), linear-gradient(to bottom, rgba(255,255,255,0.05) 1px, transparent 1px)',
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
        </div>

        <div className="rounded-xl border border-white/10 bg-[#0A0A0A]/90 p-8 shadow-2xl backdrop-blur-md relative">
          <div className="flex items-center gap-3 mb-6">
            <div className="w-10 h-10 rounded-lg bg-white/10 border border-white/20 flex items-center justify-center text-white">
              <Shield className="w-5 h-5" />
            </div>
            <div>
              <h1 className="text-lg font-semibold tracking-tight text-white">Client Admin Portal</h1>
              <p className="text-xs text-zinc-400">Content & Business Management System</p>
            </div>
          </div>

          <form action={loginAdminAction} className="space-y-4">
            <div>
              <label className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5">
                Admin Email Address
              </label>
              <div className="relative">
                <Mail className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  name="email"
                  type="email"
                  required
                  placeholder="admin@alborzi.dev"
                  defaultValue="miladalefbusiness@gmail.com"
                  className="w-full bg-[#111111] border border-white/10 rounded-lg pl-9 pr-3 py-2 text-sm text-white placeholder-zinc-600 focus:outline-none focus:border-[#E2372B] transition-colors font-mono"
                />
              </div>
            </div>

            <div>
              <div className="flex items-center justify-between mb-1.5">
                <label className="block text-xs font-mono text-zinc-400 uppercase tracking-wider">
                  Password
                </label>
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
              className="w-full mt-2 py-2.5 px-4 rounded-lg bg-white hover:bg-zinc-200 text-black font-mono text-xs font-medium uppercase tracking-wider transition-all duration-200 flex items-center justify-center gap-2 cursor-pointer shadow-lg"
            >
              <LogIn className="w-4 h-4" />
              <span>Sign In as Admin</span>
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
