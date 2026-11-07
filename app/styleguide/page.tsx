import { notFound } from 'next/navigation';
import { StyleguideClient } from './StyleguideClient';

export const dynamic = 'force-dynamic';

export default function StyleguidePage() {
  if (process.env.NODE_ENV === 'production' && process.env.APP_ENV !== 'development') {
    notFound();
  }

  return <StyleguideClient />;
}
