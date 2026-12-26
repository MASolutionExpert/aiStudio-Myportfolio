'use client';

import React, { useState, useTransition } from 'react';
import Link from 'next/link';
import {
  LayoutDashboard,
  Sliders,
  FolderKanban,
  FileText,
  Compass,
  Image as ImageIcon,
  Inbox,
  Shield,
  LogOut,
  ExternalLink,
  RefreshCw,
  Plus,
  Trash2,
  Save,
  Upload,
  Copy,
  Check,
  Search,
  Film,
  File as FileIcon,
  AlertCircle,
  CheckCircle2,
  Layers,
  ArrowUp,
  ArrowDown,
  Phone,
  Quote,
} from 'lucide-react';
import { ACCENT_THEMES } from '@/src/modules/settings/themes';
import { TestimonialsPanel, type TestimonialRow } from './TestimonialsPanel';
import {
  logoutEverywhereAction,
  changeAdminCredentialsAction,
  updateSiteSettingsAction,
  updateThemeAccentAction,
  upsertProjectAction,
  deleteProjectAction,
  upsertStackItemAction,
  deleteStackItemAction,
  upsertPageAction,
  deletePageAction,
  upsertNavigationItemAction,
  deleteNavigationItemAction,
  updateConsultationStatusAction,
  flushPublicCacheAction,
} from '../actions';
import type { SiteSettingsDTO, HomepageSectionConfig } from '@/src/modules/settings/types';
import {
  SOCIAL_CHANNEL_OPTIONS,
  inferSocialIconKey,
  type SocialChannelType,
} from '@/src/modules/settings/social-channel-options';
import { SocialChannelIcon } from '@/src/shared/components/shell/SocialChannelIcon';
import type { StackCategory } from '@/src/modules/content/types';
import { STACK_ICON_OPTIONS } from '@/src/modules/content/stack-icons';
import { TechLogo } from '@/src/modules/content/components/TechLogo';

const CONTACT_DETAILS = [
  ['email', 'Email'],
  ['phone', 'Phone / Telegram'],
  ['location', 'Location'],
  ['timezone', 'Time zone (e.g. Asia/Tehran)'],
  ['availabilityLabel', 'Availability label'],
] as const;

const CONTACT_TEXTS = [
  ['heading', 'Page heading'],
  ['headingAccent', 'Heading — highlighted words'],
  ['intro', 'Introduction (EN)'],
  ['introFa', 'Introduction (FA)'],
  ['availabilityNote', 'Note under availability'],
  ['promiseTitle', 'Commitment box title'],
  ['promise', 'Commitment text (EN)'],
  ['promiseFa', 'Commitment text (FA)'],
] as const;

const FOOTER_FIELDS = [
  ['sectionLabel', 'Section label'],
  ['headingStart', 'Heading — start'],
  ['headingAccent', 'Heading — highlighted words'],
  ['headingEnd', 'Heading — end'],
  ['ctaLabel', 'Button text'],
  ['ctaHref', 'Button link'],
  ['locationTitle', 'Location column title'],
  ['locationLabel', 'City label next to clock'],
  ['channelsTitle', 'Channels column title'],
  ['copyright', 'Copyright line'],
] as const;

export interface AdminProjectRow {
  id: string;
  slug: string;
  title: string;
  category: string;
  tagline: string;
  summary: string;
  summaryFa: string;
  role: string;
  year: number;
  coverKey: string;
  videoKey: string;
  repoUrl: string;
  liveUrl: string;
  tagsCsv: string;
  stackCsv: string;
  bulletsText: string;
  featured: boolean;
  order: number;
  status: 'DRAFT' | 'PUBLISHED' | 'ARCHIVED';
}

export interface AdminPageRow {
  id: string;
  slug: string;
  title: string;
  subtitle: string;
  excerpt: string;
  content: string;
  contentFa: string;
  featuredImageKey: string;
  seoTitle: string;
  seoDescription: string;
  status: 'DRAFT' | 'PUBLISHED';
  visible: boolean;
  order: number;
  updatedAt: string;
}

export interface AdminNavRow {
  id: string;
  location: 'HEADER' | 'FOOTER';
  label: string;
  href: string;
  order: number;
  visible: boolean;
  isExternal: boolean;
}

export interface AdminConsultationRow {
  id: string;
  code: string;
  name: string;
  email: string;
  company: string | null;
  budget: string;
  projectType: string;
  message: string;
  status: 'NEW' | 'READ' | 'REPLIED' | 'CLOSED';
  note: string | null;
  createdAt: string;
}

export interface AdminMediaRow {
  id: string;
  key: string;
  category: string;
  originalName: string;
  mime: string;
  sizeBytes: number;
  alt: string | null;
  url: string;
  isOrphan: boolean;
  createdAt: string;
}

export interface AdminAuditRow {
  id: string;
  actorLabel: string;
  action: string;
  entity: string;
  entityId: string | null;
  createdAt: string;
}

export interface AdminStackRow {
  id: string;
  name: string;
  category: StackCategory;
  iconKey: string;
  proficiency: number | null;
  order: number;
  visible: boolean;
}

export interface AdminWorkspaceProps {
  admin: {
    adminId: string;
    username: string;
    email: string;
    name: string;
  };
  settings: SiteSettingsDTO;
  projects: AdminProjectRow[];
  stackItems: AdminStackRow[];
  testimonials: TestimonialRow[];
  pages: AdminPageRow[];
  navItems: AdminNavRow[];
  consultations: AdminConsultationRow[];
  initialMedia: AdminMediaRow[];
  auditEvents: AdminAuditRow[];
  systemHealth: {
    dbOk: boolean;
    journalMode: string;
    cacheBackend: string;
  };
}

type TabKey =
  | 'overview'
  | 'settings'
  | 'contact'
  | 'testimonials'
  | 'projects'
  | 'stack'
  | 'pages'
  | 'navigation'
  | 'media'
  | 'inquiries'
  | 'security';

function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

export function AdminWorkspace(props: AdminWorkspaceProps) {
  const [activeTab, setActiveTab] = useState<TabKey>('overview');
  const [isPending, startTransition] = useTransition();
  const [toast, setToast] = useState<{ type: 'ok' | 'err'; text: string } | null>(null);

  const [accent, setAccent] = useState<string>(props.settings.themeAccent);

  const changeAccent = (next: string) => {
    const previous = accent;
    setAccent(next);
    document.documentElement.dataset.accent = next;
    startTransition(async () => {
      const res = await updateThemeAccentAction(next);
      if (!res.ok) {
        setAccent(previous);
        document.documentElement.dataset.accent = previous;
      }
      setToast(res.ok ? { type: 'ok', text: res.message ?? 'Saved.' } : { type: 'err', text: res.error ?? 'Save failed.' });
    });
  };

  // Settings Form State
  const [settingsForm, setSettingsForm] = useState({
    siteTitle: props.settings.siteTitle,
    ownerName: props.settings.ownerName,
    ownerTitle: props.settings.ownerTitle,
    heroLabel: props.settings.heroLabel,
    headlineStrong: props.settings.headlineStrong,
    headlineLight: props.settings.headlineLight,
    heroSub: props.settings.heroSub,
    heroSubFa: props.settings.heroSubFa || '',
    heroCtaLabel: props.settings.heroCtaLabel || 'Book Consultation',
    heroCtaHref: props.settings.heroCtaHref || '/contact',
    heroPortraitKey: props.settings.heroPortraitKey || '',
    experienceImageKey: props.settings.experienceImageKey || '',
    available: props.settings.available,
    availabilityLabel: props.settings.availabilityLabel,
    email: props.settings.email,
    phone: props.settings.phone || '',
    location: props.settings.location,
    timezone: props.settings.timezone,
    resumeFileKey: props.settings.resumeFileKey || '',
    videoUrl: props.settings.videoUrl || '',
    videoPosterKey: props.settings.videoPosterKey || '',
    seoTitle: props.settings.seoTitle,
    seoDescription: props.settings.seoDescription,
    footerNote: props.settings.footerNote,
    footer: props.settings.footer,
    contactPage: props.settings.contactPage,
  });

  const [sectionConfig, setSectionConfig] = useState<HomepageSectionConfig[]>(
    props.settings.sectionConfig
  );

  const [socials, setSocials] = useState<
    Array<{ label: string; href: string; iconKey: SocialChannelType }>
  >(() =>
    (props.settings.socials || []).map((s) => ({
      label: s.label,
      href: s.href,
      iconKey:
        SOCIAL_CHANNEL_OPTIONS.some((o) => o.key === s.iconKey)
          ? (s.iconKey as SocialChannelType)
          : inferSocialIconKey(s.label, s.href),
    }))
  );

  // Project Editor State
  const emptyProject: AdminProjectRow = {
    id: '',
    slug: '',
    title: '',
    category: 'ARCHITECTURE',
    tagline: '',
    summary: '',
    summaryFa: '',
    role: 'Principal Architect',
    year: new Date().getFullYear(),
    coverKey: '/assets/placeholders/fintech-ledger-api.svg',
    videoKey: '',
    repoUrl: '',
    liveUrl: '',
    tagsCsv: '',
    stackCsv: '',
    bulletsText: '',
    featured: true,
    order: props.projects.length + 1,
    status: 'PUBLISHED',
  };
  const [editingProject, setEditingProject] = useState<AdminProjectRow | null>(null);

  // Page Editor State
  const emptyPage: AdminPageRow = {
    id: '',
    slug: '',
    title: '',
    subtitle: '',
    excerpt: '',
    content: '',
    contentFa: '',
    featuredImageKey: '',
    seoTitle: '',
    seoDescription: '',
    status: 'PUBLISHED',
    visible: true,
    order: props.pages.length + 1,
    updatedAt: '',
  };
  const [editingPage, setEditingPage] = useState<AdminPageRow | null>(null);

  // Navigation Form State
  const [navForm, setNavForm] = useState<{
    id?: string;
    location: 'HEADER' | 'FOOTER';
    label: string;
    href: string;
    order: number;
    visible: boolean;
    isExternal: boolean;
  }>({
    location: 'HEADER',
    label: '',
    href: '/',
    order: props.navItems.length + 1,
    visible: true,
    isExternal: false,
  });

  // Tech Stack Form State
  const [stackForm, setStackForm] = useState<{
    id?: string;
    name: string;
    category: StackCategory;
    iconKey: string;
    order: number;
    visible: boolean;
  }>({
    name: '',
    category: 'BACKEND',
    iconKey: 'typescript',
    order: props.stackItems.length + 1,
    visible: true,
  });

  // Media Library State
  const [mediaItems, setMediaItems] = useState<AdminMediaRow[]>(props.initialMedia);
  const [mediaCategory, setMediaCategory] = useState<string>('ALL');
  const [mediaSearch, setMediaSearch] = useState<string>('');
  const [uploading, setUploading] = useState(false);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  // Security Form State
  const [credForm, setCredForm] = useState({
    currentPassword: '',
    newUsername: props.admin.username,
    newEmail: props.admin.email,
    newName: props.admin.name,
    newPassword: '',
  });

  const notify = (res: { ok: boolean; message?: string; error?: string }) => {
    setToast({
      type: res.ok ? 'ok' : 'err',
      text: res.ok ? res.message || 'Saved successfully.' : res.error || 'Operation failed.',
    });
  };

  async function refreshMedia(cat = mediaCategory, q = mediaSearch) {
    const qs = new URLSearchParams();
    if (cat && cat !== 'ALL') qs.set('category', cat);
    if (q.trim()) qs.set('q', q.trim());
    const resp = await fetch(`/api/admin/media?${qs.toString()}`, { cache: 'no-store' });
    if (resp.ok) {
      const json = (await resp.json()) as { assets: AdminMediaRow[] };
      setMediaItems(json.assets);
    }
  }

  async function handleFileUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploading(true);
    setToast(null);
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('alt', file.name.replace(/\.[^.]+$/, ''));
      const resp = await fetch('/api/admin/media', { method: 'POST', body: fd });
      const data = (await resp.json()) as { error?: string };
      if (!resp.ok) {
        setToast({ type: 'err', text: data.error || 'Upload rejected by security validator.' });
      } else {
        setToast({ type: 'ok', text: `Uploaded "${file.name}" securely.` });
        await refreshMedia();
      }
    } catch {
      setToast({ type: 'err', text: 'Network error while uploading media.' });
    } finally {
      setUploading(false);
      e.target.value = '';
    }
  }

  async function handleExperienceImage(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    setUploading(true);
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('alt', 'Experience card image');
      const resp = await fetch('/api/admin/media', { method: 'POST', body: fd });
      const data = (await resp.json()) as { asset?: { url: string }; error?: string };
      if (!resp.ok || !data.asset) {
        setToast({ type: 'err', text: data.error || 'Upload rejected by security validator.' });
        return;
      }
      const url = data.asset.url;
      setSettingsForm((form) => ({ ...form, experienceImageKey: url }));
      setToast({ type: 'ok', text: 'Image uploaded. Save the settings to publish it.' });
      await refreshMedia();
    } catch {
      setToast({ type: 'err', text: 'Network error while uploading media.' });
    } finally {
      setUploading(false);
    }
  }

  async function handleDeleteMedia(id: string) {
    const resp = await fetch(`/api/admin/media?id=${encodeURIComponent(id)}`, {
      method: 'DELETE',
    });
    if (resp.ok) {
      setToast({ type: 'ok', text: 'Media asset deleted from storage.' });
      await refreshMedia();
    } else {
      setToast({ type: 'err', text: 'Failed to delete media asset.' });
    }
  }

  const copyMediaUrl = async (url: string) => {
    try {
      await navigator.clipboard.writeText(url);
      setCopiedKey(url);
      setTimeout(() => setCopiedKey(null), 1800);
    } catch {
      // Ignore clipboard failures in restricted iframes
    }
  };

  const tabs: Array<{ key: TabKey; label: string; icon: React.ReactNode; badge?: number }> = [
    { key: 'overview', label: 'Overview', icon: <LayoutDashboard className="w-4 h-4" /> },
    { key: 'settings', label: 'Homepage & Settings', icon: <Sliders className="w-4 h-4" /> },
    { key: 'contact', label: 'Contact', icon: <Phone className="w-4 h-4" /> },
    { key: 'testimonials', label: 'Testimonials', icon: <Quote className="w-4 h-4" />, badge: props.testimonials.length },
    { key: 'projects', label: 'Projects', icon: <FolderKanban className="w-4 h-4" />, badge: props.projects.length },
    { key: 'stack', label: 'Tech Stack', icon: <Layers className="w-4 h-4" />, badge: props.stackItems.length },
    { key: 'pages', label: 'Pages', icon: <FileText className="w-4 h-4" />, badge: props.pages.length },
    { key: 'navigation', label: 'Navigation', icon: <Compass className="w-4 h-4" />, badge: props.navItems.length },
    { key: 'media', label: 'Media Library', icon: <ImageIcon className="w-4 h-4" />, badge: mediaItems.length },
    {
      key: 'inquiries',
      label: 'Inquiries',
      icon: <Inbox className="w-4 h-4" />,
      badge: props.consultations.filter((c) => c.status === 'NEW').length,
    },
    { key: 'security', label: 'Security & Audit', icon: <Shield className="w-4 h-4" /> },
  ];

  const saveSettings = (e: React.FormEvent) => {
    e.preventDefault();
    startTransition(async () => {
      notify(
        await updateSiteSettingsAction({
          ...settingsForm,
          socialsJson: JSON.stringify(socials),
          sectionConfigJson: JSON.stringify(sectionConfig),
        })
      );
    });
  };

  const inputClass =
    'w-full rounded-lg border border-line/10 bg-ink-850 px-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:border-cherry focus:outline-none transition-colors';
  const labelClass = 'block font-mono text-[11px] uppercase tracking-wider text-zinc-400 mb-1.5';

  return (
    <div className="min-h-screen bg-ink-950 text-bone-pure flex flex-col">
      {/* Top Bar */}
      <header className="sticky top-0 z-30 border-b border-line/10 bg-ink-900/90 backdrop-blur-md">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-4">
          <div className="flex items-center gap-3 min-w-0">
            <div className="shrink-0 w-8 h-8 rounded-lg bg-cherry/20 border border-cherry/50 flex items-center justify-center text-crimson-400">
              <Shield className="w-4 h-4" />
            </div>
            <div className="min-w-0">
              <div className="flex items-center gap-2">
                <span className="whitespace-nowrap text-sm font-semibold tracking-tight text-bone-pure">Portfolio CMS</span>
                <span className="font-mono text-[10px] uppercase tracking-wider px-2 py-0.5 rounded bg-cherry/20 border border-cherry/40 text-crimson-300">
                  ADMIN
                </span>
              </div>
              <p className="truncate text-[11px] font-mono text-zinc-500">
                {props.admin.username} · {props.admin.email}
              </p>
            </div>
          </div>

          <div className="flex shrink-0 items-center gap-2.5">
            <button
              type="button"
              disabled={isPending}
              onClick={() =>
                startTransition(async () => {
                  notify(await flushPublicCacheAction());
                })
              }
              className="hidden sm:inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-line/10 bg-line/5 hover:border-cherry/60 text-xs font-mono text-zinc-300 transition-colors cursor-pointer"
            >
              <RefreshCw className={`w-3.5 h-3.5 ${isPending ? 'animate-spin' : ''}`} />
              <span>Flush Cache</span>
            </button>

            <Link
              href="/"
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-line/10 hover:border-line/25 text-xs font-mono text-zinc-300 transition-colors"
            >
              <span className="sr-only sm:not-sr-only">Public Site</span>
              <ExternalLink className="w-4 h-4 sm:w-3 sm:h-3" />
            </Link>

            <button
              type="button"
              onClick={async () => {
                try {
                  await fetch('/api/admin/auth/logout', { method: 'POST' });
                } finally {
                  window.location.assign('/admin/login');
                }
              }}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-cherry/20 hover:bg-cherry/35 border border-cherry/40 text-xs font-mono text-crimson-300 transition-colors cursor-pointer"
            >
              <LogOut className="w-3.5 h-3.5" />
              <span className="sr-only sm:not-sr-only">Sign Out</span>
            </button>
          </div>
        </div>
      </header>

      {/* Main Grid */}
      <div className="max-w-7xl w-full mx-auto px-4 sm:px-6 py-6 flex-1 grid grid-cols-1 lg:grid-cols-12 gap-6">
        {/* Sidebar Nav */}
        <aside className="lg:col-span-3">
          <nav className="rounded-xl border border-line/10 bg-ink-900 p-2 flex lg:flex-col gap-1 overflow-x-auto">
            {tabs.map((tab) => {
              const active = activeTab === tab.key;
              return (
                <button
                  key={tab.key}
                  type="button"
                  onClick={() => {
                    setActiveTab(tab.key);
                    setToast(null);
                  }}
                  className={`flex items-center justify-between gap-2.5 px-3 py-2.5 rounded-lg text-xs font-mono whitespace-nowrap transition-all cursor-pointer ${
                    active
                      ? 'bg-cherry/20 border border-cherry/50 text-bone-pure'
                      : 'border border-transparent text-zinc-400 hover:text-bone-pure hover:bg-line/5'
                  }`}
                >
                  <span className="flex items-center gap-2.5">
                    <span className={active ? 'text-crimson-400' : 'text-zinc-500'}>{tab.icon}</span>
                    <span>{tab.label}</span>
                  </span>
                  {typeof tab.badge === 'number' && tab.badge > 0 && (
                    <span className="px-1.5 py-0.5 rounded bg-line/10 text-[10px] text-zinc-200">
                      {tab.badge}
                    </span>
                  )}
                </button>
              );
            })}
          </nav>
        </aside>

        {/* Workspace Content */}
        <main className="lg:col-span-9 space-y-6">
          {toast && (
            <div
              role="status"
              className={`flex items-center gap-2.5 rounded-xl border p-3.5 text-xs font-mono ${
                toast.type === 'ok'
                  ? 'border-emerald-500/40 bg-emerald-950/30 text-emerald-200'
                  : 'border-cherry/50 bg-crimson-950/80 text-crimson-300'
              }`}
            >
              {toast.type === 'ok' ? (
                <CheckCircle2 className="w-4 h-4 text-emerald-400 shrink-0" />
              ) : (
                <AlertCircle className="w-4 h-4 text-crimson-400 shrink-0" />
              )}
              <span>{toast.text}</span>
            </div>
          )}

          {/* TAB 1: OVERVIEW */}
          {activeTab === 'overview' && (
            <div className="space-y-6">
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
                <div className="rounded-xl border border-line/10 bg-ink-900 p-4">
                  <div className="text-[11px] font-mono uppercase text-zinc-400">Projects</div>
                  <div className="text-2xl font-bold mt-1">{props.projects.length}</div>
                  <div className="text-[11px] font-mono text-crimson-400 mt-1">
                    {props.projects.filter((p) => p.status === 'PUBLISHED').length} Published
                  </div>
                </div>
                <div className="rounded-xl border border-line/10 bg-ink-900 p-4">
                  <div className="text-[11px] font-mono uppercase text-zinc-400">CMS Pages</div>
                  <div className="text-2xl font-bold mt-1">{props.pages.length}</div>
                  <div className="text-[11px] font-mono text-zinc-400 mt-1">
                    {props.pages.filter((p) => p.status === 'PUBLISHED').length} Live
                  </div>
                </div>
                <div className="rounded-xl border border-line/10 bg-ink-900 p-4">
                  <div className="text-[11px] font-mono uppercase text-zinc-400">Media Assets</div>
                  <div className="text-2xl font-bold mt-1">{mediaItems.length}</div>
                  <div className="text-[11px] font-mono text-zinc-400 mt-1">
                    {formatBytes(mediaItems.reduce((sum, m) => sum + m.sizeBytes, 0))}
                  </div>
                </div>
                <div className="rounded-xl border border-line/10 bg-ink-900 p-4">
                  <div className="text-[11px] font-mono uppercase text-zinc-400">Inquiries</div>
                  <div className="text-2xl font-bold mt-1">{props.consultations.length}</div>
                  <div className="text-[11px] font-mono text-crimson-400 mt-1">
                    {props.consultations.filter((c) => c.status === 'NEW').length} Unread
                  </div>
                </div>
              </div>

              <div className="rounded-xl border border-line/10 bg-ink-900 p-5">
                <h2 className="text-sm font-semibold mb-4">Runtime Infrastructure</h2>
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 font-mono text-xs">
                  <div className="rounded-lg border border-line/10 bg-ink-850 p-3">
                    <div className="text-zinc-500">DATABASE ENGINE</div>
                    <div className="text-bone-pure mt-1">
                      SQLite ({props.systemHealth.journalMode.toUpperCase()})
                    </div>
                  </div>
                  <div className="rounded-lg border border-line/10 bg-ink-850 p-3">
                    <div className="text-zinc-500">CACHE LAYER</div>
                    <div className="text-bone-pure mt-1">
                      In-memory cache
                    </div>
                  </div>
                  <div className="rounded-lg border border-line/10 bg-ink-850 p-3">
                    <label htmlFor="theme-accent" className="text-zinc-500">THEME ACCENT</label>
                    <div className="mt-1 flex items-center gap-2">
                      <span aria-hidden="true" className="inline-block h-3 w-3 shrink-0 rounded-full bg-cherry" />
                      <select
                        id="theme-accent"
                        value={accent}
                        disabled={isPending}
                        onChange={(e) => changeAccent(e.target.value)}
                        className="w-full cursor-pointer rounded-md border border-line/10 bg-ink-900 px-2 py-1 text-bone focus:border-cherry focus:outline-none"
                      >
                        {ACCENT_THEMES.map((theme) => (
                          <option key={theme.id} value={theme.id}>
                            {theme.label}
                          </option>
                        ))}
                      </select>
                    </div>
                    <div className="mt-2 flex gap-2">
                      {ACCENT_THEMES.map((theme) => (
                        <button
                          key={theme.id}
                          type="button"
                          title={theme.label}
                          aria-label={theme.label}
                          aria-pressed={accent === theme.id}
                          disabled={isPending}
                          onClick={() => changeAccent(theme.id)}
                          style={{ backgroundColor: theme.color }}
                          className={`h-5 w-5 cursor-pointer rounded-full transition-transform hover:scale-110 ${
                            accent === theme.id ? 'ring-2 ring-line ring-offset-2 ring-offset-ink-850' : ''
                          }`}
                        />
                      ))}
                    </div>
                  </div>
                </div>
              </div>
            </div>
          )}

          {activeTab === 'contact' && (
            <form onSubmit={saveSettings} className="space-y-6 rounded-xl border border-line/10 bg-ink-900 p-6">
              <div className="flex items-center justify-between gap-4 border-b border-line/10 pb-4">
                <div>
                  <h2 className="text-base font-semibold">Contact</h2>
                  <p className="text-xs text-zinc-400">Contact details and the /contact page. Empty fields are hidden.</p>
                </div>
                <button type="submit" disabled={isPending} className="inline-flex items-center gap-2 rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono font-medium text-white cursor-pointer">
                  <Save className="w-3.5 h-3.5" />
                  <span>{isPending ? 'Saving...' : 'Save'}</span>
                </button>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                {CONTACT_DETAILS.map(([key, label]) => (
                  <div key={key}>
                    <label className={labelClass} htmlFor={`contact-${key}`}>{label}</label>
                    <input
                      id={`contact-${key}`}
                      dir="auto"
                      className={inputClass}
                      value={settingsForm[key]}
                      onChange={(e) => setSettingsForm({ ...settingsForm, [key]: e.target.value })}
                    />
                  </div>
                ))}
              </div>
              <div className="space-y-4 border-t border-line/10 pt-4">
                {CONTACT_TEXTS.map(([key, label]) => (
                  <div key={key}>
                    <label className={labelClass} htmlFor={`contact-page-${key}`}>{label}</label>
                    <textarea
                      id={`contact-page-${key}`}
                      dir="auto"
                      rows={key.startsWith('intro') || key.startsWith('promise') && key !== 'promiseTitle' ? 3 : 1}
                      className={inputClass}
                      value={settingsForm.contactPage[key]}
                      onChange={(e) =>
                        setSettingsForm({
                          ...settingsForm,
                          contactPage: { ...settingsForm.contactPage, [key]: e.target.value },
                        })
                      }
                    />
                  </div>
                ))}
              </div>
            </form>
          )}

          {activeTab === 'testimonials' && (
            <TestimonialsPanel
              items={props.testimonials}
              inputClass={inputClass}
              labelClass={labelClass}
              notify={notify}
            />
          )}

          {/* TAB 2: HOMEPAGE & GLOBAL SETTINGS */}
          {activeTab === 'settings' && (
            <form
              onSubmit={saveSettings}
              className="space-y-6 rounded-xl border border-line/10 bg-ink-900 p-6"
            >
              <div className="flex items-center justify-between border-b border-line/10 pb-4">
                <div>
                  <h2 className="text-base font-semibold">Homepage &amp; Global Site Settings</h2>
                  <p className="text-xs text-zinc-400">
                    Controls hero copy, portrait, resume, video, SEO defaults, footer and section visibility.
                  </p>
                </div>
                <button
                  type="submit"
                  disabled={isPending}
                  className="inline-flex items-center gap-2 rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono font-medium text-white cursor-pointer"
                >
                  <Save className="w-3.5 h-3.5" />
                  <span>{isPending ? 'Saving...' : 'Save Settings'}</span>
                </button>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                  <label className={labelClass}>Site Title</label>
                  <input
                    className={inputClass}
                    value={settingsForm.siteTitle}
                    onChange={(e) => setSettingsForm({ ...settingsForm, siteTitle: e.target.value })}
                  />
                </div>
                <div>
                  <label className={labelClass}>Owner Name</label>
                  <input
                    className={inputClass}
                    value={settingsForm.ownerName}
                    onChange={(e) => setSettingsForm({ ...settingsForm, ownerName: e.target.value })}
                  />
                </div>
                <div>
                  <label className={labelClass}>Owner Title</label>
                  <input
                    className={inputClass}
                    value={settingsForm.ownerTitle}
                    onChange={(e) => setSettingsForm({ ...settingsForm, ownerTitle: e.target.value })}
                  />
                </div>
                <div>
                  <label className={labelClass}>Hero Kicker Label</label>
                  <input
                    className={inputClass}
                    value={settingsForm.heroLabel}
                    onChange={(e) => setSettingsForm({ ...settingsForm, heroLabel: e.target.value })}
                  />
                </div>
                <div>
                  <label className={labelClass}>Hero Headline (Strong)</label>
                  <input
                    className={inputClass}
                    value={settingsForm.headlineStrong}
                    onChange={(e) =>
                      setSettingsForm({ ...settingsForm, headlineStrong: e.target.value })
                    }
                  />
                </div>
                <div>
                  <label className={labelClass}>Hero Headline (Cherry Accent)</label>
                  <input
                    className={inputClass}
                    value={settingsForm.headlineLight}
                    onChange={(e) =>
                      setSettingsForm({ ...settingsForm, headlineLight: e.target.value })
                    }
                  />
                </div>
              </div>

              <div>
                <label className={labelClass}>Hero Subheadline (EN)</label>
                <textarea
                  rows={3}
                  className={inputClass}
                  value={settingsForm.heroSub}
                  onChange={(e) => setSettingsForm({ ...settingsForm, heroSub: e.target.value })}
                />
              </div>

              <div>
                <label className={labelClass}>Hero Companion Note (FA)</label>
                <textarea
                  rows={2}
                  dir="rtl"
                  className={inputClass}
                  value={settingsForm.heroSubFa}
                  onChange={(e) => setSettingsForm({ ...settingsForm, heroSubFa: e.target.value })}
                />
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                  <label className={labelClass}>Portrait Image Key / URL</label>
                  <input
                    className={inputClass}
                    value={settingsForm.heroPortraitKey}
                    onChange={(e) =>
                      setSettingsForm({ ...settingsForm, heroPortraitKey: e.target.value })
                    }
                  />
                </div>
                <div>
                  <label className={labelClass} htmlFor="experience-image">
                    Experience Card Image
                  </label>
                  <div className="flex items-center gap-3">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={settingsForm.experienceImageKey || '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg'}
                      alt=""
                      className="h-11 w-11 shrink-0 rounded-lg border border-line/10 object-cover"
                    />
                    <input
                      id="experience-image"
                      className={inputClass}
                      value={settingsForm.experienceImageKey}
                      onChange={(e) =>
                        setSettingsForm({ ...settingsForm, experienceImageKey: e.target.value })
                      }
                    />
                    <label className="shrink-0 cursor-pointer rounded-lg border border-line/10 px-3 py-2 text-xs font-mono hover:border-crimson-500">
                      {uploading ? '...' : 'Upload'}
                      <input
                        type="file"
                        accept="image/*"
                        className="sr-only"
                        disabled={uploading}
                        onChange={handleExperienceImage}
                      />
                    </label>
                  </div>
                </div>
                <div>
                  <label className={labelClass}>Resume PDF Key</label>
                  <input
                    className={inputClass}
                    value={settingsForm.resumeFileKey}
                    onChange={(e) =>
                      setSettingsForm({ ...settingsForm, resumeFileKey: e.target.value })
                    }
                  />
                </div>
                <div>
                  <label className={labelClass}>Philosophy Film Video Key / URL</label>
                  <input
                    className={inputClass}
                    value={settingsForm.videoUrl}
                    onChange={(e) => setSettingsForm({ ...settingsForm, videoUrl: e.target.value })}
                  />
                </div>
                <div>
                  <label className={labelClass}>Video Poster Key / URL</label>
                  <input
                    className={inputClass}
                    value={settingsForm.videoPosterKey}
                    onChange={(e) =>
                      setSettingsForm({ ...settingsForm, videoPosterKey: e.target.value })
                    }
                  />
                </div>
                <div>
                  <label className={labelClass}>SEO Default Title</label>
                  <input
                    className={inputClass}
                    value={settingsForm.seoTitle}
                    onChange={(e) => setSettingsForm({ ...settingsForm, seoTitle: e.target.value })}
                  />
                </div>
              </div>

              <fieldset className="space-y-4 rounded-lg border border-line/10 p-4">
                <legend className="px-2 text-sm font-semibold">Footer</legend>
                <p className="text-xs text-zinc-400">
                  Leave a field empty to hide it. Use {'{year}'} in the copyright line for the current year.
                </p>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  {FOOTER_FIELDS.map(([key, label]) => (
                    <div key={key} className={key === 'copyright' ? 'sm:col-span-2' : undefined}>
                      <label className={labelClass} htmlFor={`footer-${key}`}>{label}</label>
                      <input
                        id={`footer-${key}`}
                        dir="auto"
                        className={inputClass}
                        value={settingsForm.footer[key]}
                        onChange={(e) =>
                          setSettingsForm({
                            ...settingsForm,
                            footer: { ...settingsForm.footer, [key]: e.target.value },
                          })
                        }
                      />
                    </div>
                  ))}
                  <div className="sm:col-span-2">
                    <label className={labelClass} htmlFor="footer-note">Bottom note</label>
                    <input
                      id="footer-note"
                      dir="auto"
                      className={inputClass}
                      value={settingsForm.footerNote}
                      onChange={(e) => setSettingsForm({ ...settingsForm, footerNote: e.target.value })}
                    />
                  </div>
                </div>
              </fieldset>

              <div>
                <label className={labelClass}>SEO Default Description</label>
                <textarea
                  rows={2}
                  className={inputClass}
                  value={settingsForm.seoDescription}
                  onChange={(e) =>
                    setSettingsForm({ ...settingsForm, seoDescription: e.target.value })
                  }
                />
              </div>

              {/* Network Channels (Footer Social & Direct Contact Links) */}
              <div className="border-t border-line/10 pt-5 space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <div>
                    <h3 className="text-xs font-mono uppercase tracking-wider text-zinc-300">
                      Network Channels (Footer Social &amp; Contact Links)
                    </h3>
                    <p className="text-[11px] text-zinc-500 mt-0.5">
                      Choose network or contact type, official brand logo, label, and link (`https://`, `mailto:`, `tel:`, or `/`).
                    </p>
                  </div>
                  <button
                    type="button"
                    disabled={socials.length >= 20}
                    onClick={() => {
                      const usedKeys = new Set(socials.map((s) => s.iconKey));
                      const nextOpt =
                        SOCIAL_CHANNEL_OPTIONS.find((o) => !usedKeys.has(o.key)) ||
                        SOCIAL_CHANNEL_OPTIONS[0];
                      setSocials([
                        ...socials,
                        {
                          iconKey: nextOpt.key,
                          label: nextOpt.label,
                          href: '',
                        },
                      ]);
                    }}
                    className="inline-flex items-center gap-1.5 rounded-lg border border-cherry/50 bg-cherry/15 hover:bg-cherry/30 px-3 py-1.5 text-xs font-mono text-crimson-300 cursor-pointer disabled:opacity-40"
                  >
                    <Plus className="w-3.5 h-3.5" />
                    <span>Add Channel</span>
                  </button>
                </div>

                {socials.length === 0 ? (
                  <div className="rounded-lg border border-dashed border-line/10 bg-ink-850/60 p-4 text-xs font-mono text-zinc-500">
                    No Network Channels configured yet. Click &ldquo;Add Channel&rdquo; to add GitHub, Telegram, Email, Phone, or other channels.
                  </div>
                ) : (
                  <div className="space-y-2.5">
                    {socials.map((item, idx) => {
                      const currentOpt =
                        SOCIAL_CHANNEL_OPTIONS.find((o) => o.key === item.iconKey) ||
                        SOCIAL_CHANNEL_OPTIONS[0];
                      return (
                        <div
                          key={`${item.iconKey}-${idx}`}
                          className="rounded-lg border border-line/10 bg-ink-850 p-3 grid grid-cols-1 md:grid-cols-12 gap-2.5 items-center"
                        >
                          <div className="md:col-span-3 flex items-center gap-2">
                            <span
                              className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-line/10 bg-ink-950"
                              style={{ color: currentOpt.brandColor }}
                            >
                              <SocialChannelIcon
                                iconKey={item.iconKey}
                                label={item.label}
                                href={item.href}
                                className="w-4 h-4"
                              />
                            </span>
                            <select
                              aria-label={`Channel ${idx + 1} type`}
                              className={inputClass}
                              value={item.iconKey}
                              onChange={(e) => {
                                const newKey = e.target.value as SocialChannelType;
                                const prevOpt = SOCIAL_CHANNEL_OPTIONS.find(
                                  (o) => o.key === item.iconKey
                                );
                                const nextOpt = SOCIAL_CHANNEL_OPTIONS.find((o) => o.key === newKey);
                                const next = [...socials];
                                const shouldSyncLabel =
                                  !item.label.trim() || item.label.trim() === prevOpt?.label;
                                next[idx] = {
                                  ...item,
                                  iconKey: newKey,
                                  label:
                                    shouldSyncLabel && nextOpt ? nextOpt.label : item.label,
                                };
                                setSocials(next);
                              }}
                            >
                              {SOCIAL_CHANNEL_OPTIONS.map((opt) => (
                                <option key={opt.key} value={opt.key}>
                                  {opt.label}
                                </option>
                              ))}
                            </select>
                          </div>

                          <div className="md:col-span-3">
                            <input
                              aria-label={`Channel ${idx + 1} label`}
                              placeholder="Display label"
                              required
                              maxLength={60}
                              className={inputClass}
                              value={item.label}
                              onChange={(e) => {
                                const next = [...socials];
                                next[idx] = { ...item, label: e.target.value };
                                setSocials(next);
                              }}
                            />
                          </div>

                          <div className="md:col-span-4">
                            <input
                              aria-label={`Channel ${idx + 1} link`}
                              placeholder={currentOpt.placeholderHref}
                              required
                              maxLength={400}
                              className={`${inputClass} font-mono text-xs`}
                              value={item.href}
                              onChange={(e) => {
                                const next = [...socials];
                                next[idx] = { ...item, href: e.target.value };
                                setSocials(next);
                              }}
                            />
                          </div>

                          <div className="md:col-span-2 flex items-center justify-end gap-1">
                            <button
                              type="button"
                              title="Move Up"
                              aria-label={`Move channel ${idx + 1} up`}
                              disabled={idx === 0}
                              onClick={() => {
                                if (idx === 0) return;
                                const next = [...socials];
                                [next[idx - 1], next[idx]] = [next[idx], next[idx - 1]];
                                setSocials(next);
                              }}
                              className="p-2 rounded-lg border border-line/10 text-zinc-400 hover:text-bone-pure hover:border-line/25 disabled:opacity-30 cursor-pointer"
                            >
                              <ArrowUp className="w-3.5 h-3.5" />
                            </button>
                            <button
                              type="button"
                              title="Move Down"
                              aria-label={`Move channel ${idx + 1} down`}
                              disabled={idx === socials.length - 1}
                              onClick={() => {
                                if (idx >= socials.length - 1) return;
                                const next = [...socials];
                                [next[idx], next[idx + 1]] = [next[idx + 1], next[idx]];
                                setSocials(next);
                              }}
                              className="p-2 rounded-lg border border-line/10 text-zinc-400 hover:text-bone-pure hover:border-line/25 disabled:opacity-30 cursor-pointer"
                            >
                              <ArrowDown className="w-3.5 h-3.5" />
                            </button>
                            <button
                              type="button"
                              title="Remove Channel"
                              aria-label={`Remove channel ${idx + 1}`}
                              onClick={() => {
                                setSocials(socials.filter((_, i) => i !== idx));
                              }}
                              className="p-2 rounded-lg border border-line/10 text-zinc-400 hover:text-red-400 hover:border-red-500/40 cursor-pointer"
                            >
                              <Trash2 className="w-3.5 h-3.5" />
                            </button>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>

              {/* Homepage Sections Visibility & Order */}
              <div className="border-t border-line/10 pt-5">
                <h3 className="text-xs font-mono uppercase tracking-wider text-zinc-300 mb-3">
                  Homepage Section Visibility &amp; Ordering
                </h3>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                  {sectionConfig.map((sec, idx) => (
                    <div
                      key={sec.key}
                      className="flex items-center justify-between rounded-lg border border-line/10 bg-ink-850 px-3 py-2"
                    >
                      <label className="flex items-center gap-2.5 text-xs text-zinc-200 cursor-pointer">
                        <input
                          type="checkbox"
                          checked={sec.visible}
                          onChange={(e) => {
                            const next = [...sectionConfig];
                            next[idx] = { ...sec, visible: e.target.checked };
                            setSectionConfig(next);
                          }}
                          className="accent-cherry"
                        />
                        <span>{sec.label}</span>
                      </label>
                      <input
                        type="number"
                        value={sec.order}
                        onChange={(e) => {
                          const next = [...sectionConfig];
                          next[idx] = { ...sec, order: Number(e.target.value) || 0 };
                          setSectionConfig(next);
                        }}
                        className="w-14 rounded border border-line/10 bg-ink-950 px-2 py-1 text-center font-mono text-xs text-zinc-300"
                      />
                    </div>
                  ))}
                </div>
              </div>
            </form>
          )}

          {/* TAB 3: PROJECTS */}
          {activeTab === 'projects' && (
            <div className="space-y-5">
              <div className="flex items-center justify-between">
                <div>
                  <h2 className="text-base font-semibold">Portfolio Projects</h2>
                  <p className="text-xs text-zinc-400">
                    Manage case studies, cover images, videos, metrics, and publishing status.
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setEditingProject(emptyProject)}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-cherry hover:bg-cherry-dark px-3.5 py-2 text-xs font-mono text-white cursor-pointer"
                >
                  <Plus className="w-3.5 h-3.5" />
                  <span>New Project</span>
                </button>
              </div>

              {editingProject && (
                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    startTransition(async () => {
                      const res = await upsertProjectAction({
                        ...editingProject,
                        id: editingProject.id || undefined,
                      });
                      notify(res);
                      if (res.ok) setEditingProject(null);
                    });
                  }}
                  className="rounded-xl border border-cherry/40 bg-ink-900 p-5 space-y-4"
                >
                  <div className="flex items-center justify-between border-b border-line/10 pb-3">
                    <span className="font-mono text-xs uppercase text-crimson-400">
                      {editingProject.id ? 'Edit Project' : 'Create Project'}
                    </span>
                    <button
                      type="button"
                      onClick={() => setEditingProject(null)}
                      className="text-xs font-mono text-zinc-400 hover:text-bone-pure cursor-pointer"
                    >
                      Cancel
                    </button>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                    <div>
                      <label className={labelClass}>Title</label>
                      <input
                        required
                        className={inputClass}
                        value={editingProject.title}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, title: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Slug</label>
                      <input
                        required
                        className={inputClass}
                        value={editingProject.slug}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, slug: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Category</label>
                      <input
                        className={inputClass}
                        value={editingProject.category}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, category: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Role</label>
                      <input
                        required
                        className={inputClass}
                        value={editingProject.role}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, role: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Year</label>
                      <input
                        type="number"
                        className={inputClass}
                        value={editingProject.year}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, year: Number(e.target.value) })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Status</label>
                      <select
                        className={inputClass}
                        value={editingProject.status}
                        onChange={(e) =>
                          setEditingProject({
                            ...editingProject,
                            status: e.target.value as 'DRAFT' | 'PUBLISHED' | 'ARCHIVED',
                          })
                        }
                      >
                        <option value="PUBLISHED">PUBLISHED</option>
                        <option value="DRAFT">DRAFT</option>
                        <option value="ARCHIVED">ARCHIVED</option>
                      </select>
                    </div>
                  </div>
                  <div>
                    <label className={labelClass}>Tagline</label>
                    <input
                      required
                      className={inputClass}
                      value={editingProject.tagline}
                      onChange={(e) =>
                        setEditingProject({ ...editingProject, tagline: e.target.value })
                      }
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Summary</label>
                    <textarea
                      required
                      rows={3}
                      className={inputClass}
                      value={editingProject.summary}
                      onChange={(e) =>
                        setEditingProject({ ...editingProject, summary: e.target.value })
                      }
                    />
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <div>
                      <label className={labelClass}>Cover Media Key / URL</label>
                      <input
                        required
                        className={inputClass}
                        value={editingProject.coverKey}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, coverKey: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Video Key / URL (optional)</label>
                      <input
                        className={inputClass}
                        value={editingProject.videoKey}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, videoKey: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Tags (comma separated)</label>
                      <input
                        className={inputClass}
                        value={editingProject.tagsCsv}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, tagsCsv: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Tech Stack (comma separated)</label>
                      <input
                        className={inputClass}
                        value={editingProject.stackCsv}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, stackCsv: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Live URL</label>
                      <input
                        className={inputClass}
                        value={editingProject.liveUrl}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, liveUrl: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Repository URL</label>
                      <input
                        className={inputClass}
                        value={editingProject.repoUrl}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, repoUrl: e.target.value })
                        }
                      />
                    </div>
                  </div>
                  <div className="flex items-center justify-between pt-2">
                    <label className="flex items-center gap-2 text-xs font-mono text-zinc-300">
                      <input
                        type="checkbox"
                        checked={editingProject.featured}
                        onChange={(e) =>
                          setEditingProject({ ...editingProject, featured: e.target.checked })
                        }
                        className="accent-cherry"
                      />
                      <span>Featured on Homepage</span>
                    </label>
                    <button
                      type="submit"
                      disabled={isPending}
                      className="rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono text-white cursor-pointer"
                    >
                      {isPending ? 'Saving...' : 'Save Project'}
                    </button>
                  </div>
                </form>
              )}

              <div className="rounded-xl border border-line/10 bg-ink-900 divide-y divide-line/5">
                {props.projects.map((p) => (
                  <div
                    key={p.id}
                    className="p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3"
                  >
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-medium text-bone-pure text-sm">{p.title}</span>
                        <span className="font-mono text-[10px] px-2 py-0.5 rounded bg-line/5 border border-line/10 text-zinc-300">
                          {p.status}
                        </span>
                        {p.featured && (
                          <span className="font-mono text-[10px] px-2 py-0.5 rounded bg-cherry/20 text-crimson-400">
                            FEATURED
                          </span>
                        )}
                      </div>
                      <p className="text-xs text-zinc-400 mt-0.5">{p.tagline}</p>
                    </div>
                    <div className="flex items-center gap-2 shrink-0">
                      <button
                        type="button"
                        onClick={() => setEditingProject(p)}
                        className="px-3 py-1.5 rounded-lg border border-line/10 hover:border-cherry/60 text-xs font-mono text-zinc-300 cursor-pointer"
                      >
                        Edit
                      </button>
                      <button
                        type="button"
                        onClick={() =>
                          startTransition(async () => {
                            notify(await deleteProjectAction(p.id));
                          })
                        }
                        className="p-1.5 rounded-lg border border-line/10 hover:border-red-500/50 text-zinc-400 hover:text-red-400 cursor-pointer"
                        aria-label={`Delete ${p.title}`}
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* TAB 3B: TECH STACK */}
          {activeTab === 'stack' && (
            <div className="space-y-5">
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  startTransition(async () => {
                    const res = await upsertStackItemAction(stackForm);
                    notify(res);
                    if (res.ok) {
                      setStackForm({
                        name: '',
                        category: 'BACKEND',
                        iconKey: 'typescript',
                        order: props.stackItems.length + 2,
                        visible: true,
                      });
                    }
                  });
                }}
                className="rounded-xl border border-line/10 bg-ink-900 p-5 space-y-4"
              >
                <div className="flex items-center justify-between">
                  <div>
                    <h2 className="text-sm font-semibold">
                      {stackForm.id ? 'Edit Technology' : 'Add Full-Stack Technology'}
                    </h2>
                    <p className="text-xs text-zinc-400">
                      Each entry renders in the homepage marquee with its official vector brand logo.
                    </p>
                  </div>
                  {stackForm.id && (
                    <button
                      type="button"
                      onClick={() =>
                        setStackForm({
                          name: '',
                          category: 'BACKEND',
                          iconKey: 'typescript',
                          order: props.stackItems.length + 1,
                          visible: true,
                        })
                      }
                      className="text-xs font-mono text-zinc-400 hover:text-bone-pure cursor-pointer"
                    >
                      Cancel Edit
                    </button>
                  )}
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
                  <div>
                    <label className={labelClass}>Technology Name</label>
                    <input
                      required
                      placeholder="PostgreSQL"
                      className={inputClass}
                      value={stackForm.name}
                      onChange={(e) => setStackForm({ ...stackForm, name: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Category</label>
                    <select
                      className={inputClass}
                      value={stackForm.category}
                      onChange={(e) =>
                        setStackForm({ ...stackForm, category: e.target.value as StackCategory })
                      }
                    >
                      <option value="LANGUAGE">LANGUAGE</option>
                      <option value="FRONTEND">FRONTEND</option>
                      <option value="BACKEND">BACKEND</option>
                      <option value="DATA">DATA</option>
                      <option value="CLOUD">CLOUD</option>
                      <option value="DEVOPS">DEVOPS</option>
                    </select>
                  </div>
                  <div>
                    <label className={labelClass}>Official Brand Logo</label>
                    <div className="flex items-center gap-2">
                      <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-line/10 bg-ink-850">
                        <TechLogo iconKey={stackForm.iconKey} name={stackForm.name || stackForm.iconKey} size={16} />
                      </span>
                      <select
                        className={inputClass}
                        value={stackForm.iconKey}
                        onChange={(e) => setStackForm({ ...stackForm, iconKey: e.target.value })}
                      >
                        {STACK_ICON_OPTIONS.map((opt) => (
                          <option key={opt.key} value={opt.key}>
                            {opt.label} ({opt.key})
                          </option>
                        ))}
                      </select>
                    </div>
                  </div>
                  <div>
                    <label className={labelClass}>Order</label>
                    <input
                      type="number"
                      className={inputClass}
                      value={stackForm.order}
                      onChange={(e) => setStackForm({ ...stackForm, order: Number(e.target.value) })}
                    />
                  </div>
                </div>

                <div className="flex items-center justify-between">
                  <label className="flex items-center gap-2 text-xs font-mono text-zinc-400">
                    <input
                      type="checkbox"
                      checked={stackForm.visible}
                      onChange={(e) => setStackForm({ ...stackForm, visible: e.target.checked })}
                      className="accent-cherry"
                    />
                    <span>Visible on homepage</span>
                  </label>
                  <button
                    type="submit"
                    disabled={isPending}
                    className="inline-flex items-center gap-1.5 rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono text-white cursor-pointer"
                  >
                    <Save className="w-3.5 h-3.5" />
                    <span>{stackForm.id ? 'Update Technology' : 'Add Technology'}</span>
                  </button>
                </div>
              </form>

              <div className="rounded-xl border border-line/10 bg-ink-900 divide-y divide-line/5">
                {props.stackItems.map((item) => (
                  <div key={item.id} className="p-3.5 flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3 font-mono text-xs">
                      <span className="flex h-7 w-7 items-center justify-center rounded-full border border-line/10 bg-ink-850">
                        <TechLogo iconKey={item.iconKey} name={item.name} size={14} />
                      </span>
                      <span className="text-bone-pure font-semibold">{item.name}</span>
                      <span className="px-2 py-0.5 rounded bg-cherry/20 text-crimson-400 text-[10px]">
                        {item.category}
                      </span>
                      <span className="text-zinc-500">#{item.order}</span>
                      {!item.visible && (
                        <span className="px-1.5 py-0.5 rounded bg-line/5 text-zinc-500 text-[10px]">
                          HIDDEN
                        </span>
                      )}
                    </div>
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() =>
                          setStackForm({
                            id: item.id,
                            name: item.name,
                            category: item.category,
                            iconKey: item.iconKey,
                            order: item.order,
                            visible: item.visible,
                          })
                        }
                        className="px-3 py-1.5 rounded-lg border border-line/10 hover:border-cherry/60 text-xs font-mono text-zinc-300 cursor-pointer"
                      >
                        Edit
                      </button>
                      <button
                        type="button"
                        onClick={() =>
                          startTransition(async () => {
                            notify(await deleteStackItemAction(item.id));
                          })
                        }
                        className="p-1.5 rounded-lg border border-line/10 hover:border-red-500/50 text-zinc-400 hover:text-red-400 cursor-pointer"
                        aria-label={`Delete ${item.name}`}
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* TAB 4: CMS PAGES */}
          {activeTab === 'pages' && (
            <div className="space-y-5">
              <div className="flex items-center justify-between">
                <div>
                  <h2 className="text-base font-semibold">CMS Pages</h2>
                  <p className="text-xs text-zinc-400">
                    Publish custom standalone pages served dynamically at <code>/[slug]</code>.
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setEditingPage(emptyPage)}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-cherry hover:bg-cherry-dark px-3.5 py-2 text-xs font-mono text-white cursor-pointer"
                >
                  <Plus className="w-3.5 h-3.5" />
                  <span>New Page</span>
                </button>
              </div>

              {editingPage && (
                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    startTransition(async () => {
                      const res = await upsertPageAction({
                        ...editingPage,
                        id: editingPage.id || undefined,
                      });
                      notify(res);
                      if (res.ok) setEditingPage(null);
                    });
                  }}
                  className="rounded-xl border border-cherry/40 bg-ink-900 p-5 space-y-4"
                >
                  <div className="flex items-center justify-between border-b border-line/10 pb-3">
                    <span className="font-mono text-xs uppercase text-crimson-400">
                      {editingPage.id ? 'Edit Page' : 'Create Page'}
                    </span>
                    <button
                      type="button"
                      onClick={() => setEditingPage(null)}
                      className="text-xs font-mono text-zinc-400 hover:text-bone-pure cursor-pointer"
                    >
                      Cancel
                    </button>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                    <div>
                      <label className={labelClass}>Title</label>
                      <input
                        required
                        className={inputClass}
                        value={editingPage.title}
                        onChange={(e) => setEditingPage({ ...editingPage, title: e.target.value })}
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Slug (URL path)</label>
                      <input
                        required
                        placeholder="about"
                        className={inputClass}
                        value={editingPage.slug}
                        onChange={(e) => setEditingPage({ ...editingPage, slug: e.target.value })}
                      />
                    </div>
                    <div>
                      <label className={labelClass}>Status</label>
                      <select
                        className={inputClass}
                        value={editingPage.status}
                        onChange={(e) =>
                          setEditingPage({
                            ...editingPage,
                            status: e.target.value as 'DRAFT' | 'PUBLISHED',
                          })
                        }
                      >
                        <option value="PUBLISHED">PUBLISHED</option>
                        <option value="DRAFT">DRAFT</option>
                      </select>
                    </div>
                  </div>
                  <div>
                    <label className={labelClass}>Subtitle</label>
                    <input
                      className={inputClass}
                      value={editingPage.subtitle}
                      onChange={(e) => setEditingPage({ ...editingPage, subtitle: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Body Content (EN)</label>
                    <textarea
                      required
                      rows={6}
                      className={inputClass}
                      value={editingPage.content}
                      onChange={(e) => setEditingPage({ ...editingPage, content: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Body Content (FA - Optional)</label>
                    <textarea
                      rows={3}
                      dir="rtl"
                      className={inputClass}
                      value={editingPage.contentFa}
                      onChange={(e) =>
                        setEditingPage({ ...editingPage, contentFa: e.target.value })
                      }
                    />
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <div>
                      <label className={labelClass}>Featured Image Key / URL</label>
                      <input
                        className={inputClass}
                        value={editingPage.featuredImageKey}
                        onChange={(e) =>
                          setEditingPage({ ...editingPage, featuredImageKey: e.target.value })
                        }
                      />
                    </div>
                    <div>
                      <label className={labelClass}>SEO Title</label>
                      <input
                        className={inputClass}
                        value={editingPage.seoTitle}
                        onChange={(e) =>
                          setEditingPage({ ...editingPage, seoTitle: e.target.value })
                        }
                      />
                    </div>
                  </div>
                  <div className="flex justify-end">
                    <button
                      type="submit"
                      disabled={isPending}
                      className="rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono text-white cursor-pointer"
                    >
                      {isPending ? 'Saving...' : 'Save Page'}
                    </button>
                  </div>
                </form>
              )}

              <div className="rounded-xl border border-line/10 bg-ink-900 divide-y divide-line/5">
                {props.pages.length === 0 ? (
                  <div className="p-6 text-xs font-mono text-zinc-500 text-center">
                    No CMS pages created yet. Click &quot;New Page&quot; to publish a page.
                  </div>
                ) : (
                  props.pages.map((pg) => (
                    <div
                      key={pg.id}
                      className="p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3"
                    >
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="font-medium text-bone-pure text-sm">{pg.title}</span>
                          <span className="font-mono text-[11px] text-crimson-400">/{pg.slug}</span>
                          <span className="font-mono text-[10px] px-2 py-0.5 rounded bg-line/5 border border-line/10 text-zinc-300">
                            {pg.status}
                          </span>
                        </div>
                        {pg.subtitle && <p className="text-xs text-zinc-400 mt-0.5">{pg.subtitle}</p>}
                      </div>
                      <div className="flex items-center gap-2">
                        {pg.status === 'PUBLISHED' && (
                          <Link
                            href={`/${pg.slug}`}
                            className="px-2.5 py-1.5 rounded-lg border border-line/10 text-xs font-mono text-zinc-300 hover:border-line/30"
                          >
                            View
                          </Link>
                        )}
                        <button
                          type="button"
                          onClick={() => setEditingPage(pg)}
                          className="px-3 py-1.5 rounded-lg border border-line/10 hover:border-cherry/60 text-xs font-mono text-zinc-300 cursor-pointer"
                        >
                          Edit
                        </button>
                        <button
                          type="button"
                          onClick={() =>
                            startTransition(async () => {
                              notify(await deletePageAction(pg.id));
                            })
                          }
                          className="p-1.5 rounded-lg border border-line/10 hover:border-red-500/50 text-zinc-400 hover:text-red-400 cursor-pointer"
                          aria-label={`Delete ${pg.title}`}
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </div>
                  ))
                )}
              </div>
            </div>
          )}

          {/* TAB 5: NAVIGATION MANAGER */}
          {activeTab === 'navigation' && (
            <div className="space-y-5">
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  startTransition(async () => {
                    const res = await upsertNavigationItemAction(navForm);
                    notify(res);
                    if (res.ok) {
                      setNavForm({
                        location: 'HEADER',
                        label: '',
                        href: '/',
                        order: props.navItems.length + 2,
                        visible: true,
                        isExternal: false,
                      });
                    }
                  });
                }}
                className="rounded-xl border border-line/10 bg-ink-900 p-5 space-y-4"
              >
                <h2 className="text-sm font-semibold">Add Header or Footer Link</h2>
                <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
                  <div>
                    <label className={labelClass}>Location</label>
                    <select
                      className={inputClass}
                      value={navForm.location}
                      onChange={(e) =>
                        setNavForm({ ...navForm, location: e.target.value as 'HEADER' | 'FOOTER' })
                      }
                    >
                      <option value="HEADER">HEADER</option>
                      <option value="FOOTER">FOOTER</option>
                    </select>
                  </div>
                  <div>
                    <label className={labelClass}>Label</label>
                    <input
                      required
                      placeholder="Architecture"
                      className={inputClass}
                      value={navForm.label}
                      onChange={(e) => setNavForm({ ...navForm, label: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>URL / Anchor</label>
                    <input
                      required
                      placeholder="/#projects or /about"
                      className={inputClass}
                      value={navForm.href}
                      onChange={(e) => setNavForm({ ...navForm, href: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Order</label>
                    <input
                      type="number"
                      className={inputClass}
                      value={navForm.order}
                      onChange={(e) => setNavForm({ ...navForm, order: Number(e.target.value) })}
                    />
                  </div>
                </div>
                <div className="flex items-center justify-between">
                  <label className="flex items-center gap-2 text-xs font-mono text-zinc-400">
                    <input
                      type="checkbox"
                      checked={navForm.isExternal}
                      onChange={(e) => setNavForm({ ...navForm, isExternal: e.target.checked })}
                      className="accent-cherry"
                    />
                    <span>Open in new tab (external)</span>
                  </label>
                  <button
                    type="submit"
                    disabled={isPending}
                    className="inline-flex items-center gap-1.5 rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono text-white cursor-pointer"
                  >
                    <Plus className="w-3.5 h-3.5" />
                    <span>Save Link</span>
                  </button>
                </div>
              </form>

              <div className="rounded-xl border border-line/10 bg-ink-900 divide-y divide-line/5">
                {props.navItems.map((item) => (
                  <div key={item.id} className="p-3.5 flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3 font-mono text-xs">
                      <span className="px-2 py-0.5 rounded bg-cherry/20 text-crimson-400 text-[10px]">
                        {item.location}
                      </span>
                      <span className="text-bone-pure font-semibold">{item.label}</span>
                      <span className="text-zinc-500">{item.href}</span>
                      <span className="text-zinc-600">#{item.order}</span>
                    </div>
                    <button
                      type="button"
                      onClick={() =>
                        startTransition(async () => {
                          notify(await deleteNavigationItemAction(item.id));
                        })
                      }
                      className="p-1.5 rounded-lg border border-line/10 hover:border-red-500/50 text-zinc-400 hover:text-red-400 cursor-pointer"
                      aria-label={`Delete ${item.label}`}
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* TAB 6: MEDIA LIBRARY */}
          {activeTab === 'media' && (
            <div className="space-y-5">
              <div className="rounded-xl border border-line/10 bg-ink-900 p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                <div>
                  <h2 className="text-base font-semibold">Media Library &amp; Storage</h2>
                  <p className="text-xs text-zinc-400">
                    Magic-byte verified uploads stored under persistent <code>STORAGE_ROOT</code> with CDN-ready URLs.
                  </p>
                </div>
                <label className="inline-flex items-center gap-2 rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono text-white cursor-pointer shrink-0">
                  <Upload className="w-3.5 h-3.5" />
                  <span>{uploading ? 'Uploading...' : 'Upload Media'}</span>
                  <input
                    type="file"
                    accept="image/*,video/mp4,video/webm,video/quicktime,application/pdf"
                    onChange={handleFileUpload}
                    disabled={uploading}
                    className="hidden"
                  />
                </label>
              </div>

              <div className="flex flex-wrap items-center gap-3">
                <div className="relative flex-1 min-w-[200px]">
                  <Search className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                  <input
                    placeholder="Search filename, key, or alt text..."
                    value={mediaSearch}
                    onChange={(e) => {
                      setMediaSearch(e.target.value);
                      void refreshMedia(mediaCategory, e.target.value);
                    }}
                    className={`${inputClass} pl-9`}
                  />
                </div>
                {['ALL', 'IMAGE', 'VIDEO', 'DOCUMENT'].map((cat) => (
                  <button
                    key={cat}
                    type="button"
                    onClick={() => {
                      setMediaCategory(cat);
                      void refreshMedia(cat, mediaSearch);
                    }}
                    className={`px-3 py-2 rounded-lg text-xs font-mono border cursor-pointer ${
                      mediaCategory === cat
                        ? 'border-cherry bg-cherry/20 text-bone-pure'
                        : 'border-line/10 bg-ink-900 text-zinc-400 hover:text-bone-pure'
                    }`}
                  >
                    {cat}
                  </button>
                ))}
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                {mediaItems.length === 0 ? (
                  <div className="sm:col-span-2 lg:col-span-3 rounded-xl border border-line/10 bg-ink-900 p-8 text-center text-xs font-mono text-zinc-500">
                    No media assets found. Upload an image, MP4/WebM video, or PDF document.
                  </div>
                ) : (
                  mediaItems.map((asset) => (
                    <div
                      key={asset.id}
                      className="rounded-xl border border-line/10 bg-ink-900 overflow-hidden flex flex-col"
                    >
                      <div className="h-36 bg-ink-850 flex items-center justify-center overflow-hidden relative">
                        {asset.category === 'IMAGE' ? (
                          // eslint-disable-next-line @next/next/no-img-element
                          <img
                            src={asset.url}
                            alt={asset.alt || asset.originalName}
                            className="w-full h-full object-cover"
                          />
                        ) : asset.category === 'VIDEO' ? (
                          <video
                            src={asset.url}
                            controls
                            preload="metadata"
                            className="w-full h-full object-cover"
                          />
                        ) : (
                          <div className="flex flex-col items-center gap-2 text-zinc-400">
                            <FileIcon className="w-8 h-8 text-crimson-400" />
                            <span className="font-mono text-[10px]">{asset.mime}</span>
                          </div>
                        )}
                        {asset.isOrphan && (
                          <span className="absolute top-2 right-2 px-1.5 py-0.5 rounded bg-black/80 border border-amber-500/40 font-mono text-[9px] text-amber-300">
                            ORPHAN
                          </span>
                        )}
                        {asset.category === 'VIDEO' && (
                          <span className="absolute top-2 left-2 px-1.5 py-0.5 rounded bg-black/80 border border-line/10 font-mono text-[9px] text-zinc-200 flex items-center gap-1">
                            <Film className="w-3 h-3 text-crimson-400" /> RANGE
                          </span>
                        )}
                      </div>
                      <div className="p-3 space-y-2 flex-1 flex flex-col justify-between">
                        <div>
                          <div className="text-xs font-medium text-bone-pure truncate">
                            {asset.originalName}
                          </div>
                          <div className="font-mono text-[10px] text-zinc-500 truncate mt-0.5">
                            {asset.key} · {formatBytes(asset.sizeBytes)}
                          </div>
                        </div>
                        <div className="flex items-center justify-between gap-2 pt-2 border-t border-line/5">
                          <button
                            type="button"
                            onClick={() => void copyMediaUrl(asset.key)}
                            className="inline-flex items-center gap-1 text-[11px] font-mono text-zinc-300 hover:text-crimson-400 cursor-pointer"
                          >
                            {copiedKey === asset.key ? (
                              <>
                                <Check className="w-3 h-3 text-emerald-400" /> Copied Key
                              </>
                            ) : (
                              <>
                                <Copy className="w-3 h-3" /> Copy Key
                              </>
                            )}
                          </button>
                          <button
                            type="button"
                            onClick={() => void handleDeleteMedia(asset.id)}
                            className="text-zinc-500 hover:text-red-400 cursor-pointer"
                            aria-label={`Delete ${asset.originalName}`}
                          >
                            <Trash2 className="w-3.5 h-3.5" />
                          </button>
                        </div>
                      </div>
                    </div>
                  ))
                )}
              </div>
            </div>
          )}

          {/* TAB 7: CONSULTATION INBOX */}
          {activeTab === 'inquiries' && (
            <div className="rounded-xl border border-line/10 bg-ink-900 overflow-hidden">
              <div className="p-4 border-b border-line/10">
                <h2 className="text-base font-semibold">Consultation Inquiries</h2>
              </div>
              <div className="divide-y divide-line/5">
                {props.consultations.length === 0 ? (
                  <div className="p-8 text-center text-xs font-mono text-zinc-500">
                    No consultation inquiries recorded yet.
                  </div>
                ) : (
                  props.consultations.map((req) => (
                    <div key={req.id} className="p-4 space-y-2">
                      <div className="flex flex-wrap items-center justify-between gap-2">
                        <div className="flex items-center gap-2.5 font-mono text-xs">
                          <span className="font-bold text-crimson-400">{req.code}</span>
                          <span className="text-bone-pure">{req.name}</span>
                          <span className="text-zinc-500">({req.email})</span>
                        </div>
                        <select
                          defaultValue={req.status}
                          onChange={(e) =>
                            startTransition(async () => {
                              notify(
                                await updateConsultationStatusAction(
                                  req.id,
                                  e.target.value as 'NEW' | 'READ' | 'REPLIED' | 'CLOSED'
                                )
                              );
                            })
                          }
                          className="rounded-lg border border-line/10 bg-ink-850 px-2.5 py-1 font-mono text-xs text-zinc-200 focus:border-cherry focus:outline-none"
                        >
                          <option value="NEW">NEW</option>
                          <option value="READ">READ</option>
                          <option value="REPLIED">REPLIED</option>
                          <option value="CLOSED">CLOSED</option>
                        </select>
                      </div>
                      <p className="text-xs text-zinc-300 leading-relaxed">{req.message}</p>
                      <div className="font-mono text-[10px] text-zinc-500 flex gap-4">
                        <span>TYPE: {req.projectType}</span>
                        <span>BUDGET: {req.budget}</span>
                        <span>
                          {new Intl.DateTimeFormat('en-US', {
                            dateStyle: 'medium',
                            timeStyle: 'short',
                            timeZone: 'UTC',
                          }).format(new Date(req.createdAt))}{' '}
                          UTC
                        </span>
                      </div>
                    </div>
                  ))
                )}
              </div>
            </div>
          )}

          {/* TAB 8: SECURITY & AUDIT LOG */}
          {activeTab === 'security' && (
            <div className="space-y-6">
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  startTransition(async () => {
                    const res = await changeAdminCredentialsAction(credForm);
                    notify(res);
                    if (res.ok) {
                      setCredForm((prev) => ({ ...prev, currentPassword: '', newPassword: '' }));
                    }
                  });
                }}
                className="rounded-xl border border-line/10 bg-ink-900 p-6 space-y-4"
              >
                <div className="flex items-center justify-between border-b border-line/10 pb-3">
                  <div>
                    <h2 className="text-base font-semibold">Admin Account &amp; Password Rotation</h2>
                    <p className="text-xs text-zinc-400">
                      Argon2id hashed. Rotating password automatically revokes all other active sessions.
                    </p>
                  </div>
                  <button
                    type="button"
                    onClick={() =>
                      startTransition(async () => {
                        const res = await logoutEverywhereAction();
                        notify(res);
                        window.location.href = '/admin/login';
                      })
                    }
                    className="px-3 py-1.5 rounded-lg border border-red-500/40 bg-red-950/30 text-xs font-mono text-red-200 hover:bg-red-950/60 cursor-pointer"
                  >
                    Revoke All Sessions
                  </button>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  <div>
                    <label className={labelClass}>Username</label>
                    <input
                      className={inputClass}
                      value={credForm.newUsername}
                      onChange={(e) => setCredForm({ ...credForm, newUsername: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Email</label>
                    <input
                      type="email"
                      className={inputClass}
                      value={credForm.newEmail}
                      onChange={(e) => setCredForm({ ...credForm, newEmail: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className={labelClass}>Current Password (Required)</label>
                    <input
                      type="password"
                      required
                      className={inputClass}
                      value={credForm.currentPassword}
                      onChange={(e) =>
                        setCredForm({ ...credForm, currentPassword: e.target.value })
                      }
                    />
                  </div>
                  <div>
                    <label className={labelClass}>New Password (Min 12 chars, optional)</label>
                    <input
                      type="password"
                      className={inputClass}
                      value={credForm.newPassword}
                      onChange={(e) => setCredForm({ ...credForm, newPassword: e.target.value })}
                    />
                  </div>
                </div>

                <div className="flex justify-end">
                  <button
                    type="submit"
                    disabled={isPending}
                    className="rounded-lg bg-cherry hover:bg-cherry-dark px-4 py-2 text-xs font-mono text-white cursor-pointer"
                  >
                    {isPending ? 'Updating...' : 'Update Credentials'}
                  </button>
                </div>
              </form>

              <div className="rounded-xl border border-line/10 bg-ink-900 overflow-hidden">
                <div className="p-4 border-b border-line/10">
                  <h3 className="text-sm font-semibold">Recent Security &amp; CMS Audit Trail</h3>
                </div>
                <div className="divide-y divide-line/5 font-mono text-xs">
                  {props.auditEvents.map((ev) => (
                    <div key={ev.id} className="p-3 flex flex-wrap items-center justify-between gap-2">
                      <div className="flex items-center gap-2.5">
                        <span className="px-2 py-0.5 rounded bg-cherry/20 text-crimson-400 text-[10px]">
                          {ev.action}
                        </span>
                        <span className="text-zinc-300">{ev.entity}</span>
                        <span className="text-zinc-500">by {ev.actorLabel}</span>
                      </div>
                      <span className="text-zinc-500 text-[11px]">
                        {new Intl.DateTimeFormat('en-US', {
                          dateStyle: 'medium',
                          timeStyle: 'short',
                          timeZone: 'UTC',
                        }).format(new Date(ev.createdAt))}{' '}
                        UTC
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}
