import type { BudgetBucket } from '.';

export const BUDGET_LABELS: Record<BudgetBucket, { en: string; fa: string }> = {
  UNDER_5K: { en: '< $5,000 (Advisory / Audit)', fa: 'کمتر از ۵ هزار دلار (مشاوره و ممیزی)' },
  K5_15: { en: '$5,000 – $15,000 (Focused Sprint)', fa: '۵ تا ۱۵ هزار دلار (اسپرینت متمرکز)' },
  K15_50: { en: '$15,000 – $50,000 (Core Platform Deliverable)', fa: '۱۵ تا ۵۰ هزار دلار (تحویل سامانه اصلی)' },
  K50_PLUS: { en: '$50,000+ (Fractional CTO / Enterprise Architecture)', fa: 'بیش از ۵۰ هزار دلار (رهبری فنی سازمانی)' },
  UNSURE: { en: 'Scope Exploratory / Flexible', fa: 'تعیین محدوده در جلسه بررسی' },
};

export const PROJECT_TYPES = [
  'High-Scale Backend & API',
  'Real-Time Web Application (Next.js)',
  'Distributed Systems & Event Pipelines',
  'Cloud Cost & Performance Optimization',
  'Architecture Audit & Triage',
  'Other / Custom Inquiry',
] as const;

