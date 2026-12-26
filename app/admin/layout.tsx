import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'Admin CMS',
  robots: { index: false, follow: false },
};

export default function AdminRootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <div className="theme-dark min-h-screen bg-ink-950 text-bone-pure font-sans antialiased selection:bg-cherry/35">
      {children}
    </div>
  );
}
