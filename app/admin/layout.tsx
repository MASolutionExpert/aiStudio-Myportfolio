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
    <div className="min-h-screen bg-[#050505] text-[#FAFAFA] font-sans antialiased selection:bg-[#B3264A]/35">
      {children}
    </div>
  );
}
