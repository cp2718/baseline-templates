#!/usr/bin/env node
import fs from 'node:fs/promises'
import path from 'node:path'

const projectRoot = process.cwd()
const lockFilePath = path.join(projectRoot, 'package-lock.json')

const blockedPackageVersions = new Map([
  ['axios', new Set(['1.14.1', '0.30.4'])],
  ['plain-crypto-js', new Set(['4.2.1'])],
])

const blockedIndicators = [
  'sfrclak.com',
  '142.11.206.73',
  'com.apple.act.mond',
  '/tmp/ld.py',
  '6202033.vbs',
  '6202033.ps1',
]

function findPackageVersionIssues(lockJson) {
  const issues = []
  const packages = lockJson?.packages
  if (!packages || typeof packages !== 'object') return issues

  for (const [pkgPath, entry] of Object.entries(packages)) {
    if (!pkgPath.startsWith('node_modules/')) continue
    if (!entry || typeof entry !== 'object') continue
    const name = pkgPath.slice('node_modules/'.length)
    const version = typeof entry.version === 'string' ? entry.version : null
    if (!version) continue
    const blockedVersions = blockedPackageVersions.get(name)
    if (blockedVersions?.has(version)) {
      issues.push(`Blocked dependency detected: ${name}@${version} (${pkgPath})`)
    }
  }
  return issues
}

function findIndicatorIssues(rawText) {
  const issues = []
  const lower = rawText.toLowerCase()
  for (const indicator of blockedIndicators) {
    if (lower.includes(indicator.toLowerCase())) {
      issues.push(`Blocked indicator detected in package-lock.json: ${indicator}`)
    }
  }
  return issues
}

async function main() {
  let lockText
  try {
    lockText = await fs.readFile(lockFilePath, 'utf8')
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error)
    console.error(`[security] Failed to read package-lock.json: ${message}`)
    process.exit(2)
  }

  let lockJson
  try {
    lockJson = JSON.parse(lockText)
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error)
    console.error(`[security] package-lock.json is not valid JSON: ${message}`)
    process.exit(2)
  }

  const issues = [
    ...findPackageVersionIssues(lockJson),
    ...findIndicatorIssues(lockText),
  ]

  if (issues.length > 0) {
    console.error('[security] Supply-chain IOC check failed:')
    for (const issue of issues) {
      console.error(`- ${issue}`)
    }
    process.exit(1)
  }

  console.log('[security] Supply-chain IOC check passed.')
}

main()
