import fs from "node:fs";
import path from "node:path";
import type { GeneratedArtifact } from "../../../core/src/types/host.js";
import type { CanonicalSkill } from "../../../core/src/types/skill.js";

function toPosix(value: string) {
  return value.split(path.sep).join(path.posix.sep);
}

function resolveSkillAsset(sourceDir: string, asset: string) {
  const resolved = path.resolve(sourceDir, asset);
  const relative = path.relative(sourceDir, resolved);

  if (!relative || relative.startsWith(`..${path.sep}`) || path.isAbsolute(relative)) {
    throw new Error(`Skill asset must stay inside its skill directory: ${asset}`);
  }

  if (!fs.existsSync(resolved) || !fs.statSync(resolved).isFile()) {
    throw new Error(`Skill asset is missing or is not a file: ${asset}`);
  }

  return { resolved, relative };
}

export function generateSkillAssetArtifacts(skill: CanonicalSkill, targetDir: string): GeneratedArtifact[] {
  if (!skill.sourceDir || !skill.assets?.length) return [];

  return skill.assets.map((asset) => {
    const { resolved, relative } = resolveSkillAsset(skill.sourceDir as string, asset);
    return {
      path: `${targetDir}/${toPosix(relative)}`,
      kind: "skill" as const,
      content: fs.readFileSync(resolved, "utf8"),
    };
  });
}
