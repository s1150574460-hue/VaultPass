#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const repoRoot = path.resolve(__dirname, '..', '..');

function readText(relPath) {
  return fs.readFileSync(path.join(repoRoot, relPath), 'utf8');
}

const failures = [];
const results = [];

function recordPass(file, detail) {
  results.push({ ok: true, file, detail });
}

function recordFail(file, detail) {
  failures.push(`${file}: ${detail}`);
  results.push({ ok: false, file, detail });
}

// 1. pubspec.yaml (source of truth)
const pubspecPath = 'pubspec.yaml';
const pubspecContent = readText(pubspecPath);
const pubspecMatch = pubspecContent.match(/^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$/m);
if (!pubspecMatch) {
  console.error(`[FAIL] ${pubspecPath}: Could not parse 'version: <ver>+<build>'`);
  process.exit(1);
}

const expectedVersion = pubspecMatch[1];
const expectedBuild = Number.parseInt(pubspecMatch[2], 10);
const expectedFull = `${expectedVersion}+${expectedBuild}`;
recordPass(pubspecPath, expectedFull);

// 2. lib/core/app_info.dart
const appInfoPath = 'lib/core/app_info.dart';
try {
  const appInfo = readText(appInfoPath);
  const verMatch = appInfo.match(/static\s+const\s+String\s+version\s*=\s*'([^']+)'\s*;/);
  const buildMatch = appInfo.match(/static\s+const\s+int\s+buildNumber\s*=\s*([0-9]+)\s*;/);
  if (!verMatch || !buildMatch) {
    recordFail(appInfoPath, 'Missing AppInfo.version or AppInfo.buildNumber');
  } else if (verMatch[1] !== expectedVersion || Number.parseInt(buildMatch[1], 10) !== expectedBuild) {
    recordFail(
      appInfoPath,
      `Found '${verMatch[1]}+${buildMatch[1]}', expected '${expectedFull}'`,
    );
  } else {
    recordPass(appInfoPath, `${verMatch[1]}+${buildMatch[1]}`);
  }
} catch (err) {
  recordFail(appInfoPath, err.message);
}

// 3. packaging/windows/vaultpass.iss
const issPath = 'packaging/windows/vaultpass.iss';
try {
  const issContent = readText(issPath);
  const issMatch = issContent.match(/^#define\s+MyAppVersion\s+"([^"]+)"/m);
  if (!issMatch) {
    recordFail(issPath, 'Missing #define MyAppVersion');
  } else if (issMatch[1] !== expectedVersion) {
    recordFail(issPath, `Found "${issMatch[1]}", expected "${expectedVersion}"`);
  } else {
    recordPass(issPath, issMatch[1]);
  }
} catch (err) {
  recordFail(issPath, err.message);
}

// 4. test/boot_session_test.dart
const bootTestPath = 'test/boot_session_test.dart';
try {
  const bootTest = readText(bootTestPath);
  const verExp = bootTest.match(/expect\(\s*AppInfo\.version\s*,\s*'([^']+)'\s*\)/);
  const buildExp = bootTest.match(/expect\(\s*AppInfo\.buildNumber\s*,\s*([0-9]+)\s*\)/);
  const fullExp = bootTest.match(/expect\(\s*AppInfo\.fullVersion\s*,\s*'([^']+)'\s*\)/);
  if (!verExp || !buildExp || !fullExp) {
    recordFail(bootTestPath, 'Missing AppInfo version expectations');
  } else if (
    verExp[1] !== expectedVersion ||
    Number.parseInt(buildExp[1], 10) !== expectedBuild ||
    fullExp[1] !== expectedFull
  ) {
    recordFail(
      bootTestPath,
      `Found (${verExp[1]}, ${buildExp[1]}, ${fullExp[1]}), expected (${expectedVersion}, ${expectedBuild}, ${expectedFull})`,
    );
  } else {
    recordPass(bootTestPath, `${verExp[1]} / ${buildExp[1]} / ${fullExp[1]}`);
  }
} catch (err) {
  recordFail(bootTestPath, err.message);
}

// 5 & 6. browser_extension/manifest.json & manifest.firefox.json
for (const manifestPath of [
  'browser_extension/manifest.json',
  'browser_extension/manifest.firefox.json',
]) {
  try {
    const parsed = JSON.parse(readText(manifestPath));
    if (parsed.version !== expectedVersion) {
      recordFail(manifestPath, `Found "${parsed.version}", expected "${expectedVersion}"`);
    } else {
      recordPass(manifestPath, parsed.version);
    }
  } catch (err) {
    recordFail(manifestPath, `Invalid JSON or read error: ${err.message}`);
  }
}

console.log(`=== Version Consistency Check (target: ${expectedFull}) ===`);
for (const r of results) {
  console.log(`${r.ok ? '[PASS]' : '[FAIL]'} ${r.file} -> ${r.detail}`);
}

if (failures.length > 0) {
  console.error(`\nVersion check failed (${failures.length} mismatch/error):`);
  for (const f of failures) {
    console.error(`  - ${f}`);
  }
  process.exit(1);
}
