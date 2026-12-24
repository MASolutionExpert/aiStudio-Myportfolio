'use client';

import React, { useState, useTransition } from 'react';
import { deleteTestimonialAction, upsertTestimonialAction, type ActionResult } from '../actions';

export interface TestimonialRow {
  id?: string;
  name: string;
  role: string;
  company: string;
  quote: string;
  quoteFa: string;
  avatarKey: string;
  order: number;
}

const FIELDS = [
  ['name', 'Name'],
  ['role', 'Role (optional)'],
  ['company', 'Company (optional)'],
  ['avatarKey', 'Photo key / URL (optional)'],
] as const;

interface Props {
  items: TestimonialRow[];
  inputClass: string;
  labelClass: string;
  notify: (result: ActionResult) => void;
}

export function TestimonialsPanel({ items, inputClass, labelClass, notify }: Props) {
  const [editing, setEditing] = useState<TestimonialRow | null>(null);
  const [isPending, startTransition] = useTransition();
  const button =
    'rounded-lg border border-white/10 px-3 py-1.5 text-xs font-mono text-zinc-300 hover:border-[#B3264A]/60 cursor-pointer disabled:opacity-50';

  const run = (action: () => Promise<ActionResult>) =>
    startTransition(async () => {
      const result = await action();
      notify(result);
      if (result.ok) setEditing(null);
    });

  const set = (patch: Partial<TestimonialRow>) => setEditing((row) => row && { ...row, ...patch });

  return (
    <div className="space-y-4 rounded-xl border border-white/10 bg-[#0A0A0A] p-6">
      <div className="flex items-center justify-between gap-4 border-b border-white/10 pb-4">
        <h2 className="text-base font-semibold">Testimonials</h2>
        <button
          type="button"
          className={button}
          onClick={() =>
            setEditing({ name: '', role: '', company: '', quote: '', quoteFa: '', avatarKey: '', order: items.length + 1 })
          }
        >
          Add testimonial
        </button>
      </div>

      {editing && (
        <form
          className="space-y-4 rounded-lg border border-[#B3264A]/40 p-4"
          onSubmit={(e) => {
            e.preventDefault();
            run(() => upsertTestimonialAction(editing));
          }}
        >
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            {FIELDS.map(([key, label]) => (
              <div key={key}>
                <label className={labelClass} htmlFor={`testimonial-${key}`}>{label}</label>
                <input
                  id={`testimonial-${key}`}
                  dir="auto"
                  required={key === 'name'}
                  className={inputClass}
                  value={editing[key]}
                  onChange={(e) => set({ [key]: e.target.value })}
                />
              </div>
            ))}
          </div>
          {([['quote', 'Quote'], ['quoteFa', 'Quote in Persian (optional)']] as const).map(([key, label]) => (
            <div key={key}>
              <label className={labelClass} htmlFor={`testimonial-${key}`}>{label}</label>
              <textarea
                id={`testimonial-${key}`}
                dir="auto"
                rows={3}
                required={key === 'quote'}
                className={inputClass}
                value={editing[key]}
                onChange={(e) => set({ [key]: e.target.value })}
              />
            </div>
          ))}
          <div className="flex gap-2">
            <button type="submit" disabled={isPending} className={`${button} bg-[#B3264A]/30`}>Save</button>
            <button type="button" className={button} onClick={() => setEditing(null)}>Cancel</button>
          </div>
        </form>
      )}

      {items.map((item) => (
        <div key={item.id} className="flex items-start justify-between gap-4 rounded-lg border border-white/10 p-4">
          <div className="min-w-0">
            <p className="text-sm font-semibold">{item.name}</p>
            <p className="truncate text-xs text-zinc-400">{item.quote}</p>
          </div>
          <div className="flex shrink-0 gap-2">
            <button type="button" className={button} onClick={() => setEditing(item)}>Edit</button>
            <button
              type="button"
              disabled={isPending}
              className={button}
              onClick={() => {
                if (window.confirm(`Delete the testimonial from ${item.name}?`)) {
                  run(() => deleteTestimonialAction(item.id!));
                }
              }}
            >
              Delete
            </button>
          </div>
        </div>
      ))}
      {items.length === 0 && <p className="text-xs text-zinc-500">No testimonials. The public site hides the carousel.</p>}
    </div>
  );
}
