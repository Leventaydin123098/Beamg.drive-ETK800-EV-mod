import fs from 'node:fs';
import path from 'node:path';

const PROJECT_ROOT = 'C:\\Users\\Levent\\.gemini\\antigravity\\scratch\\etk800_ev';
const SRC_DIR = path.join(PROJECT_ROOT, 'src');
const DOCS_DIR = path.join(PROJECT_ROOT, 'docs');
const SCRIPTS_DIR = path.join(PROJECT_ROOT, 'scripts');
const PERSONAL_DIR = path.join(PROJECT_ROOT, 'personal');
const REPORT_PATH = path.join(DOCS_DIR, 'validation', 'local_validation_latest.json');
const STRICT_THUMBS =
  process.argv.includes('--strict-thumbs') ||
  process.argv.includes('--release') ||
  process.env.VALIDATE_STRICT_THUMBS === '1';

const TEXT_EXTENSIONS = new Set([
  '.jbeam',
  '.json',
  '.pc',
  '.lua',
  '.dae',
  '.html',
  '.js',
  '.css',
  '.svg',
  '.md',
  '.mjs',
  '.ps1',
  '.py',
  '.txt',
  '.xml',
]);

const FORBIDDEN_VANILLA_BASENAMES = new Set([
  'etk800.jbeam',
  'etk800_body_sedan.jbeam',
  'etk800_body_wagon.jbeam',
  'etk800_suspension_f.jbeam',
  'etk800_suspension_r.jbeam',
  'etk800_fueltank.jbeam',
  'etk800_differential_f.jbeam',
  'etk800_differential_r.jbeam',
  'gauges_screen.html',
]);

const SKIP_DIRS = new Set(['node_modules', '.git', 'backups', 'tools']);

const utf8Decoder = new TextDecoder('utf-8', { fatal: true });

function walkFiles(dirPath, outList = []) {
  if (!fs.existsSync(dirPath)) return outList;
  const entries = fs.readdirSync(dirPath, { withFileTypes: true });
  for (const entry of entries) {
    if (entry.isDirectory()) {
      if (SKIP_DIRS.has(entry.name)) continue;
      walkFiles(path.join(dirPath, entry.name), outList);
    } else if (entry.isFile()) {
      outList.push(path.join(dirPath, entry.name));
    }
  }
  return outList;
}

function toRel(absPath) {
  return path.relative(PROJECT_ROOT, absPath).replace(/\\/g, '/');
}

function checkUtf8NoBom(filePath, errors) {
  const buf = fs.readFileSync(filePath);
  if (buf.length >= 3 && buf[0] === 0xef && buf[1] === 0xbb && buf[2] === 0xbf) {
    errors.push(`BOM_DETECTED: ${toRel(filePath)} contains UTF-8 BOM (EF BB BF).`);
    return null;
  }
  try {
    return utf8Decoder.decode(buf);
  } catch (err) {
    errors.push(`INVALID_UTF8: ${toRel(filePath)} failed UTF-8 decode: ${err.message}`);
    return null;
  }
}

function stripCommentsAndValidateDelimiters(text, relPath, errors) {
  let inString = false;
  let escaped = false;
  let inLineComment = false;
  let inBlockComment = false;
  let braceDepth = 0;
  let bracketDepth = 0;
  let cleaned = '';

  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    const next = i + 1 < text.length ? text[i + 1] : '';

    if (inLineComment) {
      if (ch === '\n' || ch === '\r') {
        inLineComment = false;
        cleaned += ch;
      }
      continue;
    }

    if (inBlockComment) {
      if (ch === '*' && next === '/') {
        inBlockComment = false;
        i++;
      } else if (ch === '\n' || ch === '\r') {
        cleaned += ch;
      }
      continue;
    }

    if (inString) {
      cleaned += ch;
      if (escaped) {
        escaped = false;
      } else if (ch === '\\') {
        escaped = true;
      } else if (ch === '"') {
        inString = false;
      }
      continue;
    }

    if (ch === '/' && next === '/') {
      inLineComment = true;
      i++;
      continue;
    }
    if (ch === '/' && next === '*') {
      inBlockComment = true;
      i++;
      continue;
    }

    cleaned += ch;

    if (ch === '"') {
      inString = true;
      continue;
    }
    if (ch === '{') braceDepth++;
    else if (ch === '}') {
      braceDepth--;
      if (braceDepth < 0) {
        errors.push(`JBEAM_SYNTAX: ${relPath} has unmatched closing '}' at char ${i}.`);
        return null;
      }
    } else if (ch === '[') bracketDepth++;
    else if (ch === ']') {
      bracketDepth--;
      if (bracketDepth < 0) {
        errors.push(`JBEAM_SYNTAX: ${relPath} has unmatched closing ']' at char ${i}.`);
        return null;
      }
    }
  }

  if (inString) {
    errors.push(`JBEAM_SYNTAX: ${relPath} has unterminated string literal.`);
    return null;
  }
  if (inBlockComment) {
    errors.push(`JBEAM_SYNTAX: ${relPath} has unterminated block comment.`);
    return null;
  }
  if (braceDepth !== 0) {
    errors.push(`JBEAM_SYNTAX: ${relPath} has unbalanced '{}' (remaining depth=${braceDepth}).`);
    return null;
  }
  if (bracketDepth !== 0) {
    errors.push(`JBEAM_SYNTAX: ${relPath} has unbalanced '[]' (remaining depth=${bracketDepth}).`);
    return null;
  }

  return cleaned;
}

function extractJbeamParts(cleanedText, rawText, relPath, partRegistry, partMeta, errors) {
  let depth = 0;
  let inString = false;
  let escaped = false;
  let lastString = null;
  let currentPartName = null;
  let currentPartStart = -1;

  for (let i = 0; i < cleanedText.length; i++) {
    const ch = cleanedText[i];

    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch === '\\') {
        escaped = true;
      } else if (ch === '"') {
        inString = false;
      } else {
        lastString += ch;
      }
      continue;
    }

    if (ch === '"') {
      inString = true;
      lastString = '';
      continue;
    }

    if (ch === '{') {
      if (depth === 1 && lastString !== null) {
        currentPartName = lastString;
        currentPartStart = i;
      }
      depth++;
    } else if (ch === '}') {
      depth--;
      if (depth === 1 && currentPartName !== null) {
        const partBody = cleanedText.slice(currentPartStart, i + 1);
        const slotMatch = partBody.match(/"slotType"\s*:\s*"([^"]+)"/);
        const slotType = slotMatch ? slotMatch[1] : null;

        if (partRegistry.has(currentPartName)) {
          errors.push(
            `DUPLICATE_JBEAM_PART: '${currentPartName}' defined in ${relPath} and ${partRegistry.get(currentPartName)}.`
          );
        } else {
          partRegistry.set(currentPartName, relPath);
          partMeta.set(currentPartName, { relPath, slotType, partBody });
        }

        if (slotType === 'etk800_wheeldata_F' || slotType === 'etk800_wheeldata_R') {
          errors.push(
            `BRK01_WHEELDATA_FORBIDDEN: Part '${currentPartName}' in ${relPath} must not override '${slotType}'.`
          );
        }

        if (/"numRays"\s*:/.test(partBody) && slotType !== 'wheel_F_5' && slotType !== 'wheel_R_5') {
          errors.push(
            `BRK01_NUMRAYS_OVERRIDE_FORBIDDEN: Part '${currentPartName}' in ${relPath} sets 'numRays' outside wheel parts.`
          );
        }

        if (slotType === 'etk_engine') {
          const hasIsolationAllowlist =
            rawText.includes('etk_engine_isolated_allowlist') ||
            /"etk800EvIsolated"\s*:\s*true/.test(partBody);
          if (!hasIsolationAllowlist) {
            errors.push(
              `PWR13_ISOLATION_VIOLATION: Part '${currentPartName}' in ${relPath} uses shared slotType 'etk_engine' without explicit isolation marker.`
            );
          }
        }

        if (/"frictionClutch"/.test(partBody)) {
          errors.push(
            `REG06_FRICTION_CLUTCH_FORBIDDEN: Part '${currentPartName}' in ${relPath} uses 'frictionClutch' which disables EV regenerative braking.`
          );
        }

        currentPartName = null;
        currentPartStart = -1;
      }
    }
  }
}

const BATTERY_TARGETS = {
  etk800_ev_battery_40_liion: { cap: 40, kg: 250, chem: 'liion' },
  etk800_ev_battery_40_solidstate: { cap: 40, kg: 115, chem: 'solidstate' },
  etk800_ev_battery_65_liion: { cap: 65, kg: 406, chem: 'liion' },
  etk800_ev_battery_65_solidstate: { cap: 65, kg: 186, chem: 'solidstate' },
  etk800_ev_battery_85_liion: { cap: 85, kg: 531, chem: 'liion' },
  etk800_ev_battery_85_solidstate: { cap: 85, kg: 243, chem: 'solidstate' },
  etk800_ev_battery_105_liion: { cap: 105, kg: 656, chem: 'liion' },
  etk800_ev_battery_105_solidstate: { cap: 105, kg: 300, chem: 'solidstate' },
};

function extractArrayBlock(partBody, keyRegex) {
  const m = keyRegex.exec(partBody);
  if (!m) return null;
  const openBracket = partBody.indexOf('[', m.index);
  if (openBracket < 0) return null;

  let depth = 0;
  let inString = false;
  let escaped = false;
  for (let i = openBracket; i < partBody.length; i++) {
    const c = partBody[i];
    if (inString) {
      if (escaped) escaped = false;
      else if (c === '\\') escaped = true;
      else if (c === '"') inString = false;
      continue;
    }
    if (c === '"') {
      inString = true;
      continue;
    }
    if (c === '[') depth++;
    else if (c === ']') {
      depth--;
      if (depth === 0) return partBody.slice(openBracket, i + 1);
    }
  }
  return null;
}

function computeNodesMass(partBody) {
  const nodesSlice = extractArrayBlock(partBody, /"nodes"\s*:/);
  if (!nodesSlice) return null;
  const lines = nodesSlice.split(/\r?\n/);
  let currentWeight = 0;
  let totalWeight = 0;
  let nodeCount = 0;

  for (const line of lines) {
    const nwMatch = line.match(/"nodeWeight"\s*:\s*([0-9]+(?:\.[0-9]+)?)/);
    if (nwMatch) {
      currentWeight = parseFloat(nwMatch[1]);
    }
    const rowMatch = line.match(/\[\s*"([a-zA-Z0-9_]+)"\s*,\s*[-0-9.]+\s*,\s*[-0-9.]+\s*,\s*[-0-9.]+/);
    if (rowMatch && rowMatch[1] !== 'id') {
      totalWeight += currentWeight;
      nodeCount++;
    }
  }
  return { totalWeight, nodeCount };
}

function validateBatteryAndPowertrainContracts(partMeta, officialPcObjects, errors) {
  const hasBatteriesFile = Array.from(partMeta.values()).some((m) =>
    m.relPath.endsWith('etk800_ev_batteries.jbeam')
  );
  if (hasBatteriesFile) {
    for (const [partName, target] of Object.entries(BATTERY_TARGETS)) {
      const meta = partMeta.get(partName);
      if (!meta) {
        errors.push(`BAT_MISSING: Expected battery part '${partName}' was not found.`);
        continue;
      }
      if (meta.slotType !== 'etk800_fueltank') {
        errors.push(`BAT_SLOT_INVALID: '${partName}' slotType must be 'etk800_fueltank', got '${meta.slotType}'.`);
      }
      if (!meta.partBody.includes('"electricBattery"') || !meta.partBody.includes('"mainBattery"')) {
        errors.push(`BAT_STORAGE_INVALID: '${partName}' must declare electricBattery / mainBattery.`);
      }
      const capMatch = meta.partBody.match(/"batteryCapacity"\s*:\s*([0-9]+(?:\.[0-9]+)?)/);
      if (!capMatch || Number(capMatch[1]) !== target.cap) {
        errors.push(`BAT_CAPACITY_MISMATCH: '${partName}' expected batteryCapacity ${target.cap}.`);
      }
      const chemMatch = meta.partBody.match(/"batteryChemistry"\s*:\s*"([^"]+)"/);
      if (!chemMatch || chemMatch[1] !== target.chem) {
        errors.push(`BAT_CHEM_MISMATCH: '${partName}' expected batteryChemistry '${target.chem}', got '${chemMatch ? chemMatch[1] : 'none'}'.`);
      }
      const massInfo = computeNodesMass(meta.partBody);
      if (!massInfo || massInfo.nodeCount === 0 || Math.abs(massInfo.totalWeight - target.kg) > 2) {
        const got = massInfo ? massInfo.totalWeight : 'none';
        errors.push(`BAT08_MASS_MISMATCH: '${partName}' expected ${target.kg} kg (±2 kg), got ${got} kg.`);
      }
    }
  }

  for (const rearAxle of ['etk800_ev_eaxle_R_single', 'etk800_ev_eaxle_R_dual']) {
    if (partMeta.has(rearAxle)) {
      const meta = partMeta.get(rearAxle);
      if (!/\[\s*"rdiff"\s*,/.test(meta.partBody)) {
        errors.push(`BRK01_RDIFF_MISSING: Rear e-axle '${rearAxle}' must define 'rdiff' node for wheeldata_R.`);
      }
    }
  }

  for (const frontAxle of ['etk800_ev_eaxle_F_single', 'etk800_ev_eaxle_F_dual']) {
    if (partMeta.has(frontAxle)) {
      const meta = partMeta.get(frontAxle);
      if (!/\[\s*"fdiff"\s*,/.test(meta.partBody)) {
        errors.push(`BRK01_FDIFF_MISSING: Front e-axle '${frontAxle}' must define 'fdiff' node.`);
      }
    }
  }

  for (const [pcRelPath, pcObj] of officialPcObjects.entries()) {
    const parts = pcObj && pcObj.parts ? pcObj.parts : {};
    for (const [slotName, partVal] of Object.entries(parts)) {
      if (typeof partVal === 'string' && partVal.startsWith('etk800_ev_') && !partMeta.has(partVal)) {
        errors.push(`PC_EV_PART_MISSING: ${pcRelPath} slot '${slotName}' references unknown part '${partVal}'.`);
      }
    }
  }
}

function stripLuaCommentsAndStrings(src) {
  let out = '';
  let i = 0;
  while (i < src.length) {
    const ch = src[i];
    const next = i + 1 < src.length ? src[i + 1] : '';

    if (ch === '-' && next === '-') {
      if (src[i + 2] === '[') {
        let eq = 0;
        let k = i + 3;
        while (src[k] === '=') { eq++; k++; }
        if (src[k] === '[') {
          const closeSeq = ']' + '='.repeat(eq) + ']';
          const endIdx = src.indexOf(closeSeq, k + 1);
          i = endIdx >= 0 ? endIdx + closeSeq.length : src.length;
          out += ' ';
          continue;
        }
      }
      while (i < src.length && src[i] !== '\n') i++;
      out += '\n';
      continue;
    }

    if (ch === '"' || ch === "'") {
      const quote = ch;
      i++;
      while (i < src.length) {
        if (src[i] === '\\') { i += 2; continue; }
        if (src[i] === quote) { i++; break; }
        i++;
      }
      out += ' "" ';
      continue;
    }

    if (ch === '[') {
      let eq = 0;
      let k = i + 1;
      while (src[k] === '=') { eq++; k++; }
      if (src[k] === '[') {
        const closeSeq = ']' + '='.repeat(eq) + ']';
        const endIdx = src.indexOf(closeSeq, k + 1);
        i = endIdx >= 0 ? endIdx + closeSeq.length : src.length;
        out += ' "" ';
        continue;
      }
    }

    out += ch;
    i++;
  }
  return out;
}

function validateLuaFile(text, relPath, errors) {
  const cleaned = stripLuaCommentsAndStrings(text);
  const stack = [];
  const tokenRegex = /(^|[^a-zA-Z0-9_.])(function|if|do|repeat|end|until)(?![a-zA-Z0-9_])/g;
  let m;
  while ((m = tokenRegex.exec(cleaned)) !== null) {
    const kw = m[2];
    if (kw === 'function' || kw === 'if' || kw === 'do') {
      stack.push(kw);
    } else if (kw === 'repeat') {
      stack.push('repeat');
    } else if (kw === 'end') {
      const top = stack.pop();
      if (!top || top === 'repeat') {
        errors.push(`LUA_SYNTAX: ${relPath} has mismatched 'end' (stack top='${top || 'empty'}').`);
        return;
      }
    } else if (kw === 'until') {
      const top = stack.pop();
      if (top !== 'repeat') {
        errors.push(`LUA_SYNTAX: ${relPath} has mismatched 'until' (stack top='${top || 'empty'}').`);
        return;
      }
    }
  }
  if (stack.length > 0) {
    errors.push(`LUA_SYNTAX: ${relPath} has unclosed Lua blocks (${stack.join(', ')}).`);
  }
  if (!/\breturn\s+M\b/.test(cleaned)) {
    errors.push(`LUA_RETURN_MISSING: ${relPath} must end with 'return M'.`);
  }
}

function validateFazCContracts(partMeta, contentCache, errors) {
  const noDupControllerFiles = new Set([
    'src/vehicles/etk800/etk800_ev_frontbay.jbeam',
    'src/vehicles/etk800/etk800_ev_eaxle_R.jbeam',
    'src/vehicles/etk800/etk800_ev_eaxle_F.jbeam',
    'src/vehicles/etk800/etk800_ev_dse.jbeam',
    'src/vehicles/etk800/etk800_ev_airsuspension.jbeam',
    'src/vehicles/etk800/etk800_ev_radiators.jbeam',
    'src/vehicles/etk800/etk800_ev_gauges.jbeam',
    'src/vehicles/etk800/etk800_ev_grille_F.jbeam',
    'src/vehicles/etk800/etk800_ev_diffuser_R.jbeam',
    'src/vehicles/etk800/etk800_ev_undertray.jbeam',
    'src/vehicles/etk800/etk800_ev_frunk.jbeam',
    'src/vehicles/etk800/etk800_ev_track_aero.jbeam',
    'src/vehicles/etk800/etk800_ev_track_suspension.jbeam',
  ]);
  const p09Files = new Set([
    'src/vehicles/etk800/etk800_ev_batteries.jbeam',
    'src/vehicles/etk800/etk800_ev_frontbay.jbeam',
    'src/vehicles/etk800/etk800_ev_eaxle_R.jbeam',
    'src/vehicles/etk800/etk800_ev_eaxle_F.jbeam',
  ]);

  let totalCockpitTriggers = 0;

  for (const [partName, meta] of partMeta.entries()) {
    if (noDupControllerFiles.has(meta.relPath)) {
      const ctrlSlice = extractArrayBlock(meta.partBody, /"controller"\s*:/);
      if (ctrlSlice && /"etk800Ev(Drive|RegenBrake|AirSuspension|Thermals|Sound)"/.test(ctrlSlice)) {
        errors.push(`DUP_CONTROLLER: '${partName}' in ${meta.relPath} must not redeclare core/Faz-D controllers outside etk800_ev_batteries.jbeam.`);
      }
    }

    if (p09Files.has(meta.relPath) && meta.partBody.includes('"vehicleController"')) {
      if (!/"defaultRegenStrength"\s*:\s*0\b/.test(meta.partBody) || !/"onePedalRegenCoef"\s*:\s*0\b/.test(meta.partBody)) {
        errors.push(`P09_REGEN_NEUTRALIZE: '${partName}' in ${meta.relPath} must zero defaultRegenStrength & onePedalRegenCoef.`);
      }
      if (/"regenStrengthLevels"\s*:\s*0\b/.test(meta.partBody)) {
        errors.push(`P09_NAN_GUARD: '${partName}' in ${meta.relPath} must not set regenStrengthLevels to 0.`);
      }
    }

    const trigSlice = extractArrayBlock(meta.partBody, /"triggers2?"\s*:/);
    if (trigSlice && partName !== 'etk800_ev_trunk_active_aero') {
      const rows = trigSlice.match(/\[\s*"([^"]+)"/g) || [];
      totalCockpitTriggers += Math.max(0, rows.length - 1);
    }
  }

  const dseMeta = partMeta.get('etk800_ev_DSE');
  if (dseMeta) {
    if (!dseMeta.partBody.includes('"etk800_ev_point_turn_btn"') || !dseMeta.partBody.includes('"etk800_ev_point_turn_toggle"')) {
      errors.push('DRV09_TRIGGER_MISSING: etk800_ev_DSE must declare single cockpit trigger etk800_ev_point_turn_btn -> etk800_ev_point_turn_toggle.');
    }
    if (totalCockpitTriggers !== 1) {
      errors.push(`DRV09_TRIGGER_COUNT: Expected exactly 1 cockpit trigger across src/, found ${totalCockpitTriggers}.`);
    }
    if (!/\[\s*"etk800EvDriveModes"\s*,\s*\{\s*"name"\s*:\s*"driveModes"\s*\}\s*\]/.test(dseMeta.partBody)) {
      errors.push('DRIVEMODES_CTRLQ_GUARD: etk800_ev_DSE must alias etk800EvDriveModes with {"name":"driveModes"} for Ctrl+Q compatibility.');
    }
  }

  for (const [partName, meta] of partMeta.entries()) {
    if (meta.relPath === 'src/vehicles/etk800/etk800_ev_motors.jbeam') {
      const torqueKeyRegex = /"torque"\s*:/g;
      let tm;
      while ((tm = torqueKeyRegex.exec(meta.partBody)) !== null) {
        const torqueSlice = extractArrayBlock(meta.partBody.slice(tm.index), /"torque"\s*:/);
        if (torqueSlice) {
          const rows = Array.from(torqueSlice.matchAll(/\[\s*([0-9]+)\s*,\s*([0-9]+(?:\.[0-9]+)?)\s*\]/g));
          const lastRow = rows[rows.length - 1];
          if (!lastRow || Number(lastRow[2]) !== 0) {
            errors.push(`MOTOR_CLIFF_GUARD: '${partName}' torque table must taper cleanly to 0 Nm at maxRPM.`);
          }
        }
      }
    }
  }

  const regenPath = path.join(SRC_DIR, 'lua', 'vehicle', 'controller', 'etk800EvRegenBrake.lua');
  if (fs.existsSync(regenPath)) {
    const regenSrc = contentCache.get(regenPath) || '';
    if (/socPct\s*>=\s*99|>\s*96\.0/.test(regenSrc)) {
      errors.push('REGEN_100SOC_GUARD: etk800EvRegenBrake.lua must not disable regen near 100% SoC.');
    }
  }

  const inputActionsPath = path.join(SRC_DIR, 'vehicles', 'etk800', 'input_actions_etk800_ev.json');
  if (fs.existsSync(inputActionsPath)) {
    const rawActions = contentCache.get(inputActionsPath);
    const expectedActions = [
      'etk800_ev_regen_up',
      'etk800_ev_regen_down',
      'etk800_ev_drivemode_next',
      'etk800_ev_drivemode_prev',
      'etk800_ev_tv_cycle',
      'etk800_ev_point_turn_toggle',
      'etk800_ev_front_decouple_toggle',
      'etk800_ev_air_height_up',
      'etk800_ev_air_height_down',
      'etk800_ev_nose_lift_toggle',
    ];
    try {
      const parsedActions = JSON.parse(rawActions);
      for (const act of expectedActions) {
        if (!parsedActions[act]) {
          errors.push(`UI10_ACTION_MISSING: input_actions_etk800_ev.json missing '${act}'.`);
        }
      }
    } catch (err) {
      errors.push(`UI10_JSON_INVALID: input_actions_etk800_ev.json failed JSON.parse: ${err.message}`);
    }
  }
}

function validateFazDContracts(partMeta, errors) {
  const requiredAirParts = [
    'etk800_ev_air_strut_F',
    'etk800_ev_air_strut_F_xc',
    'etk800_ev_air_strut_F_wide',
    'etk800_ev_air_spring_R',
    'etk800_ev_air_spring_R_xc',
    'etk800_ev_air_spring_R_wide',
    'etk800_ev_air_shock_R',
    'etk800_ev_air_shock_R_wide',
  ];
  for (const partName of requiredAirParts) {
    if (!partMeta.has(partName)) {
      errors.push(`FAZD_AIR_PART_MISSING: Expected air suspension part '${partName}' was not found.`);
    }
  }

  const requiredRadiators = [
    'etk800_ev_radiator_standard',
    'etk800_ev_radiator_performance',
    'etk800_ev_radiator_race',
  ];
  for (const radName of requiredRadiators) {
    const meta = partMeta.get(radName);
    if (!meta) {
      errors.push(`FAZD_RADIATOR_MISSING: Expected EV radiator part '${radName}' was not found.`);
    } else if (/"e4r"|"e4l"/.test(meta.partBody)) {
      errors.push(`FAZD_RADIATOR_ICE_BEAM: '${radName}' must not reference ICE engine nodes e4r/e4l.`);
    }
  }

  const requiredGauges = ['etk800_ev_gauges_metric', 'etk800_ev_gauges_imperial'];
  for (const gName of requiredGauges) {
    const meta = partMeta.get(gName);
    if (!meta) {
      errors.push(`FAZD_GAUGE_PART_MISSING: Expected EV gauge part '${gName}' was not found.`);
    } else {
      if (!meta.partBody.includes('etk800_ev_gauges.html')) {
        errors.push(`FAZD_GAUGE_HTML_TARGET: '${gName}' must target etk800_ev_gauges.html.`);
      }
      if (!meta.partBody.includes('@etk800_ev_digidash_screen')) {
        errors.push(`FAZD_DIGIDASH_MAT_TARGET: '${gName}' must target @etk800_ev_digidash_screen.`);
      }
      if (!/"displayWidth"\s*:\s*1024\b/.test(meta.partBody) || !/"displayHeight"\s*:\s*512\b/.test(meta.partBody)) {
        errors.push(`FAZD_DIGIDASH_RESOLUTION: '${gName}' must configure 1024x512 display resolution.`);
      }
    }
  }

  for (const extraFile of ['etk800_ev_digidash.dae', 'etk800_ev_gauges.materials.json']) {
    const extraPath = path.join(SRC_DIR, 'vehicles', 'etk800', extraFile);
    if (!fs.existsSync(extraPath)) {
      errors.push(`FAZD_DIGIDASH_ASSET_MISSING: Expected 3D cockpit asset '${toRel(extraPath)}' does not exist.`);
    }
  }

  for (const asset of ['etk800_ev_gauges.html', 'etk800_ev_gauges.css', 'etk800_ev_gauges.js']) {
    const assetPath = path.join(SRC_DIR, 'vehicles', 'etk800', 'gauges_screen', asset);
    if (!fs.existsSync(assetPath)) {
      errors.push(`FAZD_GAUGE_ASSET_MISSING: Expected gauges asset '${toRel(assetPath)}' does not exist.`);
    }
  }

  for (const luaName of ['etk800EvAirSuspension.lua', 'etk800EvThermals.lua', 'etk800EvSound.lua']) {
    const luaPath = path.join(SRC_DIR, 'lua', 'vehicle', 'controller', luaName);
    if (!fs.existsSync(luaPath)) {
      errors.push(`FAZD_LUA_MISSING: Expected Faz D controller '${toRel(luaPath)}' does not exist.`);
    }
  }
}

function inspectDaeFile(daeText, relPath, allMeshNames, meshBoundsMap, errors) {
  const nodeRegex = /<node\b[^>]*\bname="([^"]+)"/g;
  let m;
  while ((m = nodeRegex.exec(daeText)) !== null) {
    allMeshNames.add(m[1]);
  }

  const geomRegex = /<geometry\b[^>]*\bname="([^"]+)"[^>]*>([\s\S]*?)<\/geometry>/g;
  while ((m = geomRegex.exec(daeText)) !== null) {
    const gName = m[1];
    const gBody = m[2];
    allMeshNames.add(gName);

    const triRegex = /<triangles\b[^>]*\bcount="([0-9]+)"/g;
    let tm;
    let triFound = false;
    while ((tm = triRegex.exec(gBody)) !== null) {
      triFound = true;
      if (Number(tm[1]) <= 0) {
        errors.push(`DAE_GEOM_INVALID: ${relPath} geometry '${gName}' has non-positive triangle count ${tm[1]}.`);
      }
    }
    if (!triFound) {
      errors.push(`DAE_GEOM_INVALID: ${relPath} geometry '${gName}' has no <triangles> blocks.`);
    }

    const faRegex = /<float_array\b[^>]*\bid="([^"]+)"[^>]*>([\s\S]*?)<\/float_array>/g;
    let fm;
    while ((fm = faRegex.exec(gBody)) !== null) {
      const tokens = fm[2].trim().split(/\s+/).filter(Boolean);
      for (const tok of tokens) {
        const val = Number(tok);
        if (!Number.isFinite(val)) {
          errors.push(`DAE_GEOM_INVALID: ${relPath} float_array '${fm[1]}' contains non-finite value '${tok}'.`);
          break;
        }
      }
      if (fm[1].endsWith('-positions-array') && tokens.length >= 3) {
        let minX = Infinity, maxX = -Infinity;
        let minY = Infinity, maxY = -Infinity;
        let minZ = Infinity, maxZ = -Infinity;
        for (let k = 0; k + 2 < tokens.length; k += 3) {
          const x = Number(tokens[k]);
          const y = Number(tokens[k + 1]);
          const z = Number(tokens[k + 2]);
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          if (z < minZ) minZ = z;
          if (z > maxZ) maxZ = z;
        }
        meshBoundsMap.set(gName, { minX, maxX, minY, maxY, minZ, maxZ });
      }
    }
  }
}

function validateFazEContracts(partMeta, contentCache, errors) {
  const requiredFiles = [
    'etk800_ev_exterior.dae',
    'etk800_ev_drivetrain.dae',
    'etk800_ev_parts.materials.json',
    'etk800_ev_grille_F.jbeam',
    'etk800_ev_diffuser_R.jbeam',
    'etk800_ev_undertray.jbeam',
    'etk800_ev_frunk.jbeam',
  ];
  for (const fname of requiredFiles) {
    const fpath = path.join(SRC_DIR, 'vehicles', 'etk800', fname);
    if (!fs.existsSync(fpath)) {
      errors.push(`FAZE_ASSET_MISSING: Expected Phase E asset '${toRel(fpath)}' does not exist.`);
    }
  }

  const allMeshNames = new Set();
  const meshBoundsMap = new Map();
  const etkDir = path.join(SRC_DIR, 'vehicles', 'etk800');

  for (const fname of ['etk800_ev_digidash.dae', 'etk800_ev_exterior.dae', 'etk800_ev_drivetrain.dae', 'etk800_ev_active_aero.dae', 'etk800_ev_track_aero.dae']) {
    const daePath = path.join(etkDir, fname);
    const daeText = contentCache.get(daePath);
    if (daeText) {
      inspectDaeFile(daeText, toRel(daePath), allMeshNames, meshBoundsMap, errors);
    }
  }

  const partsMatPath = path.join(etkDir, 'etk800_ev_parts.materials.json');
  const partsMatText = contentCache.get(partsMatPath);
  const mappedMaterials = new Set();
  if (partsMatText) {
    try {
      const parsedMats = JSON.parse(partsMatText);
      for (const matObj of Object.values(parsedMats)) {
        if (matObj && typeof matObj.mapTo === 'string') {
          mappedMaterials.add(matObj.mapTo);
        }
      }
    } catch (err) {
      errors.push(`FAZE_MATERIALS_INVALID: etk800_ev_parts.materials.json parse failed: ${err.message}`);
    }
  }

  const VANILLA_ETK800_MATERIALS = new Set(['etk800_extra', 'etk800']);
  for (const fname of ['etk800_ev_exterior.dae', 'etk800_ev_drivetrain.dae', 'etk800_ev_active_aero.dae', 'etk800_ev_track_aero.dae']) {
    const daePath = path.join(etkDir, fname);
    const daeText = contentCache.get(daePath);
    if (daeText && mappedMaterials.size > 0) {
      const matTagRegex = /<material\b[^>]*\bname="([^"]+)"/g;
      let mm;
      while ((mm = matTagRegex.exec(daeText)) !== null) {
        if (!mappedMaterials.has(mm[1]) && !VANILLA_ETK800_MATERIALS.has(mm[1])) {
          errors.push(
            `FAZE_DAE_MATERIAL_UNMAPPED: ${toRel(daePath)} material '${mm[1]}' has no mapTo in etk800_ev_parts.materials.json.`
          );
        }
      }
    }
  }

  // Cross-check all etk800_ev_* flexbody mesh references across JBeam parts
  for (const [partName, meta] of partMeta.entries()) {
    const fbSlice = extractArrayBlock(meta.partBody, /"flexbodies"\s*:/);
    if (!fbSlice) continue;
    const rowLines = fbSlice.split(/\r?\n/);
    for (const line of rowLines) {
      const firstStrMatch = line.match(/^\s*\[\s*"([^"]+)"/);
      if (!firstStrMatch) continue;
      const firstVal = firstStrMatch[1];
      if (firstVal === 'mesh') continue;

      if (firstVal.includes('$=')) {
        const dynEvMatches = firstVal.match(/etk800_ev_[A-Za-z0-9_]+/g) || [];
        for (const meshName of dynEvMatches) {
          if (!allMeshNames.has(meshName)) {
            errors.push(
              `FAZE_FLEXBODY_MESH_MISSING: Part '${partName}' dynamic flexbody '${meshName}' not found in src/vehicles/etk800/*.dae.`
            );
          }
        }
      } else if (firstVal.startsWith('etk800_ev_') && !allMeshNames.has(firstVal)) {
        errors.push(
          `FAZE_FLEXBODY_MESH_MISSING: Part '${partName}' flexbody '${firstVal}' not found in src/vehicles/etk800/*.dae.`
        );
      }

      if (meta.relPath === 'src/vehicles/etk800/etk800_ev_batteries.jbeam' && firstVal === 'etk800_fueltank') {
        errors.push(`FAZE_PLACEHOLDER_MESH: '${partName}' still uses placeholder mesh 'etk800_fueltank'.`);
      }
      if (meta.relPath === 'src/vehicles/etk800/etk800_ev_eaxle_F.jbeam' && firstVal === 'etk800_diff_F') {
        errors.push(`FAZE_PLACEHOLDER_MESH: '${partName}' still uses placeholder mesh 'etk800_diff_F'.`);
      }
      if (meta.relPath === 'src/vehicles/etk800/etk800_ev_eaxle_R.jbeam' && firstVal === 'etk800_diff') {
        errors.push(`FAZE_PLACEHOLDER_MESH: '${partName}' still uses placeholder mesh 'etk800_diff'.`);
      }
    }
  }

  // Cross-check all etk800_ev_* prop mesh references across JBeam parts
  for (const [partName, meta] of partMeta.entries()) {
    const propsSlice = extractArrayBlock(meta.partBody, /"props"\s*:/);
    if (!propsSlice) continue;
    const rowLines = propsSlice.split(/\r?\n/);
    for (const line of rowLines) {
      const pairMatch = line.match(/^\s*\[\s*"[^"]+"\s*,\s*"([^"]+)"/);
      if (!pairMatch) continue;
      const meshVal = pairMatch[1];
      if (meshVal === 'mesh') continue;
      if (meshVal.startsWith('etk800_ev_') && !allMeshNames.has(meshVal)) {
        errors.push(
          `AERO_PROP_MESH_MISSING: Part '${partName}' prop mesh '${meshVal}' not found in src/vehicles/etk800/*.dae.`
        );
      }
    }
  }

  // BAT-12 envelope checks on generated 3D meshes
  const checkEnvelope = (meshName, lim) => {
    const b = meshBoundsMap.get(meshName);
    if (!b) return;
    if (lim.maxAbsX !== undefined && (Math.abs(b.minX) > lim.maxAbsX || Math.abs(b.maxX) > lim.maxAbsX)) {
      errors.push(`BAT12_ENVELOPE_VIOLATION: '${meshName}' X=[${b.minX.toFixed(3)},${b.maxX.toFixed(3)}] exceeds |X|<=${lim.maxAbsX}.`);
    }
    if (lim.minY !== undefined && b.minY < lim.minY) {
      errors.push(`BAT12_ENVELOPE_VIOLATION: '${meshName}' minY=${b.minY.toFixed(3)} < ${lim.minY}.`);
    }
    if (lim.maxY !== undefined && b.maxY > lim.maxY) {
      errors.push(`BAT12_ENVELOPE_VIOLATION: '${meshName}' maxY=${b.maxY.toFixed(3)} > ${lim.maxY}.`);
    }
    if (lim.minZ !== undefined && b.minZ < lim.minZ) {
      errors.push(`BAT12_ENVELOPE_VIOLATION: '${meshName}' minZ=${b.minZ.toFixed(3)} < ${lim.minZ}.`);
    }
    if (lim.maxZ !== undefined && b.maxZ > lim.maxZ) {
      errors.push(`BAT12_ENVELOPE_VIOLATION: '${meshName}' maxZ=${b.maxZ.toFixed(3)} > ${lim.maxZ}.`);
    }
  };

  for (const cap of [40, 65, 85, 105]) {
    checkEnvelope(`etk800_ev_battery_${cap}_mesh`, {
      maxAbsX: 0.64,
      minY: -1.15,
      maxY: 1.25,
      minZ: 0.180,
      maxZ: 0.380,
    });
  }
  checkEnvelope('etk800_ev_frunk_tub_mesh', {
    maxAbsX: 0.50,
    minY: -1.82,
    maxY: -0.96,
    minZ: 0.500,
    maxZ: 0.820,
  });
  checkEnvelope('etk800_ev_undertray_F', { minZ: 0.170 });
  checkEnvelope('etk800_ev_undertray_C', { minZ: 0.170 });

  const frunkMeta = partMeta.get('etk800_ev_frunk');
  if (!frunkMeta || !frunkMeta.partBody.includes('"cargo_load_box_S_frunk"') || !frunkMeta.partBody.includes('"nodeMove"')) {
    errors.push('EXT09_CARGOBOX_MISSING: etk800_ev_frunk must expose cargo_load_box_S_frunk with nodeMove.');
  }
}

function validateTrackPrototypeContracts(partMeta, officialPcObjects, contentCache, errors) {
  const etkDir = path.join(SRC_DIR, 'vehicles', 'etk800');

  // Stage 1: Powertrain / 55 kWh Silicon-Anode Battery / Cooling / Track DSE
  const trackBatMeta = partMeta.get('etk800_ev_battery_55_track');
  if (!trackBatMeta) {
    errors.push(`TRACK_BAT_MISSING: Expected track battery 'etk800_ev_battery_55_track' was not found.`);
  } else {
    if (trackBatMeta.slotType !== 'etk800_fueltank') {
      errors.push(`TRACK_BAT_SLOT_INVALID: 'etk800_ev_battery_55_track' slotType must be 'etk800_fueltank', got '${trackBatMeta.slotType}'.`);
    }
    if (!trackBatMeta.partBody.includes('"electricBattery"') || !trackBatMeta.partBody.includes('"mainBattery"')) {
      errors.push(`TRACK_BAT_STORAGE_INVALID: 'etk800_ev_battery_55_track' must declare electricBattery / mainBattery.`);
    }
    const capMatch = trackBatMeta.partBody.match(/"batteryCapacity"\s*:\s*([0-9]+(?:\.[0-9]+)?)/);
    if (!capMatch || Number(capMatch[1]) !== 55) {
      errors.push(`TRACK_BAT_CAPACITY_MISMATCH: 'etk800_ev_battery_55_track' expected batteryCapacity 55.`);
    }
    if (!/"batteryChemistry"\s*:\s*"track_silicon"/.test(trackBatMeta.partBody)) {
      errors.push(`TRACK_BAT_CHEM_INVALID: 'etk800_ev_battery_55_track' expected batteryChemistry 'track_silicon'.`);
    }
    const massInfo = computeNodesMass(trackBatMeta.partBody);
    if (!massInfo || massInfo.nodeCount === 0 || Math.abs(massInfo.totalWeight - 148) > 2) {
      const got = massInfo ? massInfo.totalWeight : 'none';
      errors.push(`TRACK_BAT_MASS_MISMATCH: 'etk800_ev_battery_55_track' expected 148 kg (±2 kg), got ${got} kg.`);
    }
  }

  for (const trackMotor of ['etk800_ev_motor_F_dual_track200', 'etk800_ev_motor_R_dual_track300']) {
    const mMeta = partMeta.get(trackMotor);
    if (!mMeta) {
      errors.push(`TRACK_MOTOR_MISSING: Expected track motor '${trackMotor}' was not found.`);
    } else if (!/"maxRPM"\s*:\s*26000\b/.test(mMeta.partBody)) {
      errors.push(`TRACK_MOTOR_RPM_INVALID: '${trackMotor}' must declare maxRPM 26000.`);
    }
  }

  const fAxleTrack = partMeta.get('etk800_ev_eaxle_F_dual_track');
  if (!fAxleTrack) {
    errors.push(`TRACK_AXLE_MISSING: Expected front e-axle 'etk800_ev_eaxle_F_dual_track' was not found.`);
  } else if (!/\[\s*"fdiff"\s*,/.test(fAxleTrack.partBody)) {
    errors.push(`BRK01_FDIFF_MISSING: Front e-axle 'etk800_ev_eaxle_F_dual_track' must define 'fdiff' node.`);
  }

  const rAxleTrack = partMeta.get('etk800_ev_eaxle_R_dual_track');
  if (!rAxleTrack) {
    errors.push(`TRACK_AXLE_MISSING: Expected rear e-axle 'etk800_ev_eaxle_R_dual_track' was not found.`);
  } else if (!/\[\s*"rdiff"\s*,/.test(rAxleTrack.partBody)) {
    errors.push(`BRK01_RDIFF_MISSING: Rear e-axle 'etk800_ev_eaxle_R_dual_track' must define 'rdiff' node.`);
  }

  for (const hsName of ['etk800_ev_halfshafts_F_dual_track', 'etk800_ev_halfshafts_R_dual_track']) {
    if (!partMeta.has(hsName)) {
      errors.push(`TRACK_HALFSHAFT_MISSING: Expected track halfshaft part '${hsName}' was not found.`);
    }
  }

  const radTrack = partMeta.get('etk800_ev_radiator_track');
  if (!radTrack) {
    errors.push(`TRACK_RADIATOR_MISSING: Expected track radiator 'etk800_ev_radiator_track' was not found.`);
  } else if (/"e4r"|"e4l"/.test(radTrack.partBody)) {
    errors.push(`TRACK_RADIATOR_ICE_BEAM: 'etk800_ev_radiator_track' must not reference ICE engine nodes e4r/e4l.`);
  }

  const dseTrack = partMeta.get('etk800_ev_DSE_track');
  if (!dseTrack) {
    errors.push(`TRACK_DSE_MISSING: Expected track DSE 'etk800_ev_DSE_track' was not found.`);
  } else {
    if (!/"etk800EvDriveModes"\s*,\s*\{[^}]*"name"\s*:\s*"driveModes"/.test(dseTrack.partBody)) {
      errors.push(`TRACK_DSE_ALIAS_INVALID: 'etk800_ev_DSE_track' must alias etk800EvDriveModes with {"name":"driveModes"}.`);
    }
    if (!/"trackOnly"\s*:\s*true\b/.test(dseTrack.partBody)) {
      errors.push(`TRACK_DSE_FLAG_INVALID: 'etk800_ev_DSE_track' must set "trackOnly": true.`);
    }
    if (!/"defaultMode"\s*:\s*"track_balanced"/.test(dseTrack.partBody)) {
      errors.push(`TRACK_DSE_DEFAULT_INVALID: 'etk800_ev_DSE_track' must set "defaultMode": "track_balanced".`);
    }
    if (!dseTrack.partBody.includes('"etk800_ev_dse_power_limiter"')) {
      errors.push(`TRACK_DSE_LIMITER_SLOT_MISSING: 'etk800_ev_DSE_track' must expose selectable sub-slot 'etk800_ev_dse_power_limiter'.`);
    }
    if (/"maxCombinedPowerKw"\s*:/.test(dseTrack.partBody)) {
      errors.push(`TRACK_DSE_HARDCODED_POWER_CAP: 'etk800_ev_DSE_track' must not hardcode maxCombinedPowerKw directly (use etk800_ev_power_limit_500kw).`);
    }
    if (!/"pitLimitKmh"\s*:\s*80\b/.test(dseTrack.partBody)) {
      errors.push(`TRACK_DSE_PIT_LIMIT: 'etk800_ev_DSE_track' must set "pitLimitKmh": 80.`);
    }
    if (/"triggers2?"/.test(dseTrack.partBody)) {
      errors.push(`TRACK_DSE_TRIGGER_FORBIDDEN: 'etk800_ev_DSE_track' must not declare triggers/triggers2 (DRV-09).`);
    }
  }

  const dseLimiter500 = partMeta.get('etk800_ev_power_limit_500kw');
  if (!dseLimiter500) {
    errors.push(`TRACK_DSE_LIMITER_PART_MISSING: Expected part 'etk800_ev_power_limit_500kw' was not found.`);
  } else {
    if (dseLimiter500.slotType !== 'etk800_ev_dse_power_limiter') {
      errors.push(`TRACK_DSE_LIMITER_SLOTTYPE: 'etk800_ev_power_limit_500kw' slotType must be 'etk800_ev_dse_power_limiter'.`);
    }
    if (!/"maxCombinedPowerKw"\s*:\s*500\b/.test(dseLimiter500.partBody)) {
      errors.push(`TRACK_DSE_POWER_CAP: 'etk800_ev_power_limit_500kw' must set "maxCombinedPowerKw": 500.`);
    }
  }

  const luaContracts = [
    ['etk800EvDrive.lua', ['setCombinedPowerLimitKw', 'evPowerLimitKw', 'evPowerLimited']],
    ['etk800EvDriveModes.lua', ['track_balanced', 'track_corner', 'track_straight', 'track_off', 'evTrackOnly', 'evPitLimiter']],
    ['etk800EvAirSuspension.lua', ['evAirTrackMode', 'evAirPlatform', 'cyclePreset', 'toggleTrackPlatform']],
  ];
  for (const [luaFile, requiredSymbols] of luaContracts) {
    const luaPath = path.join(SRC_DIR, 'lua', 'vehicle', 'controller', luaFile);
    const luaSrc = contentCache.get(luaPath) || '';
    if (!luaSrc) {
      errors.push(`TRACK_LUA_MISSING: Expected controller '${toRel(luaPath)}' was not found.`);
      continue;
    }
    for (const sym of requiredSymbols) {
      if (!luaSrc.includes(sym)) {
        errors.push(`TRACK_LUA_CONTRACT: '${toRel(luaPath)}' missing required symbol '${sym}'.`);
      }
    }
  }

  const inputActionsPath = path.join(etkDir, 'input_actions_etk800_ev.json');
  const rawActions = contentCache.get(inputActionsPath);
  if (rawActions) {
    try {
      const parsedActions = JSON.parse(rawActions);
      for (const act of [
        'etk800_ev_aero_cycle',
        'etk800_ev_pit_limiter_toggle',
        'etk800_ev_air_preset_cycle',
        'etk800_ev_track_platform_toggle',
      ]) {
        if (!parsedActions[act]) {
          errors.push(`TRACK_ACTION_MISSING: input_actions_etk800_ev.json missing '${act}'.`);
        }
      }
    } catch {
      // Already reported in validateFazCContracts
    }
  }

  // Stage 2: Track Air Suspension / Blade ARBs / 400-380 mm CCM-R Brakes
  const stage2Parts = [
    'etk800_ev_air_strut_F_wide_track',
    'etk800_ev_air_strut_F_track',
    'etk800_ev_air_spring_R_wide_track',
    'etk800_ev_air_spring_R_track',
    'etk800_ev_air_shock_R_wide_track',
    'etk800_ev_air_shock_R_track',
    'etk800_ev_swaybar_F_wide_blade',
    'etk800_ev_swaybar_R_wide_blade',
    'etk800_ev_swaybar_F_blade',
    'etk800_ev_swaybar_R_blade',
    'etk800_ev_brake_F_track',
    'etk800_ev_brake_R_track',
    'etk800_ev_brakepad_F_track',
    'etk800_ev_brakepad_R_track',
  ];
  for (const partName of stage2Parts) {
    if (!partMeta.has(partName)) {
      errors.push(`TRACK_STAGE2_PART_MISSING: Expected Stage 2 track part '${partName}' was not found.`);
    }
  }
  const fBrakeTrack = partMeta.get('etk800_ev_brake_F_track');
  if (fBrakeTrack && !fBrakeTrack.partBody.includes('"$brakebias"')) {
    errors.push(`TRACK_BRAKE_BIAS_MISSING: 'etk800_ev_brake_F_track' must declare "$brakebias".`);
  }

  // Stage 3: Track 3D Aero / Carbon S-Duct Front Bay / Track Digital Cockpit
  for (const relAsset of ['etk800_ev_track_aero.dae', 'etk800_ev_track_aero.jbeam']) {
    const p = path.join(etkDir, relAsset);
    if (!fs.existsSync(p)) {
      errors.push(`TRACK_STAGE3_ASSET_MISSING: Expected asset '${toRel(p)}' does not exist.`);
    }
  }

  const stage3Parts = [
    'etk800_ev_wing_R_track_cup',
    'etk800_ev_splitter_F_track',
    'etk800_ev_diffuser_R_wide_track',
    'etk800_ev_diffuser_R_track',
    'etk800_ev_track_frontbay',
    'etk800_ev_gauges_track_metric',
  ];
  for (const partName of stage3Parts) {
    if (!partMeta.has(partName)) {
      errors.push(`TRACK_STAGE3_PART_MISSING: Expected Stage 3 track part '${partName}' was not found.`);
    }
  }

  const sductMeta = partMeta.get('etk800_ev_track_frontbay');
  if (sductMeta) {
    if (!/"etk800EvIsolated"\s*:\s*true\b/.test(sductMeta.partBody)) {
      errors.push(`TRACK_SDUCT_ISOLATION: 'etk800_ev_track_frontbay' must declare "etk800EvIsolated": true.`);
    }
    if (!/"frontSductInstalled"\s*:\s*true\b/.test(sductMeta.partBody)) {
      errors.push(`TRACK_SDUCT_FLAG: 'etk800_ev_track_frontbay' must declare "frontSductInstalled": true.`);
    }
    if (sductMeta.partBody.includes('"etk800_ev_frunk"')) {
      errors.push(`TRACK_SDUCT_FRUNK_DELETE: 'etk800_ev_track_frontbay' must not include 'etk800_ev_frunk' (frunk delete).`);
    }
  }

  const trackGauges = partMeta.get('etk800_ev_gauges_track_metric');
  if (trackGauges) {
    if (!trackGauges.partBody.includes('etk800_ev_gauges.html')) {
      errors.push(`TRACK_GAUGE_HTML_TARGET: 'etk800_ev_gauges_track_metric' must target etk800_ev_gauges.html.`);
    }
    if (!trackGauges.partBody.includes('@etk800_ev_digidash_screen')) {
      errors.push(`TRACK_GAUGE_MAT_TARGET: 'etk800_ev_gauges_track_metric' must target @etk800_ev_digidash_screen.`);
    }
    if (!/"displayWidth"\s*:\s*1024\b/.test(trackGauges.partBody) || !/"displayHeight"\s*:\s*512\b/.test(trackGauges.partBody)) {
      errors.push(`TRACK_GAUGE_RESOLUTION: 'etk800_ev_gauges_track_metric' must configure 1024x512 display resolution.`);
    }
    if (!/"displayMode"\s*:\s*"track"/.test(trackGauges.partBody)) {
      errors.push(`TRACK_GAUGE_MODE: 'etk800_ev_gauges_track_metric' must set "displayMode": "track".`);
    }
  }

  const partsMatText = contentCache.get(path.join(etkDir, 'etk800_ev_parts.materials.json'));
  if (partsMatText) {
    try {
      const parsedMats = JSON.parse(partsMatText);
      const mapTos = new Set(Object.values(parsedMats).map((m) => (m && m.mapTo) || '').filter(Boolean));
      for (const reqMat of ['etk800_ev_rain_light', 'etk800_ev_rain_light_on']) {
        if (!parsedMats[reqMat] && !mapTos.has(reqMat)) {
          errors.push(`TRACK_RAIN_LIGHT_MATERIAL_MISSING: etk800_ev_parts.materials.json must define '${reqMat}'.`);
        }
      }
    } catch {
      // Already reported in validateFazEContracts
    }
  }

  // Stage 4: kurzschluss_500.pc & info_kurzschluss_500.json Integrity
  const pcKey = 'src/vehicles/etk800/kurzschluss_500.pc';
  const pcObj = officialPcObjects.get(pcKey);
  if (!pcObj || !pcObj.parts) {
    errors.push(`KURZSCHLUSS_PC_MISSING: Expected official config '${pcKey}' was not found or failed to parse.`);
  } else {
    const p = pcObj.parts;
    if (Object.prototype.hasOwnProperty.call(p, 'etk800_ev_frunk')) {
      errors.push(`KURZSCHLUSS_FRUNK_KEY: ${pcKey} must not include 'etk800_ev_frunk' key (frunk delete).`);
    }
    const requiredSlots = {
      etk_engine: 'etk800_ev_track_frontbay',
      etk800_fueltank: 'etk800_ev_battery_55_track',
      etk800_radiator: 'etk800_ev_radiator_track',
      etk800_differential_F: 'etk800_ev_eaxle_F_dual_track',
      etk800_ev_motor_F_dual: 'etk800_ev_motor_F_dual_track200',
      etk800_differential_R: 'etk800_ev_eaxle_R_dual_track',
      etk800_ev_motor_R_dual: 'etk800_ev_motor_R_dual_track300',
      etk_DSE: 'etk800_ev_DSE_track',
      etk800_ev_dse_power_limiter: 'etk800_ev_power_limit_500kw',
      etk800_strut_F_wide: 'etk800_ev_air_strut_F_wide_track',
      etk800_spring_R_wide: 'etk800_ev_air_spring_R_wide_track',
      etk800_shock_R_wide: 'etk800_ev_air_shock_R_wide_track',
      etk800_swaybar_F_wide: 'etk800_ev_swaybar_F_wide_blade',
      etk800_swaybar_R_wide: 'etk800_ev_swaybar_R_wide_blade',
      etk800_brake_F: 'etk800_ev_brake_F_track',
      etk800_brake_R: 'etk800_ev_brake_R_track',
      etk800_trunk: 'etk800_trunk',
      etk800_spoiler_sedan: 'etk800_ev_wing_R_track_cup',
      etk800_lip_F: 'etk800_ev_splitter_F_track',
      etk800_ev_diffuser_R_wide: 'etk800_ev_diffuser_R_wide_track',
      skin_gauges: 'etk800_ev_gauges_track_metric',
      etk800_rollcage: 'etk800_rollcage',
      etk800_dash: 'etk800_dash_stripped',
      etk800_roof: 'etk800_roof_cf',
      etk800_hood: 'etk800_hood_race',
      etk800_steering_wide: 'etk800_steering_wide_race',
      tire_F_19x10: 'tire_F_265_35_19_race',
      tire_R_19x10: 'tire_R_265_35_19_race',
    };
    for (const [slotName, expectedVal] of Object.entries(requiredSlots)) {
      if (p[slotName] !== expectedVal) {
        errors.push(`KURZSCHLUSS_SLOT_MISMATCH: ${pcKey} slot '${slotName}' expected '${expectedVal}', got '${p[slotName]}'.`);
      }
    }
  }

  const infoPath = path.join(etkDir, 'info_kurzschluss_500.json');
  const infoText = contentCache.get(infoPath);
  if (!infoText) {
    errors.push(`KURZSCHLUSS_INFO_MISSING: Expected info file '${toRel(infoPath)}' was not found.`);
  } else {
    try {
      const infoObj = JSON.parse(infoText);
      if (infoObj['Config Type'] !== 'Race') {
        errors.push(`KURZSCHLUSS_INFO_TYPE: info_kurzschluss_500.json "Config Type" must be "Race", got "${infoObj['Config Type']}".`);
      }
      if (infoObj.Power !== 680) {
        errors.push(`KURZSCHLUSS_INFO_POWER: info_kurzschluss_500.json "Power" must be 680, got ${infoObj.Power}.`);
      }
    } catch {
      // Already reported as INVALID_JSON
    }
  }
}

function validateV1Step1Contracts(srcFiles, partMeta, contentCache, officialPcNames, errors) {
  for (const [partName, meta] of partMeta.entries()) {
    const authMatch = meta.partBody.match(/"authors"\s*:\s*"([^"]*)"/);
    if (!authMatch || authMatch[1] !== 'Lev00') {
      errors.push(
        `V1_AUTHOR_MISMATCH: Part '${partName}' in ${meta.relPath} must declare "authors": "Lev00" (got '${authMatch ? authMatch[1] : 'missing'}').`
      );
    }
  }

  const trademarkChecks = [
    { label: 'CATL', re: /catl/i },
    { label: 'Panamera', re: /panamera/i },
    { label: 'FIA', re: /(?:^|[^a-z])fia(?:[^a-z]|$)/i },
    { label: 'GT3', re: /gt3/i },
    { label: 'Porsche', re: /porsche/i },
    { label: 'BMW', re: /(?:^|[^a-z])bmw(?:[^a-z]|$)/i },
    { label: 'Tesla', re: /tesla/i },
  ];

  for (const filePath of srcFiles) {
    const ext = path.extname(filePath).toLowerCase();
    if (!TEXT_EXTENSIONS.has(ext)) continue;
    const relPath = toRel(filePath);
    const text = contentCache.get(filePath);
    if (text === undefined) continue;

    if (ext === '.dae' && text.includes('ETK800 EV Project')) {
      errors.push(`V1_DAE_AUTHOR_MISMATCH: ${relPath} still contains legacy author 'ETK800 EV Project'.`);
    }
    if (/\[TEST\]|\$aeroScale|aeroScale/i.test(text)) {
      errors.push(`V1_TEST_SLIDER_FORBIDDEN: ${relPath} contains forbidden [TEST] slider or aeroScale reference.`);
    }
    for (const tm of trademarkChecks) {
      if (tm.re.test(text)) {
        errors.push(`V1_TRADEMARK_FORBIDDEN: ${relPath} contains non-lore trademark '${tm.label}'.`);
      }
    }
  }

  const etkDir = path.join(SRC_DIR, 'vehicles', 'etk800');
  if (officialPcNames.has('848xe_quad_800')) {
    errors.push(`V1_QUAD400_RENAME: Legacy config '848xe_quad_800.pc' must be renamed to '848xe_quad_400.pc'.`);
  }
  for (const legacyName of ['848xe_quad_800.pc', '848xe_quad_800.jpg', 'info_848xe_quad_800.json']) {
    if (fs.existsSync(path.join(etkDir, legacyName))) {
      errors.push(`V1_QUAD400_RENAME: Legacy file 'src/vehicles/etk800/${legacyName}' must not exist.`);
    }
  }
  if (!officialPcNames.has('848xe_quad_400')) {
    errors.push(`V1_QUAD400_RENAME: Expected renamed config 'src/vehicles/etk800/848xe_quad_400.pc' was not found.`);
  }

  const trunkAero = partMeta.get('etk800_ev_trunk_active_aero');
  if (!trunkAero || !trunkAero.partBody.includes('ETK 3-Stage Flush Active Wing')) {
    errors.push(`V1_LORE_CONTRACT: 'etk800_ev_trunk_active_aero' name must contain 'ETK 3-Stage Flush Active Wing'.`);
  }
  const trackWing = partMeta.get('etk800_ev_wing_R_track_cup');
  if (!trackWing || !trackWing.partBody.includes('Track Cup')) {
    errors.push(`V1_LORE_CONTRACT: 'etk800_ev_wing_R_track_cup' name must contain 'Track Cup'.`);
  }
  for (const diffPart of ['etk800_ev_diffuser_R_wide_track', 'etk800_ev_diffuser_R_track']) {
    const dMeta = partMeta.get(diffPart);
    if (!dMeta || !dMeta.partBody.includes('Race Rain Light') || !dMeta.partBody.includes('etk800_ev_rain_light')) {
      errors.push(`V1_LORE_CONTRACT: '${diffPart}' must use 'Race Rain Light' and 'etk800_ev_rain_light'.`);
    }
  }
  const thermalsSrc = contentCache.get(path.join(SRC_DIR, 'lua', 'vehicle', 'controller', 'etk800EvThermals.lua')) || '';
  if (!thermalsSrc.includes('"solidstate"')) {
    errors.push(`V1_LORE_CONTRACT: etk800EvThermals.lua must check batteryChemistry == "solidstate".`);
  }
}

function validateV1Step2Contracts(partMeta, officialPcObjects, contentCache, errors) {
  const etkDir = path.join(SRC_DIR, 'vehicles', 'etk800');
  const luaDir = path.join(SRC_DIR, 'lua', 'vehicle', 'controller');

  // 1. DSE cleanup: no legacy xc_pack / xc_gravel
  if (partMeta.has('etk800_ev_dse_xc_gravel')) {
    errors.push(`V1_STEP2_DSE_LEGACY: Legacy part 'etk800_ev_dse_xc_gravel' must be removed.`);
  }
  const dseStreet = partMeta.get('etk800_ev_DSE');
  if (dseStreet && dseStreet.partBody.includes('etk800_ev_dse_xc_pack')) {
    errors.push(`V1_STEP2_DSE_LEGACY: 'etk800_ev_DSE' must not declare 'etk800_ev_dse_xc_pack'.`);
  }
  for (const [pcRelPath, pcObj] of officialPcObjects.entries()) {
    if (pcObj && pcObj.parts && Object.prototype.hasOwnProperty.call(pcObj.parts, 'etk800_ev_dse_xc_pack')) {
      errors.push(`V1_STEP2_PC_LEGACY: ${pcRelPath} must not contain legacy slot 'etk800_ev_dse_xc_pack'.`);
    }
  }

  // 2. DriveModes Lua 6 Street + 4 Track contracts
  const dmSrc = contentCache.get(path.join(luaDir, 'etk800EvDriveModes.lua')) || '';
  for (const req of ['"eco"', '"comfort"', '"sport"', '"race"', '"gravel"', '"off"', '"track_balanced"', '"track_corner"', '"track_straight"', '"track_off"']) {
    if (!dmSrc.includes(req)) {
      errors.push(`V1_STEP2_DRIVEMODES_MISSING: etk800EvDriveModes.lua missing mode key ${req}.`);
    }
  }
  for (const legacy of ['"wet"', '"drift"', '"race_1"', '"race_2"', '"race_3"', '"race_4"', '"track_attack"', '"track_quali"', '"track_raw"']) {
    if (dmSrc.includes(legacy)) {
      errors.push(`V1_STEP2_DRIVEMODES_LEGACY: etk800EvDriveModes.lua still contains legacy mode key ${legacy}.`);
    }
  }
  for (const capped of ['eco', 'comfort', 'gravel']) {
    const capRe = new RegExp(`${capped}\\s*=\\s*\\{[\\s\\S]*?speedLimitKmh\\s*=\\s*110\\b`);
    if (!capRe.test(dmSrc)) {
      errors.push(`V1_STEP2_SPEED_CAP: etk800EvDriveModes.lua mode '${capped}' must set speedLimitKmh = 110.`);
    }
  }

  // 3. Suspension JBeams: tire height offset sliders, nil-guarded rear shocks, gravel damper mode, no math.* in $=
  for (const [partName, meta] of partMeta.entries()) {
    const exprMatches = meta.partBody.match(/"\$=[^"]+"/g) || [];
    for (const expr of exprMatches) {
      if (/\bmath\./.test(expr)) {
        errors.push(`V1_STEP2_JBEAM_MATH_FORBIDDEN: Part '${partName}' expression ${expr} uses 'math.' (not in BeamNG expression context).`);
      }
    }
  }
  for (const frontStrut of ['etk800_ev_air_strut_F', 'etk800_ev_air_strut_F_xc', 'etk800_ev_air_strut_F_wide']) {
    const m = partMeta.get(frontStrut);
    if (!m || !m.partBody.includes('"$airHeightOffset_F"') || !m.partBody.includes('"gravel"')) {
      errors.push(`V1_STEP2_AIR_FRONT: '${frontStrut}' must declare $airHeightOffset_F and 'gravel' damper mode.`);
    }
  }
  for (const rearSpring of ['etk800_ev_air_spring_R', 'etk800_ev_air_spring_R_xc', 'etk800_ev_air_spring_R_wide']) {
    const m = partMeta.get(rearSpring);
    if (!m || !m.partBody.includes('"$airHeightOffset_R"')) {
      errors.push(`V1_STEP2_AIR_REAR: '${rearSpring}' must declare $airHeightOffset_R.`);
    }
  }
  for (const rearShock of ['etk800_ev_air_shock_R', 'etk800_ev_air_shock_R_wide']) {
    const m = partMeta.get(rearShock);
    if (!m || !m.partBody.includes('$airHeightOffset_R == nil') || !m.partBody.includes('"gravel"')) {
      errors.push(`V1_STEP2_AIR_SHOCK: '${rearShock}' must nil-guard $airHeightOffset_R and declare 'gravel' damper mode.`);
    }
  }
  for (const trackPart of ['etk800_ev_air_strut_F_wide_track', 'etk800_ev_air_strut_F_track', 'etk800_ev_air_spring_R_wide_track', 'etk800_ev_air_spring_R_track']) {
    const m = partMeta.get(trackPart);
    if (!m || !/-0\.045,\s*0\.035\b/.test(m.partBody) || !/"stepDis"\s*:\s*0\.001\b/.test(m.partBody)) {
      errors.push(`V1_STEP2_TRACK_SUSP_RANGE: '${trackPart}' must use range [-0.045, 0.035] and stepDis 0.001.`);
    }
  }

  // 4. AirSuspension Lua contracts
  const airSrc = contentCache.get(path.join(luaDir, 'etk800EvAirSuspension.lua')) || '';
  for (const req of ['toggleNoseLift', 'hasMovedOrShifted', 'PARK_KNEEL_HOLD_SEC = 1.5', 'PARK_KNEEL_MM = -12', 'NOSE_LIFT_MM = 45']) {
    if (!airSrc.includes(req)) {
      errors.push(`V1_STEP2_AIR_LUA: etk800EvAirSuspension.lua missing '${req}'.`);
    }
  }
  if (airSrc.includes('(baseRatio or 1.0) - 1.0')) {
    errors.push(`V1_STEP2_AIR_STATIC_COMP: etk800EvAirSuspension.lua must use mass-based staticCompM, not (baseRatio - 1.0) * refLen.`);
  }
  if (/PRESETS\s*=\s*\{[\s\S]*?(normal|offroad)\s*=/.test(airSrc)) {
    errors.push(`V1_STEP2_AIR_PRESETS: etk800EvAirSuspension.lua Street PRESETS must only contain auto/low/high.`);
  }

  // 5. RegenBrake Lua contracts
  const regenSrc = contentCache.get(path.join(luaDir, 'etk800EvRegenBrake.lua')) || '';
  for (const req of ['targetDecel', 'getMotorWheelGearRatio', 'vehicleMassKg', 'avgWheelRadiusM']) {
    if (!regenSrc.includes(req)) {
      errors.push(`V1_STEP2_REGEN_LUA: etk800EvRegenBrake.lua missing '${req}'.`);
    }
  }
  for (const legacy of ['"race_1"', '"track_attack"', '"track_quali"', '"track_raw"']) {
    if (regenSrc.includes(legacy)) {
      errors.push(`V1_STEP2_REGEN_LEGACY: etk800EvRegenBrake.lua still references legacy mode ${legacy}.`);
    }
  }

  // 6. ActiveAero Lua contracts
  const aeroSrc = contentCache.get(path.join(luaDir, 'etk800EvActiveAero.lua')) || '';
  for (const req of ['track_balanced', 'track_corner', 'track_straight', 'track_off', 'dMode == "eco" or dMode == "comfort"', '>= 0.50']) {
    if (!aeroSrc.includes(req)) {
      errors.push(`V1_STEP2_AERO_LUA: etk800EvActiveAero.lua missing '${req}'.`);
    }
  }
  for (const legacy of ['race_1', 'race_2', 'race_3', 'race_4', 'track_attack', 'track_quali', 'track_raw', '"drift"']) {
    if (aeroSrc.includes(legacy)) {
      errors.push(`V1_STEP2_AERO_LEGACY: etk800EvActiveAero.lua still references legacy mode '${legacy}'.`);
    }
  }

  // 7. Gauges JS contracts
  const gaugesJs = contentCache.get(path.join(etkDir, 'gauges_screen', 'etk800_ev_gauges.js')) || '';
  if (!gaugesJs.includes('hasPowerLimit') || !gaugesJs.includes('TRACK PWR')) {
    errors.push(`V1_STEP2_GAUGES_LIMIT: etk800_ev_gauges.js must gate LIMIT label behind evPowerLimitKw > 0 (hasPowerLimit) and fallback to TRACK PWR.`);
  }
  if (/AIR_LABELS\s*=\s*\{[\s\S]*?(normal|offroad)\s*:/.test(gaugesJs)) {
    errors.push(`V1_STEP2_GAUGES_AIR: etk800_ev_gauges.js AIR_LABELS must not contain obsolete 'normal' or 'offroad'.`);
  }
}

function readJpegDimensions(filePath) {
  const buf = fs.readFileSync(filePath);
  if (buf.length < 4 || buf[0] !== 0xff || buf[1] !== 0xd8) {
    return null;
  }
  let offset = 2;
  while (offset + 3 < buf.length) {
    if (buf[offset] !== 0xff) {
      offset++;
      continue;
    }
    while (offset < buf.length && buf[offset] === 0xff) {
      offset++;
    }
    if (offset >= buf.length) break;
    const marker = buf[offset++];
    if (marker === 0xd9 || marker === 0xda) break; // EOI or SOS
    if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) continue;
    if (offset + 1 >= buf.length) break;
    const segLen = buf.readUInt16BE(offset);
    if (segLen < 2 || offset + segLen > buf.length) break;
    const isSof =
      marker >= 0xc0 &&
      marker <= 0xcf &&
      marker !== 0xc4 &&
      marker !== 0xc8 &&
      marker !== 0xcc;
    if (isSof && segLen >= 7) {
      const height = buf.readUInt16BE(offset + 3);
      const width = buf.readUInt16BE(offset + 5);
      return { width, height, bytes: buf.length };
    }
    offset += segLen;
  }
  return null;
}

const V1_CATALOG_SPECS = {
  '840e_sedan_RWD': {
    bodyStyle: 'Sedan',
    configType: 'Factory',
    drivetrain: 'RWD',
    power: 136,
    torque: 212,
    batteryKwh: 65,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: false,
    requiredSlots: {
      etk800_body: 'etk800_body_sedan',
      etk800_fueltank: 'etk800_ev_battery_65_liion',
      etk800_differential_R: 'etk800_ev_eaxle_R_single',
      etk800_ev_motor_R: 'etk800_ev_motor_R_100',
    },
  },
  '850e_wagon_RWD': {
    bodyStyle: 'Wagon',
    configType: 'Factory',
    drivetrain: 'RWD',
    power: 340,
    torque: 430,
    batteryKwh: 85,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: false,
    requiredSlots: {
      etk800_body: 'etk800_body_wagon',
      etk800_fueltank: 'etk800_ev_battery_85_liion',
      etk800_differential_R: 'etk800_ev_eaxle_R_single',
      etk800_ev_motor_R: 'etk800_ev_motor_R_250',
      etk800_ev_diff_R: 'etk800_ev_diff_R_lsd',
    },
  },
  '840xe_sedan_AWD': {
    bodyStyle: 'Sedan',
    configType: 'Factory',
    drivetrain: 'AWD',
    power: 204,
    torque: 318,
    batteryKwh: 85,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: false,
    requiredSlots: {
      etk800_body: 'etk800_body_sedan',
      etk800_fueltank: 'etk800_ev_battery_85_liion',
      etk800_differential_F: 'etk800_ev_eaxle_F_single',
      etk800_ev_motor_F: 'etk800_ev_motor_F_50',
      etk800_differential_R: 'etk800_ev_eaxle_R_single',
      etk800_ev_motor_R: 'etk800_ev_motor_R_100',
    },
  },
  '850xe_wagon_AWD': {
    bodyStyle: 'Wagon',
    configType: 'Factory',
    drivetrain: 'AWD',
    power: 204,
    torque: 318,
    batteryKwh: 85,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: true,
    requiredSlots: {
      etk800_body: 'etk800_body_wagon',
      etk800_fueltank: 'etk800_ev_battery_85_liion',
      etk800_differential_F: 'etk800_ev_eaxle_F_single',
      etk800_ev_motor_F: 'etk800_ev_motor_F_50',
      etk800_differential_R: 'etk800_ev_eaxle_R_single',
      etk800_ev_motor_R: 'etk800_ev_motor_R_100',
      etk800_towhitch: 'etk800_towhitch',
      etk800_diffuser_R: 'etk800_ev_diffuser_R_gloss',
    },
  },
  '850xce_cross': {
    bodyStyle: 'Wagon',
    configType: 'Factory',
    drivetrain: 'AWD',
    power: 204,
    torque: 318,
    batteryKwh: 85,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: true,
    requiredSlots: {
      etk800_body: 'etk800_body_wagon',
      etk800_bumper_F: 'etk800_ev_bumper_F_alt',
      etk800_cladding: 'etk800_cladding',
      etk800_cladding_bumper_F: 'etk800_cladding_bumper_F',
      etk800_cladding_bumper_R: 'etk800_cladding_bumper_R',
      etk800_strut_F: 'etk800_ev_air_strut_F_xc',
      etk800_spring_R: 'etk800_ev_air_spring_R_xc',
      etk800_fueltank: 'etk800_ev_battery_85_liion',
      etk800_differential_F: 'etk800_ev_eaxle_F_single',
      etk800_ev_motor_F: 'etk800_ev_motor_F_50',
      etk800_differential_R: 'etk800_ev_eaxle_R_single',
    },
  },
  '848xe_quad_400': {
    bodyStyle: 'Sedan',
    configType: 'Factory',
    drivetrain: 'AWD',
    power: 408,
    torque: 636,
    batteryKwh: 85,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: false,
    requiredSlots: {
      etk800_body: 'etk800_body_sedan',
      etk800_fueltank: 'etk800_ev_battery_85_solidstate',
      etk800_differential_F: 'etk800_ev_eaxle_F_dual',
      etk800_ev_motor_F_dual: 'etk800_ev_motor_F_dual_100',
      etk800_differential_R: 'etk800_ev_eaxle_R_dual',
      etk800_ev_motor_R_dual: 'etk800_ev_motor_R_dual_200',
    },
  },
  'rennspecht_8eR_quad': {
    bodyStyle: 'Sedan',
    configType: 'Custom',
    drivetrain: 'AWD',
    power: 1020,
    torque: 1290,
    batteryKwh: 105,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu_alt2',
    isNewStep4: false,
    requiredSlots: {
      etk800_body: 'etk800_body_sedan',
      etk800_fueltank: 'etk800_ev_battery_105_solidstate',
      etk800_differential_F: 'etk800_ev_eaxle_F_dual',
      etk800_ev_motor_F_dual: 'etk800_ev_motor_F_dual_250',
      etk800_differential_R: 'etk800_ev_eaxle_R_dual',
      etk800_ev_motor_R_dual: 'etk800_ev_motor_R_dual_500',
    },
  },
  '858e_drift_EV': {
    bodyStyle: 'Wagon',
    configType: 'Drift',
    drivetrain: 'RWD',
    power: 680,
    torque: 860,
    batteryKwh: 65,
    dse: 'etk800_ev_DSE',
    platePolicy: 'none_alt2',
    isNewStep4: true,
    requiredSlots: {
      etk800_body: 'etk800_body_wagon',
      etk800_fueltank: 'etk800_ev_battery_65_solidstate',
      etk800_differential_F: '',
      etk800_differential_R: 'etk800_ev_eaxle_R_dual',
      etk800_ev_motor_R_dual: 'etk800_ev_motor_R_dual_500',
      etk800_suspension_F: 'etk800_suspension_F_wide',
      etk800_suspension_R: 'etk800_suspension_R_wide',
      etk800_steering_wide: 'etk800_steering_wide_drift',
      etk800_ev_dse_default_mode: 'etk800_ev_default_mode_sport',
    },
  },
  '854e_police_eu': {
    bodyStyle: 'Wagon',
    configType: 'Police',
    drivetrain: 'AWD',
    power: 510,
    torque: 645,
    batteryKwh: 105,
    dse: 'etk800_ev_DSE',
    platePolicy: 'eu',
    isNewStep4: true,
    requiredSlots: {
      etk800_body: 'etk800_body_wagon',
      etk800_fueltank: 'etk800_ev_battery_105_solidstate',
      etk800_differential_F: 'etk800_ev_eaxle_F_single',
      etk800_ev_motor_F: 'etk800_ev_motor_F_125',
      etk800_differential_R: 'etk800_ev_eaxle_R_single',
      etk800_ev_motor_R: 'etk800_ev_motor_R_250',
      etk800_lightbar: 'etk800_lightbar',
      eu_lightbar: 'eu_lightbar_led',
      paint_design: 'etk800_skin_polizei',
      etk800_ev_dse_default_mode: 'etk800_ev_default_mode_sport',
    },
  },
  'kurzschluss_500': {
    bodyStyle: 'Sedan',
    configType: 'Race',
    drivetrain: 'AWD',
    power: 680,
    torque: 1060,
    batteryKwh: 55,
    dse: 'etk800_ev_DSE_track',
    platePolicy: 'none_alt2',
    isNewStep4: false,
    requiredSlots: {},
  },
};

const VALID_ETK800_PAINTS = new Set([
  'Almond Pearl',
  'Black Diamond',
  'Crimson Red',
  'Deep Pink',
  'Electric Blue',
  'Frozen Dust',
  'Gunmetal Gray',
  'Magnetic Red',
  'Mineral Green',
  'Obsidian Gray',
  'Palladium Gray',
  'Scarlet Red',
  'Silica White',
  'Sunset Mica',
  'Technetium',
  'Trance Violet',
]);

function validateV1Step4CatalogContracts(partMeta, officialPcNames, infoPcNames, officialPcObjects, contentCache, errors, warnings) {
  const etkDir = path.join(SRC_DIR, 'vehicles', 'etk800');
  const expectedIds = Object.keys(V1_CATALOG_SPECS);

  if (officialPcNames.size !== expectedIds.length) {
    errors.push(`V1_CATALOG_COUNT: Expected exactly ${expectedIds.length} official .pc configs, found ${officialPcNames.size}.`);
  }
  for (const id of expectedIds) {
    if (!officialPcNames.has(id)) {
      errors.push(`V1_CATALOG_MISSING: Official config '${id}.pc' is missing.`);
    }
    if (!infoPcNames.has(id)) {
      errors.push(`V1_CATALOG_INFO_MISSING: Official metadata 'info_${id}.json' is missing.`);
    }
  }
  for (const foundId of officialPcNames) {
    if (!Object.prototype.hasOwnProperty.call(V1_CATALOG_SPECS, foundId)) {
      errors.push(`V1_CATALOG_UNEXPECTED: Unexpected official config '${foundId}.pc' outside locked 10-config catalog.`);
    }
  }

  for (const [id, spec] of Object.entries(V1_CATALOG_SPECS)) {
    const pcRel = `src/vehicles/etk800/${id}.pc`;
    const pcObj = officialPcObjects.get(pcRel);
    if (pcObj && pcObj.parts) {
      const p = pcObj.parts;
      if (p.etk_DSE !== spec.dse) {
        errors.push(`V1_CFG_DSE: ${pcRel} expected etk_DSE='${spec.dse}', got '${p.etk_DSE}'.`);
      }
      if (Object.prototype.hasOwnProperty.call(p, 'etk800_ev_dse_xc_pack')) {
        errors.push(`V1_CFG_LEGACY_SLOT: ${pcRel} must not include deprecated slot 'etk800_ev_dse_xc_pack'.`);
      }
      if (id === 'kurzschluss_500' && partMeta.has('etk800_ev_power_limit_500kw')) {
        if (p.etk800_ev_dse_power_limiter !== 'etk800_ev_power_limit_500kw') {
          errors.push(`V1_CFG_LIMITER: ${pcRel} must equip 'etk800_ev_power_limit_500kw' in 'etk800_ev_dse_power_limiter'.`);
        }
      }
      if (p.etk800_taillight_L !== 'etk800_taillight_L' || p.etk800_taillight_R !== 'etk800_taillight_R') {
        errors.push(`V1_CFG_TAILLIGHTS: ${pcRel} must use EU taillights ('etk800_taillight_L' / 'etk800_taillight_R').`);
      }
      if (spec.platePolicy === 'eu') {
        if (p.etk800_licenseplate_F !== 'etk800_licenseplate_F_EU' || p.etk800_licenseplate_R !== 'etk800_licenseplate_R_EU') {
          errors.push(`V1_CFG_PLATES: ${pcRel} must use EU front & rear license plates.`);
        }
      } else if (spec.platePolicy === 'eu_alt2') {
        if (p.etk800_licenseplate_F_alt2 !== 'etk800_licenseplate_F_alt2_EU' || p.etk800_licenseplate_R_alt2 !== 'etk800_licenseplate_R_alt2_EU') {
          errors.push(`V1_CFG_PLATES: ${pcRel} must use EU alt2 front & rear license plates.`);
        }
      } else if (spec.platePolicy === 'none_alt2') {
        if (p.etk800_licenseplate_F_alt2 !== '' || p.etk800_licenseplate_R_alt2 !== '') {
          errors.push(`V1_CFG_PLATES: ${pcRel} competition config must have empty front & rear alt2 plates.`);
        }
      }
      for (const [slotName, expectedVal] of Object.entries(spec.requiredSlots)) {
        if (p[slotName] !== expectedVal) {
          errors.push(`V1_CFG_SLOT: ${pcRel} slot '${slotName}' expected '${expectedVal}', got '${p[slotName]}'.`);
        }
      }
      if (!pcObj.vars || pcObj.vars.$fuel !== spec.batteryKwh) {
        errors.push(`V1_CFG_FUEL_VAR: ${pcRel} vars.$fuel expected ${spec.batteryKwh}, got ${pcObj.vars ? pcObj.vars.$fuel : 'missing'}.`);
      }
    }

    const infoPath = path.join(etkDir, `info_${id}.json`);
    const infoText = contentCache.get(infoPath);
    if (infoText) {
      try {
        const info = JSON.parse(infoText);
        if (info.Brand !== 'ETK') errors.push(`V1_INFO_BRAND: info_${id}.json Brand must be 'ETK'.`);
        if (info.Country !== 'Germany') errors.push(`V1_INFO_COUNTRY: info_${id}.json Country must be 'Germany'.`);
        if (!info.Years || typeof info.Years.min !== 'number' || typeof info.Years.max !== 'number' || info.Years.min > info.Years.max) {
          errors.push(`V1_INFO_YEARS: info_${id}.json must declare valid Years { min, max }.`);
        }
        if (typeof info.Population !== 'number' || !Number.isInteger(info.Population) || info.Population < 0) {
          errors.push(`V1_INFO_POPULATION: info_${id}.json Population must be a non-negative integer.`);
        }
        if (info['Body Style'] !== spec.bodyStyle) errors.push(`V1_INFO_BODY: info_${id}.json Body Style expected '${spec.bodyStyle}'.`);
        if (info['Config Type'] !== spec.configType) errors.push(`V1_INFO_TYPE: info_${id}.json Config Type expected '${spec.configType}'.`);
        if (info.Drivetrain !== spec.drivetrain) errors.push(`V1_INFO_DRIVETRAIN: info_${id}.json Drivetrain expected '${spec.drivetrain}'.`);
        if (info.Transmission !== 'Single-Speed') errors.push(`V1_INFO_TRANS: info_${id}.json Transmission must be 'Single-Speed'.`);
        if (info['Fuel Type'] !== 'Battery') errors.push(`V1_INFO_FUEL: info_${id}.json Fuel Type must be 'Battery'.`);
        if (info['Induction Type'] !== 'Electric') errors.push(`V1_INFO_INDUCTION: info_${id}.json Induction Type must be 'Electric'.`);
        if (info.Propulsion !== 'Electric') errors.push(`V1_INFO_PROPULSION: info_${id}.json Propulsion must be 'Electric'.`);
        if (info.Power !== spec.power) errors.push(`V1_INFO_POWER: info_${id}.json Power expected ${spec.power}, got ${info.Power}.`);
        if (info.Torque !== spec.torque) errors.push(`V1_INFO_TORQUE: info_${id}.json Torque expected ${spec.torque}, got ${info.Torque}.`);
        if (typeof info.Weight !== 'number' || info.Weight <= 1000) errors.push(`V1_INFO_WEIGHT: info_${id}.json Weight invalid.`);
        if (typeof info.Value !== 'number' || info.Value <= 0) errors.push(`V1_INFO_VALUE: info_${id}.json Value invalid.`);
        if (!info.Configuration || typeof info.Configuration !== 'string') errors.push(`V1_INFO_CONFIG_NAME: info_${id}.json missing Configuration.`);
        if (!info.Description || typeof info.Description !== 'string') errors.push(`V1_INFO_DESC: info_${id}.json missing Description.`);
        if (!VALID_ETK800_PAINTS.has(info.defaultPaintName1)) {
          errors.push(`V1_INFO_PAINT: info_${id}.json defaultPaintName1 '${info.defaultPaintName1}' is not a valid ETK 800 paint.`);
        }
      } catch {
        // Already reported as INVALID_JSON
      }
    }

    const jpgPath = path.join(etkDir, `${id}.jpg`);
    if (!fs.existsSync(jpgPath)) {
      errors.push(`CONFIG_THUMB_MISSING: Official config '${id}.pc' is missing '${id}.jpg'.`);
    } else {
      const dims = readJpegDimensions(jpgPath);
      if (!dims) {
        errors.push(`CONFIG_THUMB_INVALID: '${id}.jpg' is not a valid JPEG file.`);
      } else {
        if (dims.width !== 800 || dims.height !== 448) {
          errors.push(`CONFIG_THUMB_SIZE: '${id}.jpg' expected 800x448, got ${dims.width}x${dims.height}.`);
        }
        if (dims.bytes >= 2097152) {
          errors.push(`CONFIG_THUMB_BYTES: '${id}.jpg' is ${dims.bytes} bytes (>= 2097152 limit).`);
        }
      }
    }
  }
}

function validateDaeChains(daeText, relPath, errors) {
  if (
    !/xmlns="http:\/\/www\.collada\.org\/2005\/11\/COLLADASchema"/.test(daeText) ||
    !/\bversion="1\.4\.1"/.test(daeText)
  ) {
    errors.push(
      `DAE_COLLADA_VERSION_INVALID: ${relPath} must declare xmlns="http://www.collada.org/2005/11/COLLADASchema" and version="1.4.1" for BeamNG Collada DOM.`
    );
  }
  const imageIds = new Set();
  const effectIds = new Map();
  const materialEffects = [];

  const imgRegex = /<image\b[^>]*\bid="([^"]+)"[^>]*>([\s\S]*?)<\/image>/g;
  let m;
  while ((m = imgRegex.exec(daeText)) !== null) {
    imageIds.add(m[1]);
    const initMatch = m[2].match(/<init_from>([\s\S]*?)<\/init_from>/);
    if (!initMatch || initMatch[1].trim() === '') {
      errors.push(`DAE_IMAGE_EMPTY: ${relPath} image '${m[1]}' has empty <init_from>.`);
    }
  }

  const effRegex = /<effect\b[^>]*\bid="([^"]+)"[^>]*>([\s\S]*?)<\/effect>/g;
  while ((m = effRegex.exec(daeText)) !== null) {
    const effId = m[1];
    const body = m[2];
    const refs = [];
    const surfInitRegex = /<init_from>([\s\S]*?)<\/init_from>/g;
    let im;
    while ((im = surfInitRegex.exec(body)) !== null) {
      const refId = im[1].trim();
      if (refId) refs.push(refId);
    }
    effectIds.set(effId, refs);
  }

  const matRegex = /<material\b[^>]*\bid="([^"]+)"[^>]*>([\s\S]*?)<\/material>/g;
  while ((m = matRegex.exec(daeText)) !== null) {
    const matId = m[1];
    const instMatch = m[2].match(/<instance_effect\b[^>]*\burl="#([^"]+)"/);
    if (!instMatch) {
      errors.push(`DAE_MATERIAL_NO_EFFECT: ${relPath} material '${matId}' is missing <instance_effect url="#...">.`);
    } else {
      materialEffects.push({ matId, effId: instMatch[1] });
    }
  }

  for (const { matId, effId } of materialEffects) {
    if (!effectIds.has(effId)) {
      errors.push(`DAE_BROKEN_EFFECT_REF: ${relPath} material '${matId}' points to missing effect '#${effId}'.`);
      continue;
    }
    for (const imgRef of effectIds.get(effId)) {
      if (!imageIds.has(imgRef)) {
        errors.push(
          `DAE_BROKEN_IMAGE_REF: ${relPath} effect '${effId}' (material '${matId}') references missing image '${imgRef}'.`
        );
      }
    }
  }
}

function validateV1Step3Contracts(contentCache, errors) {
  const readCachedJson = (relPath, tag) => {
    const absPath = path.join(PROJECT_ROOT, relPath);
    const raw = contentCache.get(absPath);
    if (!raw) {
      errors.push(`${tag}_MISSING: Missing required Step 3 file '${relPath}'.`);
      return null;
    }
    try {
      return JSON.parse(raw);
    } catch (err) {
      errors.push(`${tag}_INVALID_JSON: Failed to parse '${relPath}': ${err.message}`);
      return null;
    }
  };

  // 1. Drivetrain BVHTree zero-clip gate
  const dtReport = readCachedJson('docs/validation/bvh_drivetrain_report.json', 'V1_STEP3_BVH_DRIVETRAIN');
  if (dtReport) {
    if (dtReport.status !== 'PASSED' || dtReport.totalOverlaps !== 0 || dtReport.meshCount !== 18) {
      errors.push(
        `V1_STEP3_BVH_DRIVETRAIN_FAIL: Expected status='PASSED', meshCount=18, totalOverlaps=0; got status='${dtReport.status}', meshCount=${dtReport.meshCount}, totalOverlaps=${dtReport.totalOverlaps}.`
      );
    }
    const selfPairs = dtReport.selfPairs || {};
    const expectedPairs = [
      'etk800_ev_eaxle_F_single_mesh__x__etk800_ev_motor_F_100_mesh',
      'etk800_ev_eaxle_F_single_mesh__x__etk800_ev_motor_F_250_mesh',
      'etk800_ev_eaxle_F_dual_mesh__x__etk800_ev_motor_F_dual_200_mesh',
      'etk800_ev_eaxle_F_dual_mesh__x__etk800_ev_motor_F_dual_500_mesh',
      'etk800_ev_eaxle_R_single_mesh__x__etk800_ev_motor_R_100_mesh',
      'etk800_ev_eaxle_R_single_mesh__x__etk800_ev_motor_R_250_mesh',
      'etk800_ev_eaxle_R_dual_mesh__x__etk800_ev_motor_R_dual_200_mesh',
      'etk800_ev_eaxle_R_dual_mesh__x__etk800_ev_motor_R_dual_500_mesh',
    ];
    for (const pk of expectedPairs) {
      if (selfPairs[pk] !== 0) {
        errors.push(`V1_STEP3_SELF_PAIR_OVERLAP: '${pk}' expected 0, got ${selfPairs[pk]}.`);
      }
    }
  }

  // 2. Track Aero BVHTree zero-clip & splitter normal gate
  const trkReport = readCachedJson('docs/validation/bvh_track_aero_report.json', 'V1_STEP3_BVH_TRACK_AERO');
  if (trkReport) {
    if (
      trkReport.status !== 'PASSED' ||
      trkReport.meshCount !== 6 ||
      trkReport.totalOverlaps !== 0 ||
      trkReport.splitterNormalMismatch !== 0
    ) {
      errors.push(
        `V1_STEP3_BVH_TRACK_AERO_FAIL: Expected status='PASSED', meshCount=6, totalOverlaps=0, splitterNormalMismatch=0; got status='${trkReport.status}', meshCount=${trkReport.meshCount}, totalOverlaps=${trkReport.totalOverlaps}, splitterNormalMismatch=${trkReport.splitterNormalMismatch}.`
      );
    }
  }

  // 3. Active Aero BVHTree zero-clip & 145 mm endplate gate
  const actReport = readCachedJson('docs/validation/bvh_active_aero_report.json', 'V1_STEP3_BVH_ACTIVE_AERO');
  if (actReport) {
    if (
      actReport.status !== 'PASSED' ||
      actReport.totalOverlaps !== 0 ||
      typeof actReport.finHeightM !== 'number' ||
      actReport.finHeightM > 0.146
    ) {
      errors.push(
        `V1_STEP3_BVH_ACTIVE_AERO_FAIL: Expected status='PASSED', totalOverlaps=0, finHeightM<=0.146; got status='${actReport.status}', totalOverlaps=${actReport.totalOverlaps}, finHeightM=${actReport.finHeightM}.`
      );
    }
  }

  // 4. Anti-glare satin carbon calibration in etk800_ev_parts.materials.json
  const matsJson = readCachedJson('src/vehicles/etk800/etk800_ev_parts.materials.json', 'V1_STEP3_MATERIALS');
  if (matsJson) {
    const s0 = matsJson.etk800_ev_carbon && Array.isArray(matsJson.etk800_ev_carbon.Stages)
      ? matsJson.etk800_ev_carbon.Stages[0]
      : null;
    if (!s0) {
      errors.push("V1_STEP3_CARBON_MISSING: 'etk800_ev_carbon.Stages[0]' missing in etk800_ev_parts.materials.json.");
    } else {
      if (typeof s0.clearCoatFactor !== 'number' || s0.clearCoatFactor > 0.35) {
        errors.push(`V1_STEP3_CARBON_GLARE: etk800_ev_carbon clearCoatFactor=${s0.clearCoatFactor} must be <= 0.35.`);
      }
      if (typeof s0.clearCoatRoughnessFactor !== 'number' || s0.clearCoatRoughnessFactor < 0.25) {
        errors.push(`V1_STEP3_CARBON_GLARE: etk800_ev_carbon clearCoatRoughnessFactor=${s0.clearCoatRoughnessFactor} must be >= 0.25.`);
      }
      if (typeof s0.metallicFactor !== 'number' || s0.metallicFactor > 0.08) {
        errors.push(`V1_STEP3_CARBON_GLARE: etk800_ev_carbon metallicFactor=${s0.metallicFactor} must be <= 0.08.`);
      }
    }
  }

  // 5. All 4 deliverable DAE files exist and carry <author>Lev00</author>
  const daeRelPaths = [
    'src/vehicles/etk800/etk800_ev_drivetrain.dae',
    'src/vehicles/etk800/etk800_ev_active_aero.dae',
    'src/vehicles/etk800/etk800_ev_track_aero.dae',
    'src/vehicles/etk800/etk800_ev_exterior.dae',
  ];
  for (const rel of daeRelPaths) {
    const txt = contentCache.get(path.join(PROJECT_ROOT, rel));
    if (!txt) {
      errors.push(`V1_STEP3_DAE_MISSING: Missing deliverable DAE '${rel}'.`);
    } else if (!txt.includes('<author>Lev00</author>')) {
      errors.push(`V1_STEP3_DAE_AUTHOR: '${rel}' is missing '<author>Lev00</author>'.`);
    }
  }
}

function validateV1Step6ReleaseContracts(srcFiles, contentCache, errors) {
  // 1. Forbid archive junk inside src/
  const forbiddenNames = new Set(['thumbs.db', '.ds_store']);
  const forbiddenExts = new Set(['.blend', '.blend1', '.bak', '.tmp', '.pyc']);
  for (const filePath of srcFiles) {
    const base = path.basename(filePath).toLowerCase();
    const ext = path.extname(filePath).toLowerCase();
    if (forbiddenNames.has(base) || forbiddenExts.has(ext)) {
      errors.push(`V1_STEP6_SRC_JUNK: Forbidden non-release file in src/: '${toRel(filePath)}'.`);
    }
  }

  // 2. CHANGELOG.md must be finalized (no 'Planned' for [1.0.0])
  const changelogPath = path.join(PROJECT_ROOT, 'CHANGELOG.md');
  const changelogTxt = contentCache.get(changelogPath);
  if (!changelogTxt) {
    errors.push('V1_STEP6_CHANGELOG_MISSING: CHANGELOG.md is missing.');
  } else {
    if (!changelogTxt.includes('## [Unreleased]')) {
      errors.push('V1_STEP6_CHANGELOG_UNRELEASED: CHANGELOG.md must preserve ## [Unreleased] section.');
    }
    if (/## \[1\.0\.0\][^\r\n]*Planned/i.test(changelogTxt)) {
      errors.push('V1_STEP6_CHANGELOG_PLANNED: CHANGELOG.md [1.0.0] must be finalized with release date (not Planned).');
    }
    if (!/## \[1\.0\.0\] - 2026-\d{2}-\d{2}/.test(changelogTxt)) {
      errors.push('V1_STEP6_CHANGELOG_DATE: CHANGELOG.md must declare ## [1.0.0] - YYYY-MM-DD.');
    }
  }

  // 3. docs/RELEASE_NOTES_v1.0.0.md must exist and be lore-clean
  const relNotesPath = path.join(DOCS_DIR, 'RELEASE_NOTES_v1.0.0.md');
  const relNotesTxt = contentCache.get(relNotesPath);
  if (!relNotesTxt) {
    errors.push('V1_STEP6_RELEASE_NOTES_MISSING: docs/RELEASE_NOTES_v1.0.0.md is missing.');
  } else {
    if (/\[TEST\]|\$aeroScale|aeroScale/i.test(relNotesTxt)) {
      errors.push('V1_STEP6_RELEASE_NOTES_TEST: docs/RELEASE_NOTES_v1.0.0.md must not mention [TEST] or aeroScale.');
    }
    const trademarkChecks = [
      { label: 'CATL', re: /catl/i },
      { label: 'Panamera', re: /panamera/i },
      { label: 'FIA', re: /(?:^|[^a-z])fia(?:[^a-z]|$)/i },
      { label: 'GT3', re: /gt3/i },
      { label: 'Porsche', re: /porsche/i },
      { label: 'BMW', re: /(?:^|[^a-z])bmw(?:[^a-z]|$)/i },
      { label: 'Tesla', re: /tesla/i },
    ];
    for (const tm of trademarkChecks) {
      if (tm.re.test(relNotesTxt)) {
        errors.push(`V1_STEP6_RELEASE_NOTES_TRADEMARK: docs/RELEASE_NOTES_v1.0.0.md contains non-lore term '${tm.label}'.`);
      }
    }
  }

  // 4. Required release & QA scripts
  for (const reqScript of ['package_release_zip.ps1', 'run_qa_acceptance.ps1']) {
    if (!fs.existsSync(path.join(SCRIPTS_DIR, reqScript))) {
      errors.push(`V1_STEP6_SCRIPT_MISSING: Missing required script 'scripts/${reqScript}'.`);
    }
  }

  // 5. In-game QA acceptance report (QA-05..QA-09)
  const qaPath = path.join(DOCS_DIR, 'validation', 'qa_acceptance_v1.0.0.json');
  const qaTxt = contentCache.get(qaPath);
  if (!qaTxt) {
    errors.push('V1_STEP6_QA_MISSING: Missing docs/validation/qa_acceptance_v1.0.0.json.');
  } else {
    try {
      const qaObj = JSON.parse(qaTxt);
      if (qaObj.status !== 'PASSED') {
        errors.push(`V1_STEP6_QA_STATUS: qa_acceptance_v1.0.0.json status expected 'PASSED', got '${qaObj.status}'.`);
      }
      if (!Array.isArray(qaObj.beamngLogErrors) || qaObj.beamngLogErrors.length !== 0) {
        errors.push(`V1_STEP6_QA_LOG_ERRORS: qa_acceptance_v1.0.0.json has ${qaObj.beamngLogErrors ? qaObj.beamngLogErrors.length : 'invalid'} beamng.log errors.`);
      }
      const gates = qaObj.gates || {};
      for (const gk of ['QA-05', 'QA-06', 'QA-07', 'QA-08', 'QA-09']) {
        if (!gates[gk] || gates[gk].status !== 'PASSED') {
          errors.push(`V1_STEP6_QA_GATE: Gate '${gk}' expected 'PASSED', got '${gates[gk] ? gates[gk].status : 'missing'}'.`);
        }
      }
    } catch (err) {
      errors.push(`V1_STEP6_QA_JSON: Failed to parse qa_acceptance_v1.0.0.json: ${err.message}`);
    }
  }
}

function runValidation() {
  const errors = [];
  const warnings = [];
  const stats = {
    textFilesChecked: 0,
    bomChecked: 0,
    jsonChecked: 0,
    pcChecked: 0,
    jbeamChecked: 0,
    jbeamPartsFound: 0,
    luaChecked: 0,
    daeChecked: 0,
    personalFilesChecked: 0,
  };

  // 1. Collect all governed text files for UTF-8 / no-BOM check
  const governedFiles = [
    path.join(PROJECT_ROOT, 'RULES.md'),
    path.join(PROJECT_ROOT, 'KURULACAKLAR.md'),
    path.join(PROJECT_ROOT, 'CHANGELOG.md'),
    ...walkFiles(SRC_DIR),
    ...walkFiles(DOCS_DIR),
    ...walkFiles(SCRIPTS_DIR),
  ].filter((p) => fs.existsSync(p));

  const contentCache = new Map();
  for (const filePath of governedFiles) {
    const ext = path.extname(filePath).toLowerCase();
    if (!TEXT_EXTENSIONS.has(ext)) continue;
    stats.textFilesChecked++;
    stats.bomChecked++;
    const decoded = checkUtf8NoBom(filePath, errors);
    if (decoded !== null) {
      contentCache.set(filePath, decoded);
    }
  }

  // 2. Inspect src/ files
  const srcFiles = walkFiles(SRC_DIR);
  const partRegistry = new Map();
  const partMeta = new Map();
  const officialPcNames = new Set();
  const infoPcNames = new Set();
  const officialPcObjects = new Map();

  for (const filePath of srcFiles) {
    const relPath = toRel(filePath);
    const baseName = path.basename(filePath);
    const lowerBase = baseName.toLowerCase();
    const ext = path.extname(filePath).toLowerCase();

    // PWR-13: forbid any file under src/vehicles/common/
    if (relPath.toLowerCase().startsWith('src/vehicles/common/')) {
      errors.push(
        `PWR13_COMMON_FORBIDDEN: '${relPath}' placed under src/vehicles/common/ can leak to other ETK vehicles (use src/vehicles/etk800/).`
      );
    }

    // P15: disallow personal/debug files inside src/
    if (lowerBase.includes('personal') || relPath.toLowerCase().includes('/personal/')) {
      errors.push(`P15_ISOLATION_VIOLATION: Personal file '${relPath}' must not live inside src/.`);
    }

    // QA-02: forbid vanilla core overwrites
    if (FORBIDDEN_VANILLA_BASENAMES.has(lowerBase)) {
      errors.push(`VANILLA_OVERWRITE_FORBIDDEN: '${relPath}' would overwrite a core vanilla ETK 800 file.`);
    }

    const text = contentCache.get(filePath);
    if (text === undefined) continue;

    if (ext === '.json' || ext === '.pc') {
      let parsed = null;
      try {
        parsed = JSON.parse(text);
        if (ext === '.json') stats.jsonChecked++;
        else stats.pcChecked++;
      } catch (err) {
        errors.push(`INVALID_JSON: ${relPath} parse failed: ${err.message}`);
      }

      if (relPath.startsWith('src/vehicles/etk800/') && !relPath.includes('/gauges_screen/')) {
        if (ext === '.pc') {
          officialPcNames.add(baseName.slice(0, -3));
          if (parsed) officialPcObjects.set(relPath, parsed);
        } else if (baseName.startsWith('info_') && ext === '.json') {
          infoPcNames.add(baseName.slice(5, -5));
        }
      }
    } else if (ext === '.jbeam') {
      stats.jbeamChecked++;
      const cleaned = stripCommentsAndValidateDelimiters(text, relPath, errors);
      if (cleaned !== null) {
        extractJbeamParts(cleaned, text, relPath, partRegistry, partMeta, errors);
      }
    } else if (ext === '.lua') {
      stats.luaChecked++;
      validateLuaFile(text, relPath, errors);
    } else if (ext === '.dae') {
      stats.daeChecked++;
      validateDaeChains(text, relPath, errors);
    }
  }

  stats.jbeamPartsFound = partRegistry.size;

  validateBatteryAndPowertrainContracts(partMeta, officialPcObjects, errors);
  validateFazCContracts(partMeta, contentCache, errors);
  validateFazDContracts(partMeta, errors);
  validateFazEContracts(partMeta, contentCache, errors);
  validateTrackPrototypeContracts(partMeta, officialPcObjects, contentCache, errors);
  validateV1Step1Contracts(srcFiles, partMeta, contentCache, officialPcNames, errors);
  validateV1Step2Contracts(partMeta, officialPcObjects, contentCache, errors);
  validateV1Step3Contracts(contentCache, errors);
  validateV1Step4CatalogContracts(partMeta, officialPcNames, infoPcNames, officialPcObjects, contentCache, errors, warnings);
  validateV1Step6ReleaseContracts(srcFiles, contentCache, errors);

  // Verify 1:1 matching between .pc and info_*.json in src/vehicles/etk800/
  for (const pcName of officialPcNames) {
    if (!infoPcNames.has(pcName)) {
      errors.push(`CONFIG_PAIR_MISSING: Official config '${pcName}.pc' is missing 'info_${pcName}.json'.`);
    }
  }
  for (const infoName of infoPcNames) {
    if (!officialPcNames.has(infoName)) {
      errors.push(`CONFIG_PAIR_MISSING: Info file 'info_${infoName}.json' has no matching '${infoName}.pc'.`);
    }
  }

  // 3. P15 check on personal/ directory
  const personalFiles = walkFiles(PERSONAL_DIR);
  for (const pf of personalFiles) {
    const ext = path.extname(pf).toLowerCase();
    if (TEXT_EXTENSIONS.has(ext)) {
      checkUtf8NoBom(pf, errors);
    }
    const base = path.basename(pf);
    if (ext === '.pc') {
      stats.personalFilesChecked++;
      const stem = base.slice(0, -3);
      if (officialPcNames.has(stem)) {
        errors.push(`P15_COLLISION: Personal config '${toRel(pf)}' shares name with official config '${stem}.pc'.`);
      }
    }
  }

  if (srcFiles.filter((f) => path.basename(f) !== '.gitkeep').length === 0) {
    warnings.push('SRC_EMPTY: No deliverable mod files in src/ yet (expected in Stage 01 before Stage 02/03).');
  }

  const report = {
    timestamp: new Date().toISOString(),
    status: errors.length === 0 ? 'PASSED' : 'FAILED',
    stats,
    errors,
    warnings,
  };

  fs.mkdirSync(path.dirname(REPORT_PATH), { recursive: true });
  fs.writeFileSync(REPORT_PATH, JSON.stringify(report, null, 2) + '\n', { encoding: 'utf8' });

  console.log(`LOCAL VALIDATION ${report.status}`);
  console.log(
    `Checked: text=${stats.textFilesChecked}, json=${stats.jsonChecked}, pc=${stats.pcChecked}, jbeam=${stats.jbeamChecked} (parts=${stats.jbeamPartsFound}), lua=${stats.luaChecked}, dae=${stats.daeChecked}, personalPc=${stats.personalFilesChecked}`
  );
  if (warnings.length > 0) {
    for (const w of warnings) console.log(`WARN: ${w}`);
  }
  if (errors.length > 0) {
    for (const e of errors) console.error(`ERROR: ${e}`);
    process.exit(1);
  }
  console.log(`Report saved: ${REPORT_PATH}`);
}

runValidation();
