import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';

const cwd = process.cwd();
const dbDir = path.resolve(cwd, 'data/database');
const storageDir = path.resolve(cwd, 'data/storage');
fs.mkdirSync(dbDir, { recursive: true });
fs.mkdirSync(storageDir, { recursive: true });

const defaultDbUrl = `file:${path.join(dbDir, 'portfolio.sqlite')}`;
let dbUrl = process.env.DATABASE_URL?.trim() || defaultDbUrl;

if (!dbUrl.startsWith('file:')) {
  dbUrl = defaultDbUrl;
} else {
  const withoutScheme = dbUrl.slice('file:'.length);
  const queryIdx = withoutScheme.indexOf('?');
  const filePart = queryIdx >= 0 ? withoutScheme.slice(0, queryIdx) : withoutScheme;
  const queryPart = queryIdx >= 0 ? withoutScheme.slice(queryIdx) : '';
  if (!filePart) {
    dbUrl = defaultDbUrl;
  } else if (filePart !== ':memory:' && !path.isAbsolute(filePart)) {
    dbUrl = `file:${path.resolve(cwd, filePart)}${queryPart}`;
  }
}

const env = { ...process.env, DATABASE_URL: dbUrl };

const prismaBin = path.resolve(cwd, 'node_modules/.bin/prisma');
const tsxBin = path.resolve(cwd, 'node_modules/.bin/tsx');
const prismaCmd = fs.existsSync(prismaBin) ? `"${prismaBin}"` : 'npx --no-install prisma';
const tsxCmd = fs.existsSync(tsxBin) ? `"${tsxBin}"` : 'npx --no-install tsx';

const generatedSchemaPath = path.resolve(cwd, 'node_modules/.prisma/client/schema.prisma');
const needsGenerate =
  !fs.existsSync(generatedSchemaPath) ||
  !fs.readFileSync(generatedSchemaPath, 'utf8').includes('provider = "sqlite"');

if (needsGenerate) {
  execSync(`${prismaCmd} generate`, { stdio: 'inherit', env });
}

const MAX_ATTEMPTS = 4;
for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt += 1) {
  try {
    execSync(`${prismaCmd} migrate deploy`, { stdio: 'pipe', env, encoding: 'utf8' });
    break;
  } catch (err) {
    const stderr = String(err?.stderr || '');
    const stdout = String(err?.stdout || '');
    const combined = `${stdout}\n${stderr}`;
    const isLocked = /database is locked|SQLITE_BUSY/i.test(combined);
    if (isLocked && attempt < MAX_ATTEMPTS) {
      Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 500 * attempt);
      continue;
    }
    if (stdout) process.stdout.write(stdout);
    if (stderr) process.stderr.write(stderr);
    throw err;
  }
}

const resumePath = path.join(storageDir, 'documents', 'resume-mohammadreza-alborzi.pdf');
if (!fs.existsSync(resumePath) && fs.existsSync(path.resolve(cwd, 'scripts/seed.ts'))) {
  execSync(`${tsxCmd} scripts/seed.ts`, { stdio: 'inherit', env });
}
