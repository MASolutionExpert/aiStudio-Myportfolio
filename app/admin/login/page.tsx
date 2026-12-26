import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import Link from 'next/link';
import { Shield, ArrowLeft } from 'lucide-react';
import {
  ADMIN_SESSION_COOKIE,
  getAdminBootstrapState,
  requireAdmin,
} from '@/src/core/auth';
import { AdminLoginForm } from './_components/AdminLoginForm';

export const dynamic = 'force-dynamic';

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
  const cookieStore = await cookies();
  const existingToken = cookieStore.get(ADMIN_SESSION_COOKIE)?.value;
  if (existingToken && (await requireAdmin(existingToken))) {
    redirect('/admin');
  }

  const [params, bootstrapState] = await Promise.all([
    searchParams,
    getAdminBootstrapState(),
  ]);

  const errorMessage = params.error ? params.error.slice(0, 300) : null;
  const isFirstRunSetup = !bootstrapState.hasAdmin && !bootstrapState.envConfigured;

  return (
    <div className="min-h-screen bg-ink-950 text-bone-pure flex flex-col items-center justify-center p-4 selection:bg-cherry/35 relative overflow-hidden">
      <div
        className="absolute inset-0 pointer-events-none opacity-20"
        style={{
          backgroundImage:
            'linear-gradient(to right, color-mix(in srgb, var(--accent) 12%, transparent) 1px, transparent 1px), linear-gradient(to bottom, color-mix(in srgb, var(--accent) 12%, transparent) 1px, transparent 1px)',
          backgroundSize: '48px 48px',
        }}
      />

      <div className="w-full max-w-md z-10">
        <div className="mb-6 flex items-center justify-between">
          <Link
            href="/"
            className="inline-flex items-center gap-2 text-xs font-mono text-muted hover:text-bone-pure transition-colors"
          >
            <ArrowLeft className="w-3.5 h-3.5" />
            <span>RETURN TO PUBLIC PORTAL</span>
          </Link>
        </div>

        <div className="rounded-xl border border-line/10 bg-ink-900/90 p-8 shadow-2xl backdrop-blur-md relative">
          <div className="flex items-center gap-3 mb-6">
            <div className="w-10 h-10 rounded-lg bg-cherry/15 border border-cherry/40 flex items-center justify-center text-crimson-400">
              <Shield className="w-5 h-5" />
            </div>
            <div>
              <h1 className="text-lg font-semibold tracking-tight text-bone-pure">Portfolio Admin CMS</h1>
              <p className="text-xs text-zinc-400">
                {isFirstRunSetup
                  ? 'Initial Setup — Create First Administrator Account'
                  : 'Authenticated Content & Media Console'}
              </p>
            </div>
          </div>

          <AdminLoginForm isFirstRunSetup={isFirstRunSetup} initialError={errorMessage} />
        </div>
      </div>
    </div>
  );
}
