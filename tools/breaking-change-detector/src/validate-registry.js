#!/usr/bin/env node

import { readFileSync, existsSync, readdirSync, statSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';
import yaml from 'js-yaml';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const ROOT = join(__dirname, '../../..');

let exitCode = 0;

function error(msg) {
  console.error(`❌ ${msg}`);
  exitCode = 1;
}

function warn(msg) {
  console.warn(`⚠️  ${msg}`);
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

function validateSharedModels(registry) {
  console.log('\n📦 Validating shared models...');

  if (!registry.shared_models) {
    warn('No shared_models section found in registry');
    return;
  }

  for (const [name, model] of Object.entries(registry.shared_models)) {
    if (!model.path) {
      error(`Shared model '${name}' missing required field: path`);
      continue;
    }

    const fullPath = join(ROOT, model.path);
    if (!existsSync(fullPath)) {
      error(`Shared model '${name}' references non-existent file: ${model.path}`);
    } else {
      success(`Shared model '${name}' → ${model.path}`);
    }

    if (!model.stability) {
      error(`Shared model '${name}' missing required field: stability`);
    }

    if (!model.owners || model.owners.length === 0) {
      error(`Shared model '${name}' missing required field: owners`);
    }
  }
}

function validateSpecs(registry) {
  console.log('\n📄 Validating specs...');

  if (!registry.specs || Object.keys(registry.specs).length === 0) {
    warn('No specs registered in registry.yaml');
    return;
  }

  for (const [name, spec] of Object.entries(registry.specs)) {
    if (!spec.path) {
      error(`Spec '${name}' missing required field: path`);
      continue;
    }

    const fullPath = join(ROOT, spec.path);
    if (!existsSync(fullPath)) {
      error(`Spec '${name}' references non-existent file: ${spec.path}`);
    } else {
      success(`Spec '${name}' → ${spec.path}`);
    }

    // Validate required fields
    const required = ['service', 'stability', 'visibility', 'owners'];
    for (const field of required) {
      if (!spec[field]) {
        error(`Spec '${name}' missing required field: ${field}`);
      }
    }

    // Validate owners
    if (spec.owners && spec.owners.length > 0) {
      spec.owners.forEach((owner, idx) => {
        if (!owner.team) {
          error(`Spec '${name}' owners[${idx}] missing required field: team`);
        }
        if (!owner.slack) {
          warn(`Spec '${name}' owners[${idx}] missing recommended field: slack`);
        }
      });
    }
  }
}

function findUnregisteredSpecs(registry) {
  console.log('\n🔍 Checking for unregistered specs...');

  const specsDir = join(ROOT, 'specs');
  if (!existsSync(specsDir)) {
    warn('specs/ directory not found');
    return;
  }

  const registeredPaths = new Set();
  if (registry.specs) {
    for (const spec of Object.values(registry.specs)) {
      if (spec.path) {
        registeredPaths.add(spec.path);
      }
    }
  }

  // Find all openapi.yaml files in specs/
  function findSpecs(dir, relativePath = '') {
    const entries = readdirSync(dir);

    for (const entry of entries) {
      const fullPath = join(dir, entry);
      const relPath = relativePath ? join(relativePath, entry) : entry;

      if (entry === '.gitkeep') continue;

      if (statSync(fullPath).isDirectory()) {
        findSpecs(fullPath, relPath);
      } else if (entry === 'openapi.yaml' || entry === 'openapi.yml') {
        const specPath = join('specs', relPath);
        if (!registeredPaths.has(specPath)) {
          error(`Unregistered spec found on disk: ${specPath}`);
        }
      }
    }
  }

  try {
    findSpecs(specsDir);
  } catch (e) {
    error(`Failed to scan specs directory: ${e.message}`);
  }
}

function validateGovernance(registry) {
  console.log('\n⚖️  Validating governance rules...');

  if (!registry.governance) {
    warn('No governance section found in registry');
    return;
  }

  if (registry.governance.breaking_change) {
    const bc = registry.governance.breaking_change;

    if (!bc.required_approvers || bc.required_approvers.length === 0) {
      warn('No required_approvers defined for breaking changes');
    }

    if (!bc.exempt_stability) {
      warn('No exempt_stability list defined for breaking changes');
    }
  }

  if (registry.governance.deprecation) {
    const dep = registry.governance.deprecation;

    if (!dep.min_notice_days) {
      warn('No min_notice_days defined for deprecations');
    }
  }

  success('Governance structure validated');
}

function main() {
  console.log('🔍 Registry Validation\n');
  console.log(`Root: ${ROOT}`);

  const registry = loadRegistry();

  validateSharedModels(registry);
  validateSpecs(registry);
  findUnregisteredSpecs(registry);
  validateGovernance(registry);

  console.log('\n' + '─'.repeat(50));

  if (exitCode === 0) {
    console.log('✅ Registry validation passed');
  } else {
    console.log('❌ Registry validation failed');
  }

  process.exit(exitCode);
}

main();
