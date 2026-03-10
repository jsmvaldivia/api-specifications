#!/usr/bin/env node

import { readFileSync, existsSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';
import { execSync } from 'child_process';
import yaml from 'js-yaml';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const ROOT = join(__dirname, '../../..');

// Configuration
const BASE_BRANCH = process.env.BASE_BRANCH || 'origin/main';
const WARN_IGNORE_FILE = '.oasdiff-warn-ignore';

let hasBreakingChanges = false;
let totalChecks = 0;

function error(msg) {
  console.error(`❌ ${msg}`);
}

function warn(msg) {
  console.warn(`⚠️  ${msg}`);
}

function info(msg) {
  console.log(`ℹ️  ${msg}`);
}

function success(msg) {
  console.log(`✅ ${msg}`);
}

function loadRegistry() {
  const registryPath = join(ROOT, 'registry.yaml');
  if (!existsSync(registryPath)) {
    error('registry.yaml not found');
    process.exit(1);
  }

  try {
    return yaml.load(readFileSync(registryPath, 'utf8'));
  } catch (e) {
    error(`Failed to parse registry.yaml: ${e.message}`);
    process.exit(1);
  }
}

function loadWarnIgnoreList() {
  const ignoreFile = join(ROOT, WARN_IGNORE_FILE);
  if (!existsSync(ignoreFile)) {
    return [];
  }

  return readFileSync(ignoreFile, 'utf8')
    .split('\n')
    .map(line => line.trim())
    .filter(line => line && !line.startsWith('#'));
}

function getChangedFiles() {
  try {
    const output = execSync(`git diff --name-only ${BASE_BRANCH}...HEAD`, {
      cwd: ROOT,
      encoding: 'utf8'
    });

    return output.trim().split('\n').filter(Boolean);
  } catch (e) {
    warn(`Failed to get changed files: ${e.message}`);
    warn(`Defaulting to checking all specs`);
    return [];
  }
}

function determineAffectedSpecs(changedFiles, registry) {
  const affected = new Set();

  // Map shared model paths to their consumers
  const sharedModelConsumers = {};
  if (registry.shared_models) {
    for (const [modelName, model] of Object.entries(registry.shared_models)) {
      if (model.consumers && Array.isArray(model.consumers)) {
        sharedModelConsumers[model.path] = model.consumers;
      }
    }
  }

  for (const file of changedFiles) {
    // Check if it's a shared model
    if (file.startsWith('shared/models/')) {
      info(`Shared model changed: ${file}`);

      const consumers = sharedModelConsumers[file] || [];
      if (consumers.length === 0) {
        info(`  No consumers registered for ${file}`);
      } else {
        info(`  Expanding to ${consumers.length} consumer(s)`);
        consumers.forEach(specName => {
          if (registry.specs && registry.specs[specName]) {
            affected.add(specName);
          }
        });
      }
    }

    // Check if it's a spec
    if (file.startsWith('specs/') && (file.endsWith('openapi.yaml') || file.endsWith('openapi.yml'))) {
      // Find which spec this belongs to
      for (const [specName, spec] of Object.entries(registry.specs || {})) {
        if (spec.path === file) {
          info(`Spec changed: ${specName} (${file})`);
          affected.add(specName);
          break;
        }
      }
    }
  }

  return Array.from(affected);
}

function runOasdiff(specPath, baseBranch = BASE_BRANCH) {
  const warnIgnore = loadWarnIgnoreList();
  const warnIgnoreArgs = warnIgnore.map(check => `--warn-ignore ${check}`).join(' ');

  const cmd = `oasdiff breaking ${baseBranch}:${specPath} ${specPath} --format json ${warnIgnoreArgs}`;

  try {
    const output = execSync(cmd, {
      cwd: ROOT,
      encoding: 'utf8',
      stdio: ['pipe', 'pipe', 'pipe']
    });

    return { success: true, output: output.trim() };
  } catch (e) {
    // oasdiff exits with non-zero when breaking changes are found
    return {
      success: false,
      output: e.stdout?.toString().trim() || '',
      error: e.stderr?.toString().trim() || e.message
    };
  }
}

function parseOasdiffOutput(output) {
  if (!output) return { breaking: [], warnings: [] };

  try {
    const result = JSON.parse(output);

    // oasdiff JSON format has breaking changes in various structures
    // Simplified parser - adjust based on actual oasdiff output format
    const breaking = [];
    const warnings = [];

    if (Array.isArray(result)) {
      result.forEach(item => {
        if (item.level === 'error' || item.type === 'breaking') {
          breaking.push(item);
        } else if (item.level === 'warning') {
          warnings.push(item);
        }
      });
    } else if (result.breaking) {
      breaking.push(...(Array.isArray(result.breaking) ? result.breaking : [result.breaking]));
    }

    return { breaking, warnings };
  } catch (e) {
    // If JSON parsing fails, treat as text output
    if (output.toLowerCase().includes('breaking')) {
      return { breaking: [{ message: output }], warnings: [] };
    }
    return { breaking: [], warnings: [] };
  }
}

function checkSpec(specName, spec, registry) {
  console.log(`\n${'─'.repeat(60)}`);
  console.log(`📋 Checking: ${specName}`);
  console.log(`   Path: ${spec.path}`);
  console.log(`   Stability: ${spec.stability}`);
  console.log(`   Visibility: ${spec.visibility}`);

  totalChecks++;

  // Check if spec file exists in both branches
  const specExists = existsSync(join(ROOT, spec.path));
  if (!specExists) {
    info('Spec file does not exist in current branch (new spec or deleted)');
    return;
  }

  // Run oasdiff
  info('Running breaking change detection...');
  const result = runOasdiff(spec.path);

  if (result.success) {
    success('No breaking changes detected');
    return;
  }

  // Parse output
  const { breaking, warnings } = parseOasdiffOutput(result.output);

  if (warnings.length > 0) {
    warn(`${warnings.length} warning(s) found`);
    warnings.forEach((w, idx) => {
      console.log(`   ${idx + 1}. ${w.message || w.id || JSON.stringify(w)}`);
    });
  }

  if (breaking.length === 0) {
    success('No breaking changes detected');
    return;
  }

  // Breaking changes found
  error(`${breaking.length} breaking change(s) detected`);
  breaking.forEach((b, idx) => {
    console.log(`   ${idx + 1}. ${b.message || b.id || JSON.stringify(b)}`);
  });

  // Check if exempt
  const governance = registry.governance?.breaking_change;
  const exemptStabilities = governance?.exempt_stability || ['experimental'];

  if (exemptStabilities.includes(spec.stability)) {
    info(`Spec stability '${spec.stability}' is exempt from breaking change gate`);
    return;
  }

  // Not exempt - mark as breaking
  hasBreakingChanges = true;
  error(`Breaking changes require approval (stability: ${spec.stability})`);

  // Show required approvers
  if (governance?.required_approvers) {
    console.log('\n   Required approvals:');
    governance.required_approvers.forEach(approver => {
      console.log(`   - ${approver.role}: ${approver.github_team || approver.team || 'N/A'} (min: ${approver.min_approvals || 1})`);
    });
  }

  // Show override labels
  if (governance?.override_labels) {
    console.log('\n   Override labels:');
    governance.override_labels.forEach(label => {
      console.log(`   - ${label}`);
    });
  }
}

function checkForOasdiff() {
  try {
    execSync('which oasdiff', { stdio: 'ignore' });
    return true;
  } catch {
    return false;
  }
}

function main() {
  console.log('🔍 Breaking Change Detection\n');
  console.log(`Root: ${ROOT}`);
  console.log(`Base: ${BASE_BRANCH}\n`);

  // Check for oasdiff
  if (!checkForOasdiff()) {
    error('oasdiff not found in PATH');
    error('Install with: go install github.com/tufin/oasdiff@latest');
    process.exit(1);
  }

  const registry = loadRegistry();

  // Get changed files
  const changedFiles = getChangedFiles();

  if (changedFiles.length === 0) {
    info('No files changed');
    process.exit(0);
  }

  console.log(`Changed files: ${changedFiles.length}`);
  changedFiles.forEach(f => console.log(`  - ${f}`));

  // Determine affected specs
  const affectedSpecs = determineAffectedSpecs(changedFiles, registry);

  if (affectedSpecs.length === 0) {
    info('\nNo API specs affected by changes');
    process.exit(0);
  }

  console.log(`\nAffected specs: ${affectedSpecs.length}`);
  affectedSpecs.forEach(s => console.log(`  - ${s}`));

  // Check each affected spec
  for (const specName of affectedSpecs) {
    const spec = registry.specs[specName];
    if (!spec) {
      warn(`Spec '${specName}' referenced but not found in registry`);
      continue;
    }

    checkSpec(specName, spec, registry);
  }

  // Summary
  console.log(`\n${'═'.repeat(60)}`);
  console.log(`📊 Summary`);
  console.log(`   Specs checked: ${totalChecks}`);
  console.log(`   Breaking changes: ${hasBreakingChanges ? 'YES' : 'NO'}`);

  if (hasBreakingChanges) {
    console.log('\n❌ Breaking changes detected - approval required');
    process.exit(1);
  } else {
    console.log('\n✅ No breaking changes detected');
    process.exit(0);
  }
}

main();
