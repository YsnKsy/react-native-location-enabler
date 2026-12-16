#!/usr/bin/env node
// Checks the Claude Code configuration of the repository (.claude/):
//  - every agent and skill has valid frontmatter (name, description);
//  - every reviewer the Review routing table names exists as an agent;
//  - every hook command in .claude/settings.json exists and is executable;
//  - every hook script passes `bash -n` and uses no bash 4 feature (macOS
//    ships bash 3.2): mapfile, readarray, associative arrays, ${x,,}/${x^^}.
// With --route: reads changed paths on stdin (one per line) and prints the
// reviewers the routing table selects, one per line.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const root = process.cwd();
const claudeDir = path.join(root, '.claude');
const agentsDir = path.join(claudeDir, 'agents');
const skillsDir = path.join(claudeDir, 'skills');
const hooksDir = path.join(claudeDir, 'hooks');
const errors = [];
const rel = (file) => path.relative(root, file);

function readFrontmatter(file) {
  const text = fs.readFileSync(file, 'utf8');
  if (!text.startsWith('---\n')) {
    errors.push(`${rel(file)}: missing frontmatter`);
    return {};
  }
  const end = text.indexOf('\n---\n', 4);
  if (end === -1) {
    errors.push(`${rel(file)}: unterminated frontmatter`);
    return {};
  }
  const fields = {};
  for (const line of text.slice(4, end).split('\n')) {
    const match = /^([A-Za-z][A-Za-z-]*):\s*(.*)$/.exec(line);
    if (match) {
      let value = match[2].trim();
      if (/^(["']).*\1$/.test(value)) value = value.slice(1, -1);
      fields[match[1]] = value;
    } else if (line.trim()) {
      errors.push(`${rel(file)}: invalid frontmatter line: ${line}`);
    }
  }
  return fields;
}

function globToRegExp(glob) {
  let source = '';
  for (let i = 0; i < glob.length; i++) {
    const char = glob[i];
    if (char === '*' && glob[i + 1] === '*') {
      if (glob[i + 2] === '/') {
        source += '(?:.*/)?';
        i += 2;
      } else {
        source += '.*';
        i += 1;
      }
    } else if (char === '*') {
      source += '[^/]*';
    } else {
      source += char.replace(/[.+?^${}()|[\]\\]/g, '\\$&');
    }
  }
  return new RegExp(`^${source}$`);
}

const backticked = (cell) =>
  [...cell.matchAll(/`([^`]+)`/g)].map((match) => match[1]);

// Rows of the "Review routing" table: paths (column 2) → reviewers (column 3).
function readRouting() {
  const file = path.join(skillsDir, 'README.md');
  const text = fs.readFileSync(file, 'utf8');
  const start = text.indexOf('## Review routing');
  if (start === -1) {
    errors.push(`${rel(file)}: no "## Review routing" section`);
    return [];
  }
  const rows = [];
  for (const line of text.slice(start).split('\n')) {
    if (!line.startsWith('|') || /^\|\s*-/.test(line)) continue;
    const cells = line.split('|').slice(1, -1).map((cell) => cell.trim());
    if (cells[0] === 'Change') continue;
    if (cells.length < 4) continue;
    rows.push({
      change: cells[0],
      paths: backticked(cells[1]).map(globToRegExp),
      reviewers: backticked(cells[2]),
      alsoWhen: backticked(cells[3]).filter((name) => /-(reviewer|checker)$/.test(name)),
    });
  }
  if (rows.length === 0) errors.push(`${rel(file)}: empty routing table`);
  return rows;
}

if (process.argv.includes('--route')) {
  const rows = readRouting();
  const changed = fs
    .readFileSync(0, 'utf8')
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean);
  const selected = new Set();
  for (const row of rows) {
    if (changed.some((file) => row.paths.some((re) => re.test(file)))) {
      row.reviewers.forEach((name) => selected.add(name));
    }
  }
  for (const name of [...selected].sort()) console.log(name);
  process.exit(0);
}

// Agents.
const agents = new Set();
for (const entry of fs.readdirSync(agentsDir)) {
  if (!entry.endsWith('.md')) continue;
  const file = path.join(agentsDir, entry);
  const fields = readFrontmatter(file);
  if (!fields.name) errors.push(`${rel(file)}: no name`);
  if (!fields.description) errors.push(`${rel(file)}: no description`);
  if (fields.name && fields.name !== entry.slice(0, -3)) {
    errors.push(`${rel(file)}: name "${fields.name}" ≠ file name`);
  }
  agents.add(fields.name);
}

// Skills.
for (const entry of fs.readdirSync(skillsDir, { withFileTypes: true })) {
  if (!entry.isDirectory()) continue;
  const file = path.join(skillsDir, entry.name, 'SKILL.md');
  if (!fs.existsSync(file)) {
    errors.push(`${rel(path.join(skillsDir, entry.name))}: no SKILL.md`);
    continue;
  }
  const fields = readFrontmatter(file);
  if (fields.name !== entry.name) {
    errors.push(`${rel(file)}: name "${fields.name}" ≠ directory name`);
  }
  if (!fields.description) errors.push(`${rel(file)}: no description`);
}

// Routing table → agents.
for (const row of readRouting()) {
  for (const name of [...row.reviewers, ...row.alsoWhen]) {
    if (!agents.has(name)) {
      errors.push(`routing row "${row.change}": unknown agent ${name}`);
    }
  }
}

// Hook commands of settings.json.
const settings = JSON.parse(
  fs.readFileSync(path.join(claudeDir, 'settings.json'), 'utf8')
);
for (const groups of Object.values(settings.hooks ?? {})) {
  for (const group of groups) {
    for (const hook of group.hooks ?? []) {
      const match = /\.claude\/hooks\/([A-Za-z0-9_.-]+)/.exec(hook.command ?? '');
      if (!match) continue;
      const file = path.join(hooksDir, match[1]);
      if (!fs.existsSync(file)) {
        errors.push(`settings.json: hook ${match[1]} does not exist`);
      } else if (!(fs.statSync(file).mode & 0o111)) {
        errors.push(`${rel(file)}: not executable (chmod +x)`);
      }
    }
  }
}

// Hook scripts: syntax and bash 3.2.
const bash4 = [
  [/\bmapfile\b|\breadarray\b/, 'mapfile/readarray'],
  [/\bdeclare\s+-A\b|\blocal\s+-A\b/, 'associative array'],
  [/\$\{[A-Za-z_][A-Za-z0-9_]*(,,|\^\^)\}/, 'case conversion ${x,,}/${x^^}'],
];
for (const entry of fs.readdirSync(hooksDir)) {
  if (!entry.endsWith('.sh')) continue;
  const file = path.join(hooksDir, entry);
  try {
    execFileSync('bash', ['-n', file], { stdio: 'pipe' });
  } catch (error) {
    errors.push(`${rel(file)}: bash -n: ${String(error.stderr).trim()}`);
  }
  const code = fs
    .readFileSync(file, 'utf8')
    .split('\n')
    .filter((line) => !/^\s*#/.test(line))
    .join('\n');
  for (const [re, what] of bash4) {
    if (re.test(code)) errors.push(`${rel(file)}: uses ${what} (bash 4+)`);
  }
}

if (errors.length > 0) {
  console.error(errors.map((error) => `✗ ${error}`).join('\n'));
  process.exit(1);
}
console.log(
  `✓ .claude: ${agents.size} agents, skills, routing table and hooks are consistent`
);
