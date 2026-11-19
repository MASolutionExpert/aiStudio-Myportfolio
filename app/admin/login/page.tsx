import { loginAdminAction } from '../actions';
import Link from 'next/link';
import { Shield, KeyRound, User, ArrowLeft, LogIn, AlertTriangle } from 'lucide-react';

export const metadata = {
  title: 'Admin Login | Portfolio CMS',
  description: 'Secure administrator sign-in portal for content, media, and portfolio management.',
  robots: { index: false, follow: false },
};

export default async function AdminLoginPage({
  searchParams,
}: {
  searchParams: Promise<{ error?: string }>;
}) {
  const params = await searchParams;
  const errorMessage = params.error ? decodeURIComponent(params.error) : null;

  return (
    <div className="min-h-screen bg-[#050505] text-[#FAFAFA] flex flex-col items-center justify-center p-4 selection:bg-[#B3264A]/35 relative overflow-hidden">
      <div
        className="absolute inset-0 pointer-events-none opacity-20"
        style={{
          backgroundImage:
            'linear-gradient(to right, rgba(179,38,74,0.12) 1px, transparent 1px), linear-gradient(to bottom, rgba(179,38,74,0.12) 1px, transparent 1px)',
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
            <div className="w-10 h-10 rounded-lg bg-[#B3264A]/15 border border-[#B3264A]/40 flex items-center justify-center text-[#D85A78]">
              <Shield className="w-5 h-5" />
            </div>
            <div>
              <h1 className="text-lg font-semibold tracking-tight text-white">Portfolio Admin CMS</h1>
              <p className="text-xs text-zinc-400">Authenticated Content &amp; Media Console</p>
            </div>
          </div>

          {errorMessage && (
            <div
              role="alert"
              className="mb-5 flex items-start gap-2.5 rounded-lg border border-[#B3264A]/50 bg-[#290913]/80 p-3 text-xs text-[#F8E9ED]"
            >
              <AlertTriangle className="w-4 h-4 text-[#D85A78] shrink-0 mt-0.5" />
              <span>{errorMessage}</span>
            </div>
          )}

          <form action={loginAdminAction} className="space-y-4">
            <div>
              <label
                htmlFor="admin-identifier"
                className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
              >
                Username or Email
              </label>
              <div className="relative">
                <User className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  id="admin-identifier"
                  name="identifier"
                  type="text"
                  autoComplete="username"
                  required
                  placeholder="admin"
                  className="w-full bg-[#111111] border border-white/10 rounded-lg pl-9 pr-3 py-2 text-sm text-white placeholder-zinc-600 focus:outline-none focus:border-[#B3264A] transition-colors font-mono"
                />
              </div>
            </div>

            <div>
              <label
                htmlFor="admin-password"
                className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
              >
                Password
              </label>
              <div className="relative">
                <KeyRound className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  id="admin-password"
                  name="password"
                  type="password"
                  autoComplete="current-password"
                  required
                  placeholder="••••••••••••••••"
                  className="w-full bg-[#111111] border border-white/10 rounded-lg pl-9 pr-3 py-2 text-sm text-white placeholder-zinc-600 focus:outline-none focus:border-[#B3264A] transition-colors font-mono"
                />
              </div>
            </div>

            <button
              type="submit"
              className="w-full mt-2 py-2.5 px-4 rounded-lg bg-[#B3264A] hover:bg-[#8F1D3A] text-white font-mono text-xs font-medium uppercase tracking-wider transition-all duration-200 flex items-center justify-center gap-2 cursor-pointer shadow-[0_0_25px_rgba(179,38,74,0.3)]"
            >
              <LogIn className="w-4 h-4" />
              <span>Sign In to CMS</span>
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
