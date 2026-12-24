'use client';

import { usePathname } from 'next/navigation';

/** The admin panel has its own header, so the public site's header and footer stay out of it. */
export function PublicChrome({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  return pathname === '/admin' || pathname.startsWith('/admin/') ? null : <>{children}</>;
}
