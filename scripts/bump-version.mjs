#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';

const rawVersion = process.argv[2]?.trim();
if (!rawVersion) {
  console.error('Usage: npm run release:bump -- <X.Y.Z>');
  process.exit(1);
}

const cleanVersion = rawVersion.replace(/^v/, '');
if (!/^\d+\.\d+\.\d+$/.test(cleanVersion)) {
  console.error(`Invalid SemVer version "${rawVersion}". Expected X.Y.Z (e.g. 0.3.0).`);
  process.exit(1);
}

const rootDir = process.cwd();
const pkgPath = path.join(rootDir, 'package.json');
const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
const previousVersion = pkg.version;

pkg.version = cleanVersion;
fs.writeFileSync(pkgPath, `${JSON.stringify(pkg, null, 2)}\n`, 'utf8');
console.log(`[release:bump] package.json: ${previousVersion} -> ${cleanVersion}`);

// Keep package-lock.json version synchronized cleanly
const lockPath = path.join(rootDir, 'package-lock.json');
if (fs.existsSync(lockPath)) {
  try {
    execSync('npm install --package-lock-only --ignore-scripts --no-audit --no-fund', {
      stdio: 'inherit',
    });
  } catch {
    const lock = JSON.parse(fs.readFileSync(lockPath, 'utf8'));
    lock.version = cleanVersion;
    if (lock.packages && lock.packages['']) {
      lock.packages[''].version = cleanVersion;
    }
    fs.writeFileSync(lockPath, `${JSON.stringify(lock, null, 2)}\n`, 'utf8');
  }
  console.log(`[release:bump] package-lock.json synchronized to ${cleanVersion}`);
}

const changelogPath = path.join(rootDir, 'CHANGELOG.md');
if (fs.existsSync(changelogPath)) {
  const existing = fs.readFileSync(changelogPath, 'utf8');
  if (!existing.includes(`## [${cleanVersion}]`)) {
    const today = new Date().toISOString().slice(0, 10);
    const entry = `## [${cleanVersion}] — ${today}\n### Changed\n- Release v${cleanVersion} promoted after staging QA verification.\n\n`;
    const marker = '\n## [';
    const idx = existing.indexOf(marker);
    const updated =
      idx >= 0
        ? `${existing.slice(0, idx + 1)}${entry}${existing.slice(idx + 1)}`
        : `${existing.trimEnd()}\n\n${entry}`;
    fs.writeFileSync(changelogPath, updated, 'utf8');
    console.log(`[release:bump] Added [${cleanVersion}] section to CHANGELOG.md`);
  }
}

console.log('\nNext release steps:');
console.log(`  1. Review CHANGELOG.md and run: npm run deploy:verify`);
console.log(`  2. Commit on develop: git add package.json package-lock.json CHANGELOG.md && git commit -m "chore(release): prepare v${cleanVersion}"`);
console.log(`  3. Merge develop -> main to trigger .github/workflows/release.yml (v${cleanVersion})`);
