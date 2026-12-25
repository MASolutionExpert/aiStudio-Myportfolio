'use client';

import React, { useState } from 'react';
import {
  Shield,
  KeyRound,
  User,
  Mail,
  LogIn,
  AlertTriangle,
  Sparkles,
  UserCheck,
  Loader2,
} from 'lucide-react';

interface AdminLoginFormProps {
  isFirstRunSetup: boolean;
  initialError?: string | null;
}

export function AdminLoginForm({ isFirstRunSetup, initialError }: AdminLoginFormProps) {
  const [errorMessage, setErrorMessage] = useState<string | null>(initialError || null);
  const [submitting, setSubmitting] = useState(false);

  // Setup state
  const [name, setName] = useState('Mohammadreza Alborzi');
  const [username, setUsername] = useState('admin');
  const [email, setEmail] = useState('miladalefbusiness@gmail.com');
  const [setupPassword, setSetupPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');

  // Login state
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');

  async function handleSetupSubmit(e: React.FormEvent) {
    e.preventDefault();
    setErrorMessage(null);
    if (setupPassword !== confirmPassword) {
      setErrorMessage('Passwords do not match.');
      return;
    }

    setSubmitting(true);
    try {
      const resp = await fetch('/api/admin/auth/setup', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          name,
          username,
          email,
          password: setupPassword,
          confirmPassword,
        }),
      });
      const data = (await resp.json().catch(() => ({}))) as { ok?: boolean; error?: string };
      if (!resp.ok || !data.ok) {
        setErrorMessage(data.error || 'Unable to complete administrator setup.');
        setSubmitting(false);
        return;
      }
      window.location.assign('/admin');
    } catch {
      setErrorMessage('Network error while connecting to the server. Please try again.');
      setSubmitting(false);
    }
  }

  async function handleLoginSubmit(e: React.FormEvent) {
    e.preventDefault();
    setErrorMessage(null);
    setSubmitting(true);

    try {
      const resp = await fetch('/api/admin/auth/login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ identifier, password }),
      });
      const data = (await resp.json().catch(() => ({}))) as { ok?: boolean; error?: string };
      if (!resp.ok || !data.ok) {
        setErrorMessage(data.error || 'Invalid administrator credentials.');
        setSubmitting(false);
        return;
      }
      window.location.assign('/admin');
    } catch {
      setErrorMessage('Network error while connecting to the server. Please try again.');
      setSubmitting(false);
    }
  }

  return (
    <>
      {isFirstRunSetup && (
        <div className="mb-5 flex items-start gap-2.5 rounded-lg border border-line/10 bg-line/[0.03] p-3 text-xs text-zinc-300 leading-relaxed">
          <Sparkles className="w-4 h-4 text-crimson-400 shrink-0 mt-0.5" />
          <span>
            No administrator account exists yet and{' '}
            <code className="font-mono text-crimson-300">ADMIN_BOOTSTRAP_PASSWORD</code> is not
            configured. Create your initial administrator password below (this setup locks
            permanently once claimed).
          </span>
        </div>
      )}

      {errorMessage && (
        <div
          role="alert"
          className="mb-5 flex items-start gap-2.5 rounded-lg border border-cherry/50 bg-crimson-950/80 p-3 text-xs text-crimson-300"
        >
          <AlertTriangle className="w-4 h-4 text-crimson-400 shrink-0 mt-0.5" />
          <span>{errorMessage}</span>
        </div>
      )}

      {isFirstRunSetup ? (
        <form onSubmit={handleSetupSubmit} className="space-y-4">
          <div>
            <label
              htmlFor="setup-name"
              className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
            >
              Full Name
            </label>
            <div className="relative">
              <UserCheck className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                id="setup-name"
                name="name"
                type="text"
                required
                minLength={2}
                maxLength={100}
                value={name}
                onChange={(e) => setName(e.target.value)}
                className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label
                htmlFor="setup-username"
                className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
              >
                Username
              </label>
              <div className="relative">
                <User className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  id="setup-username"
                  name="username"
                  type="text"
                  autoComplete="username"
                  required
                  minLength={3}
                  maxLength={60}
                  value={username}
                  onChange={(e) => setUsername(e.target.value)}
                  className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
                />
              </div>
            </div>

            <div>
              <label
                htmlFor="setup-email"
                className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
              >
                Email
              </label>
              <div className="relative">
                <Mail className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  id="setup-email"
                  name="email"
                  type="email"
                  autoComplete="email"
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
                />
              </div>
            </div>
          </div>

          <div>
            <label
              htmlFor="setup-password"
              className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
            >
              Password (min 12 chars)
            </label>
            <div className="relative">
              <KeyRound className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                id="setup-password"
                name="password"
                type="password"
                autoComplete="new-password"
                required
                minLength={12}
                maxLength={128}
                placeholder="At least 12 characters"
                value={setupPassword}
                onChange={(e) => setSetupPassword(e.target.value)}
                className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
              />
            </div>
          </div>

          <div>
            <label
              htmlFor="setup-confirm-password"
              className="block text-xs font-mono text-zinc-400 uppercase tracking-wider mb-1.5"
            >
              Confirm Password
            </label>
            <div className="relative">
              <KeyRound className="w-4 h-4 text-zinc-500 absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                id="setup-confirm-password"
                name="confirmPassword"
                type="password"
                autoComplete="new-password"
                required
                minLength={12}
                maxLength={128}
                placeholder="Repeat password"
                value={confirmPassword}
                onChange={(e) => setConfirmPassword(e.target.value)}
                className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
              />
            </div>
          </div>

          <button
            type="submit"
            disabled={submitting}
            className="w-full mt-2 py-2.5 px-4 rounded-lg bg-cherry hover:bg-cherry-dark disabled:opacity-60 text-white font-mono text-xs font-medium uppercase tracking-wider transition-all duration-200 flex items-center justify-center gap-2 cursor-pointer shadow-[0_0_25px_color-mix(in_srgb,var(--accent)_30%,transparent)]"
          >
            {submitting ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <Shield className="w-4 h-4" />
            )}
            <span>{submitting ? 'Creating Account...' : 'Create Admin & Enter CMS'}</span>
          </button>
        </form>
      ) : (
        <form onSubmit={handleLoginSubmit} className="space-y-4">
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
                value={identifier}
                onChange={(e) => setIdentifier(e.target.value)}
                className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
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
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className="w-full bg-ink-850 border border-line/10 rounded-lg pl-9 pr-3 py-2 text-sm text-bone-pure placeholder-zinc-600 focus:outline-none focus:border-cherry transition-colors font-mono"
              />
            </div>
          </div>

          <button
            type="submit"
            disabled={submitting}
            className="w-full mt-2 py-2.5 px-4 rounded-lg bg-cherry hover:bg-cherry-dark disabled:opacity-60 text-white font-mono text-xs font-medium uppercase tracking-wider transition-all duration-200 flex items-center justify-center gap-2 cursor-pointer shadow-[0_0_25px_color-mix(in_srgb,var(--accent)_30%,transparent)]"
          >
            {submitting ? (
              <Loader2 className="w-4 h-4 animate-spin" />
            ) : (
              <LogIn className="w-4 h-4" />
            )}
            <span>{submitting ? 'Signing In...' : 'Sign In to CMS'}</span>
          </button>
        </form>
      )}
    </>
  );
}
