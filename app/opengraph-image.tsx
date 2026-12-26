import { ImageResponse } from 'next/og';
import { getSiteSettings } from '@/src/modules/settings/repository';
import { getAccent } from '@/src/modules/settings/themes';

export const runtime = 'nodejs';
export const dynamic = 'force-dynamic';
export const alt = 'Mohammadreza Alborzi | Senior Full-Stack Engineer';
export const size = {
  width: 1200,
  height: 630,
};
export const contentType = 'image/png';

export default async function Image() {
  const accent = getAccent((await getSiteSettings()).themeAccent);
  return new ImageResponse(
    (
      <div
        style={{
          height: '100%',
          width: '100%',
          display: 'flex',
          flexDirection: 'column',
          justifyContent: 'space-between',
          backgroundColor: '#0A0A0A',
          padding: '64px',
          position: 'relative',
          overflow: 'hidden',
          fontFamily: 'sans-serif',
        }}
      >
        {/* Ambient cherry glow circle */}
        <div
          style={{
            position: 'absolute',
            top: '-150px',
            right: '-100px',
            width: '600px',
            height: '600px',
            borderRadius: '50%',
            background: `radial-gradient(circle, ${accent.color}61 0%, rgba(10,10,10,0) 70%)`,
          }}
        />

        {/* Top bar with monogram & system badge */}
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            width: '100%',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: '20px' }}>
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                width: '64px',
                height: '64px',
                borderRadius: '16px',
                backgroundColor: '#141414',
                border: `1px solid ${accent.color}8c`,
                color: '#EDEAE6',
                fontSize: '24px',
                fontWeight: 900,
                letterSpacing: '2px',
              }}
            >
              MA
            </div>
            <div style={{ display: 'flex', flexDirection: 'column' }}>
              <span
                style={{
                  fontSize: '14px',
                  fontWeight: 700,
                  color: accent.light,
                  letterSpacing: '3px',
                  textTransform: 'uppercase',
                }}
              >
                {'// SENIOR FULL-STACK ARCHITECT'}
              </span>
              <span style={{ fontSize: '12px', color: '#9A938E', letterSpacing: '1px' }}>
                DISTRIBUTED PLATFORMS &amp; EVENT SYSTEMS
              </span>
            </div>
          </div>

          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              padding: '8px 20px',
              borderRadius: '9999px',
              border: '1px solid rgba(255,255,255,0.12)',
              backgroundColor: '#141414',
              color: '#EDEAE6',
              fontSize: '13px',
              fontWeight: 600,
              letterSpacing: '2px',
            }}
          >
            ALBORZI.DEV
          </div>
        </div>

        {/* Middle hero identity */}
        <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: '24px' }}>
            <h1
              style={{
                fontSize: '60px',
                fontWeight: 900,
                color: '#EDEAE6',
                letterSpacing: '-1.5px',
                margin: 0,
              }}
            >
              Mohammadreza Alborzi
            </h1>
            <span
              style={{
                fontSize: '22px',
                fontWeight: 700,
                color: accent.light,
                letterSpacing: '3px',
                textTransform: 'uppercase',
              }}
            >
              [ PRINCIPAL ENGINEER ]
            </span>
          </div>

          <p
            style={{
              fontSize: '26px',
              color: '#9A938E',
              margin: 0,
              maxWidth: '850px',
              lineHeight: 1.4,
            }}
          >
            Engineering scalable backend architectures, distributed event streams, and award-grade frontend applications.
          </p>
        </div>

        {/* Bottom meta stats */}
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            paddingTop: '24px',
            borderTop: '1px solid rgba(255,255,255,0.1)',
            width: '100%',
          }}
        >
          <div style={{ display: 'flex', gap: '40px' }}>
            <div style={{ display: 'flex', flexDirection: 'column' }}>
              <span style={{ fontSize: '24px', fontWeight: 800, color: '#EDEAE6' }}>40M+</span>
              <span style={{ fontSize: '11px', color: '#9A938E', letterSpacing: '1px' }}>
                DAILY EVENTS
              </span>
            </div>
            <div style={{ display: 'flex', flexDirection: 'column' }}>
              <span style={{ fontSize: '24px', fontWeight: 800, color: accent.light }}>99.99%</span>
              <span style={{ fontSize: '11px', color: '#9A938E', letterSpacing: '1px' }}>
                AVAILABILITY SLA
              </span>
            </div>
            <div style={{ display: 'flex', flexDirection: 'column' }}>
              <span style={{ fontSize: '24px', fontWeight: 800, color: '#EDEAE6' }}>12+ YRS</span>
              <span style={{ fontSize: '11px', color: '#9A938E', letterSpacing: '1px' }}>
                ENGINEERING
              </span>
            </div>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div
              style={{
                width: '10px',
                height: '10px',
                borderRadius: '50%',
                backgroundColor: '#10B981',
              }}
            />
            <span style={{ fontSize: '13px', color: '#EDEAE6', fontWeight: 600 }}>
              Available for Principal Contracts
            </span>
          </div>
        </div>
      </div>
    ),
    {
      ...size,
    }
  );
}
