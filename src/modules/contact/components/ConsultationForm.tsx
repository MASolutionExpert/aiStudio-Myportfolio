'use client';

import React, { useState } from 'react';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { motion } from 'motion/react';
import {
  Check,
  Copy,
  AlertCircle,
  Loader2,
  ArrowRight,
  Shield,
  CheckCircle2,
} from 'lucide-react';
import {
  consultationFormSchema,
  ConsultationFormData,
  BUDGET_LABELS,
  BudgetBucket,
  PROJECT_TYPES,
} from '../schemas';
import { submitConsultationRequest } from '../actions';

export function ConsultationForm() {
  const [serverError, setServerError] = useState<{ en: string; fa?: string } | null>(null);
  const [submittedCode, setSubmittedCode] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors, isSubmitting },
  } = useForm<ConsultationFormData>({
    resolver: zodResolver(consultationFormSchema),
    defaultValues: {
      name: '',
      email: '',
      company: '',
      budget: 'K15_50',
      projectType: PROJECT_TYPES[0],
      message: '',
      consent: false,
      honeypot: '',
    },
  });

  const onSubmit = async (values: ConsultationFormData) => {
    setServerError(null);
    try {
      const result = await submitConsultationRequest(values);
      if (result.success && result.code) {
        setSubmittedCode(result.code);
        reset();
      } else if (result.error) {
        setServerError(result.error);
      }
    } catch {
      setServerError({
        en: 'A network transmission failure occurred. Please retry.',
        fa: 'خطا در ارسال اطلاعات. لطفاً دوباره تلاش فرمایید.',
      });
    }
  };

  const handleCopyCode = async () => {
    if (!submittedCode) return;
    try {
      await navigator.clipboard.writeText(submittedCode);
      setCopied(true);
      setTimeout(() => setCopied(false), 2500);
    } catch {
      //
    }
  };

  const handleResetForm = () => {
    setSubmittedCode(null);
    setServerError(null);
  };

  return (
    <div className="relative rounded-3xl border border-hairline bg-ink-950/70 p-6 sm:p-10 shadow-[0_0_60px_rgba(0,0,0,0.6)] backdrop-blur-xl">
      {submittedCode ? (
        <motion.div
          initial={{ opacity: 0, scale: 0.95 }}
          animate={{ opacity: 1, scale: 1 }}
          transition={{ duration: 0.4, ease: [0.16, 1, 0.3, 1] }}
          className="flex flex-col items-center text-center gap-6 py-8"
        >
          <div className="flex h-16 w-16 items-center justify-center rounded-2xl border border-emerald-500/40 bg-ink-900 shadow-[0_0_30px_rgba(16,185,129,0.2)]">
            <CheckCircle2 className="h-8 w-8 text-emerald-400" />
          </div>

          <div className="flex flex-col gap-2 max-w-md">
            <span className="font-mono text-[10px] uppercase tracking-[0.3em] text-emerald-400">
              TRANSMISSION SUCCESSFUL
            </span>
            <h2 className="font-display text-2xl font-bold text-bone">
              Consultation Dispatched
            </h2>
            <p className="text-xs text-muted leading-relaxed">
              Your inquiry has been encrypted and routed directly to Mohammadreza Alborzi. Guaranteed review and response within 48 business hours.
            </p>
            <p dir="rtl" className="text-xs text-bone/70 font-sans leading-relaxed mt-1" style={{ unicodeBidi: 'isolate' }}>
              درخواست شما با موفقیت ثبت گردید و ظرف حداکثر ۴۸ ساعت کاری بررسی و پاسخ داده خواهد شد.
            </p>
          </div>

          <div className="flex flex-col items-center gap-2 rounded-2xl border border-hairline bg-ink-900/90 p-4 w-full max-w-sm">
            <span className="font-mono text-[10px] uppercase text-muted tracking-widest">
              INQUIRY REFERENCE CODE
            </span>
            <div className="flex items-center gap-3">
              <span className="font-mono text-lg font-black tracking-widest text-crimson-400">
                {submittedCode}
              </span>
              <button
                type="button"
                onClick={handleCopyCode}
                data-cursor="link"
                title="Copy reference code"
                className="flex h-8 w-8 items-center justify-center rounded-lg border border-hairline bg-ink-950 text-muted hover:text-bone transition-colors active:scale-[0.97]"
              >
                {copied ? <Check className="h-4 w-4 text-emerald-400" /> : <Copy className="h-4 w-4" />}
              </button>
            </div>
            {copied && (
              <span className="font-mono text-[10px] text-emerald-400">
                Copied to clipboard
              </span>
            )}
          </div>

          <button
            type="button"
            onClick={handleResetForm}
            data-cursor="link"
            className="mt-2 inline-flex items-center gap-2 rounded-full border border-hairline bg-ink-900 px-6 py-3 font-mono text-xs uppercase tracking-wider text-bone hover:border-crimson-500 hover:text-white transition-all active:scale-[0.97]"
          >
            <span>Submit Another Inquiry</span>
          </button>
        </motion.div>
      ) : (
        <form
          key="contact-form"
          onSubmit={handleSubmit(onSubmit)}
          noValidate
          className="flex flex-col gap-6"
        >
          {serverError && (
            <div className="rounded-xl border border-crimson-500/50 bg-crimson-950/30 p-4 flex items-start gap-3 text-sm text-bone">
              <AlertCircle className="h-5 w-5 text-crimson-400 shrink-0 mt-0.5" />
              <div className="flex flex-col gap-1">
                <p className="font-semibold text-crimson-300">{serverError.en}</p>
                {serverError.fa && (
                  <p dir="rtl" className="text-xs text-bone/80 font-sans" style={{ unicodeBidi: 'isolate' }}>
                    {serverError.fa}
                  </p>
                )}
              </div>
            </div>
          )}

          {/* Honeypot hidden input */}
          <input
            type="text"
            {...register('honeypot')}
            tabIndex={-1}
            autoComplete="off"
            style={{ display: 'none' }}
            aria-hidden="true"
          />

          {/* Row 1: Name and Email */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-6">
            <div className="flex flex-col gap-1.5">
              <label htmlFor="name" className="font-mono text-xs uppercase tracking-wider text-bone/90">
                Full Name *
              </label>
              <input
                id="name"
                type="text"
                placeholder="Elena Rostova"
                {...register('name')}
                className="w-full rounded-xl border border-hairline bg-ink-900 px-4 py-3 text-sm text-bone placeholder:text-muted/40 focus:border-crimson-500 focus:outline-none focus:ring-1 focus:ring-crimson-500 transition-colors"
              />
              <span dir="rtl" className="text-[11px] text-muted/70 font-sans" style={{ unicodeBidi: 'isolate' }}>
                نام و نام خانوادگی
              </span>
              {errors.name && (
                <span className="font-mono text-[11px] text-crimson-400">{errors.name.message}</span>
              )}
            </div>

            <div className="flex flex-col gap-1.5">
              <label htmlFor="email" className="font-mono text-xs uppercase tracking-wider text-bone/90">
                Corporate Email *
              </label>
              <input
                id="email"
                type="email"
                placeholder="elena@company.com"
                {...register('email')}
                className="w-full rounded-xl border border-hairline bg-ink-900 px-4 py-3 text-sm text-bone placeholder:text-muted/40 focus:border-crimson-500 focus:outline-none focus:ring-1 focus:ring-crimson-500 transition-colors font-mono"
              />
              <span dir="rtl" className="text-[11px] text-muted/70 font-sans" style={{ unicodeBidi: 'isolate' }}>
                ایمیل سازمانی یا تجاری
              </span>
              {errors.email && (
                <span className="font-mono text-[11px] text-crimson-400">{errors.email.message}</span>
              )}
            </div>
          </div>

          {/* Row 2: Company and Project Type */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-6">
            <div className="flex flex-col gap-1.5">
              <label htmlFor="company" className="font-mono text-xs uppercase tracking-wider text-bone/90">
                Company / Organization
              </label>
              <input
                id="company"
                type="text"
                placeholder="DataSphere Global (Optional)"
                {...register('company')}
                className="w-full rounded-xl border border-hairline bg-ink-900 px-4 py-3 text-sm text-bone placeholder:text-muted/40 focus:border-crimson-500 focus:outline-none focus:ring-1 focus:ring-crimson-500 transition-colors"
              />
              <span dir="rtl" className="text-[11px] text-muted/70 font-sans" style={{ unicodeBidi: 'isolate' }}>
                نام سازمان یا استارتاپ (اختیاری)
              </span>
              {errors.company && (
                <span className="font-mono text-[11px] text-crimson-400">{errors.company.message}</span>
              )}
            </div>

            <div className="flex flex-col gap-1.5">
              <label htmlFor="projectType" className="font-mono text-xs uppercase tracking-wider text-bone/90">
                Technical Category *
              </label>
              <select
                id="projectType"
                {...register('projectType')}
                className="w-full rounded-xl border border-hairline bg-ink-900 px-4 py-3 text-sm text-bone focus:border-crimson-500 focus:outline-none focus:ring-1 focus:ring-crimson-500 transition-colors"
              >
                {PROJECT_TYPES.map((type) => (
                  <option key={type} value={type} className="bg-ink-950 text-bone">
                    {type}
                  </option>
                ))}
              </select>
              <span dir="rtl" className="text-[11px] text-muted/70 font-sans" style={{ unicodeBidi: 'isolate' }}>
                دسته‌بندی فنی پروژه
              </span>
            </div>
          </div>

          {/* Row 3: Budget Bracket */}
          <div className="flex flex-col gap-1.5">
            <label htmlFor="budget" className="font-mono text-xs uppercase tracking-wider text-bone/90">
              Engagement Budget Bracket *
            </label>
            <select
              id="budget"
              {...register('budget')}
              className="w-full rounded-xl border border-hairline bg-ink-900 px-4 py-3 text-sm text-bone focus:border-crimson-500 focus:outline-none focus:ring-1 focus:ring-crimson-500 transition-colors"
            >
              {(Object.keys(BUDGET_LABELS) as BudgetBucket[]).map((key) => (
                <option key={key} value={key} className="bg-ink-950 text-bone">
                  {BUDGET_LABELS[key].en} — {BUDGET_LABELS[key].fa}
                </option>
              ))}
            </select>
            <span dir="rtl" className="text-[11px] text-muted/70 font-sans" style={{ unicodeBidi: 'isolate' }}>
              محدوده بودجه در نظر گرفته شده برای همکاری
            </span>
          </div>

          {/* Row 4: Message */}
          <div className="flex flex-col gap-1.5">
            <label htmlFor="message" className="font-mono text-xs uppercase tracking-wider text-bone/90">
              Technical Description / Scope *
            </label>
            <textarea
              id="message"
              rows={4}
              placeholder="Outline your architecture challenges, traffic requirements, or timeline objectives..."
              {...register('message')}
              className="w-full rounded-xl border border-hairline bg-ink-900 px-4 py-3 text-sm text-bone placeholder:text-muted/40 focus:border-crimson-500 focus:outline-none focus:ring-1 focus:ring-crimson-500 transition-colors leading-relaxed"
            />
            <span dir="rtl" className="text-[11px] text-muted/70 font-sans" style={{ unicodeBidi: 'isolate' }}>
              شرح نیازمندی‌های فنی، گلوگاه‌های سامانه یا اهداف مقیاس‌پذیری (حداقل ۲۰ کاراکتر)
            </span>
            {errors.message && (
              <span className="font-mono text-[11px] text-crimson-400">{errors.message.message}</span>
            )}
          </div>

          {/* Consent Checkbox */}
          <div className="flex items-start gap-3 pt-2">
            <input
              id="consent"
              type="checkbox"
              {...register('consent')}
              className="mt-1 h-4 w-4 rounded border-hairline bg-ink-900 text-crimson-500 focus:ring-crimson-500"
            />
            <label htmlFor="consent" className="text-xs text-muted leading-relaxed cursor-pointer select-none">
              I understand this submission initiates a high-scale technical consultation and agree to communication regarding this inquiry.
              <span dir="rtl" className="block text-[11px] text-muted/70 font-sans mt-0.5" style={{ unicodeBidi: 'isolate' }}>
                موافقت با ارتباط فنی و بررسی شرایط همکاری برای این پروژه
              </span>
            </label>
          </div>
          {errors.consent && (
            <span className="font-mono text-[11px] text-crimson-400">{errors.consent.message}</span>
          )}

          {/* Submit Button */}
          <button
            type="submit"
            disabled={isSubmitting}
            data-cursor="link"
            className="group relative flex w-full items-center justify-center gap-3 rounded-full border border-crimson-500/40 bg-gradient-to-r from-crimson-600 via-crimson-500 to-crimson-600 px-8 py-4 font-display text-sm sm:text-base font-bold text-white shadow-[0_0_35px_rgba(226,55,43,0.35)] transition-all duration-300 hover:shadow-[0_0_55px_rgba(226,55,43,0.6)] hover:border-crimson-400 active:scale-[0.97] disabled:opacity-60 disabled:cursor-not-allowed"
          >
            {isSubmitting ? (
              <>
                <Loader2 className="h-5 w-5 animate-spin" />
                <span>Transmitting Payload...</span>
              </>
            ) : (
              <>
                <span>Initiate Consultation</span>
                <ArrowRight className="h-4 w-4 transition-transform group-hover:translate-x-1" />
              </>
            )}
          </button>

          <div className="flex items-center justify-center gap-2 pt-1 text-[11px] font-mono text-muted/60">
            <Shield className="h-3.5 w-3.5 text-crimson-500/70" />
            <span>TLS 1.3 ENCRYPTED • ZERO PII LOGGING • 48-HOUR RESPONSE GUARANTEE</span>
          </div>
        </form>
      )}
    </div>
  );
}
