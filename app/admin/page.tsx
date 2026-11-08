import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import {
  requireClientAdmin,
  APP_SESSION_COOKIE,
} from '@/src/core/auth';
import { db } from '@/src/lib/db';
import {
  logoutAdminAction,
  updateConsultationStatusAction,
  updateProjectStatusAction,
} from './actions';
import {
  FolderKanban,
  Inbox,
  LogOut,
  ExternalLink,
  Clock,
  Mail,
  Building,
  CheckCircle,
} from 'lucide-react';
import Link from 'next/link';

export const metadata = {
  title: 'Client Admin Dashboard | CMS Portal',
  description: 'Manage projects, content, and consultation requests.',
};

export default async function AdminDashboardPage() {
  const cookieStore = await cookies();
  const token = cookieStore.get(APP_SESSION_COOKIE)?.value;
  const admin = await requireClientAdmin(token);

  if (!admin) {
    redirect('/admin/login');
  }

  // Fetch CMS data
  let projects: Array<{ id: string; slug: string; title: string; tagline: string; role: string; status: 'DRAFT' | 'PUBLISHED' | 'ARCHIVED'; featured: boolean }> = [];
  let requests: Array<{ id: string; code: string; name: string; email: string; company: string | null; budget: string; projectType: string; message: string; status: 'NEW' | 'READ' | 'REPLIED' | 'CLOSED'; createdAt: Date }> = [];
  let mediaCount = 0;

  try {
    const [pList, rList, mCount] = await Promise.all([
      db.project.findMany({
        orderBy: { order: 'asc' },
        select: { id: true, slug: true, title: true, tagline: true, role: true, status: true, featured: true },
      }),
      db.consultationRequest.findMany({
        orderBy: { createdAt: 'desc' },
        take: 20,
        select: { id: true, code: true, name: true, email: true, company: true, budget: true, projectType: true, message: true, status: true, createdAt: true },
      }),
      db.mediaAsset.count(),
    ]);
    projects = pList;
    requests = rList;
    mediaCount = mCount;
  } catch {
    // Graceful offline fallback
  }

  const publishedCount = projects.filter((p) => p.status === 'PUBLISHED').length;
  const newRequestsCount = requests.filter((r) => r.status === 'NEW').length;

  return (
    <div className="min-h-screen bg-[#050505] text-[#FAFAFA] p-6 lg:p-12 relative">
      <div className="max-w-7xl mx-auto space-y-8 relative z-10">
        {/* Header Bar */}
        <header className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-6 border-b border-white/10">
          <div>
            <div className="flex items-center gap-2">
              <h1 className="text-xl font-bold tracking-tight text-white">Client Business Administration</h1>
              <span className="text-[10px] font-mono px-2 py-0.5 rounded border border-white/20 bg-white/5 text-zinc-300">
                CMS CONSOLE
              </span>
            </div>
            <p className="text-xs text-zinc-400">
              Authenticated Admin: <span className="font-mono text-zinc-200">{admin.email}</span>
            </p>
          </div>

          <div className="flex items-center gap-3">
            <Link
              href="/"
              target="_blank"
              className="inline-flex items-center gap-2 px-3 py-1.5 rounded-lg border border-white/10 hover:border-white/20 bg-white/5 text-xs font-mono text-zinc-300 hover:text-white transition-colors"
            >
              <ExternalLink className="w-3.5 h-3.5 text-zinc-400" />
              <span>Live Public Site</span>
            </Link>

            <form action={logoutAdminAction}>
              <button
                type="submit"
                className="inline-flex items-center gap-2 px-3 py-1.5 rounded-lg border border-red-500/20 bg-red-500/10 hover:bg-red-500/20 text-xs font-mono text-red-400 transition-colors cursor-pointer"
              >
                <LogOut className="w-3.5 h-3.5" />
                <span>Log Out</span>
              </button>
            </form>
          </div>
        </header>

        {/* Overview Stats */}
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>ACTIVE INQUIRIES</span>
              <Inbox className="w-4 h-4 text-[#E2372B]" />
            </div>
            <div className="text-2xl font-bold text-white">{newRequestsCount}</div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">
              {requests.length} total consultation leads
            </p>
          </div>

          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>PUBLISHED PROJECTS</span>
              <FolderKanban className="w-4 h-4 text-emerald-400" />
            </div>
            <div className="text-2xl font-bold text-white">
              {publishedCount} / {projects.length}
            </div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">Live in showcase grid</p>
          </div>

          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>MEDIA ASSETS</span>
              <Building className="w-4 h-4 text-zinc-400" />
            </div>
            <div className="text-2xl font-bold text-white">{mediaCount}</div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">Magic-byte verified uploads</p>
          </div>

          <div className="rounded-xl border border-white/10 bg-[#0A0A0A] p-5">
            <div className="flex items-center justify-between text-xs font-mono text-zinc-400 mb-2">
              <span>SECURITY</span>
              <CheckCircle className="w-4 h-4 text-emerald-400" />
            </div>
            <div className="text-sm font-semibold text-white">Encrypted Session</div>
            <p className="text-[11px] font-mono text-zinc-500 mt-1">Argon2id & CSRF Protected</p>
          </div>
        </div>

        {/* Consultation Requests Inbox */}
        <section className="rounded-xl border border-white/10 bg-[#0A0A0A] p-6 space-y-6">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2">
              <Inbox className="w-4 h-4 text-[#E2372B]" />
              <h2 className="text-sm font-semibold tracking-wide uppercase font-mono text-zinc-200">
                Consultation Requests & Inquiries
              </h2>
            </div>
            <span className="text-xs font-mono text-zinc-500">{requests.length} received</span>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-white/10 text-zinc-500 font-mono">
                  <th className="pb-2">CODE</th>
                  <th className="pb-2">CLIENT</th>
                  <th className="pb-2">TYPE & BUDGET</th>
                  <th className="pb-2">MESSAGE</th>
                  <th className="pb-2">STATUS</th>
                  <th className="pb-2">ACTION</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5 font-mono">
                {requests.map((req) => (
                  <tr key={req.id} className="text-zinc-300">
                    <td className="py-3 font-semibold text-[#E2372B]">{req.code}</td>
                    <td className="py-3">
                      <div className="text-white font-medium">{req.name}</div>
                      <div className="text-[11px] text-zinc-500 flex items-center gap-1">
                        <Mail className="w-3 h-3" />
                        {req.email}
                      </div>
                    </td>
                    <td className="py-3">
                      <div>{req.projectType}</div>
                      <div className="text-[11px] text-zinc-500">{req.budget}</div>
                    </td>
                    <td className="py-3 max-w-xs truncate text-zinc-400" title={req.message}>
                      {req.message}
                    </td>
                    <td className="py-3">
                      <span
                        className={`px-2 py-0.5 rounded text-[10px] font-medium ${
                          req.status === 'NEW'
                            ? 'bg-[#E2372B]/20 text-[#E2372B] border border-[#E2372B]/30'
                            : req.status === 'REPLIED'
                            ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30'
                            : 'bg-white/5 text-zinc-400 border border-white/10'
                        }`}
                      >
                        {req.status}
                      </span>
                    </td>
                    <td className="py-3">
                      <form action={updateConsultationStatusAction} className="inline-flex items-center gap-1">
                        <input type="hidden" name="id" value={req.id} />
                        <select
                          name="status"
                          defaultValue={req.status}
                          className="bg-[#111111] border border-white/10 rounded px-1.5 py-1 text-[11px] text-zinc-300 focus:outline-none focus:border-[#E2372B]"
                        >
                          <option value="NEW">NEW</option>
                          <option value="READ">READ</option>
                          <option value="REPLIED">REPLIED</option>
                          <option value="CLOSED">CLOSED</option>
                        </select>
                        <button
                          type="submit"
                          className="px-2 py-1 rounded bg-white/10 hover:bg-white/15 text-[10px] text-white"
                        >
                          Save
                        </button>
                      </form>
                    </td>
                  </tr>
                ))}
                {requests.length === 0 && (
                  <tr>
                    <td colSpan={6} className="py-8 text-center text-zinc-500">
                      No consultation requests logged yet. Submissions from /contact will appear here.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>

        {/* Projects Manager */}
        <section className="rounded-xl border border-white/10 bg-[#0A0A0A] p-6 space-y-6">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2">
              <FolderKanban className="w-4 h-4 text-[#E2372B]" />
              <h2 className="text-sm font-semibold tracking-wide uppercase font-mono text-zinc-200">
                Portfolio Projects & Case Studies
              </h2>
            </div>
            <span className="text-xs font-mono text-zinc-500">{projects.length} case studies</span>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-white/10 text-zinc-500 font-mono">
                  <th className="pb-2">TITLE</th>
                  <th className="pb-2">SLUG</th>
                  <th className="pb-2">ROLE</th>
                  <th className="pb-2">STATUS</th>
                  <th className="pb-2">TOGGLE STATUS</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5 font-mono">
                {projects.map((proj) => (
                  <tr key={proj.id} className="text-zinc-300">
                    <td className="py-3 font-medium text-white">{proj.title}</td>
                    <td className="py-3 text-zinc-400">/{proj.slug}</td>
                    <td className="py-3 text-zinc-500">{proj.role}</td>
                    <td className="py-3">
                      <span
                        className={`px-2 py-0.5 rounded text-[10px] font-medium ${
                          proj.status === 'PUBLISHED'
                            ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30'
                            : 'bg-zinc-800 text-zinc-400'
                        }`}
                      >
                        {proj.status}
                      </span>
                    </td>
                    <td className="py-3">
                      <form action={updateProjectStatusAction} className="inline-flex items-center gap-1">
                        <input type="hidden" name="id" value={proj.id} />
                        <select
                          name="status"
                          defaultValue={proj.status}
                          className="bg-[#111111] border border-white/10 rounded px-1.5 py-1 text-[11px] text-zinc-300 focus:outline-none focus:border-[#E2372B]"
                        >
                          <option value="PUBLISHED">PUBLISHED</option>
                          <option value="DRAFT">DRAFT</option>
                          <option value="ARCHIVED">ARCHIVED</option>
                        </select>
                        <button
                          type="submit"
                          className="px-2 py-1 rounded bg-white/10 hover:bg-white/15 text-[10px] text-white"
                        >
                          Update
                        </button>
                      </form>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </div>
  );
}
