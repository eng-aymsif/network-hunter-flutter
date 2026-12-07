---
description: Permanent Git, branching, GitHub Release formatting (with RTL Arabic), and Android APK Release Assets rules for Network Hunter Flutter.
---

# Network Hunter Flutter — Agent Rules

## 1. Git Commits & Branching Workflow

Whenever the user asks to commit changes, create a release branch, merge, or push to GitHub:

1. **Group Commits by Feature/Function (Conventional Commits):**
   - Split changes into clean, atomic commits grouped by functional area (`chore(deps)`, `build(android)`, `feat(...)`, `fix(...)`, `refactor(...)`, `test`, `docs(github)`, `chore(release)`).
   - Ensure the codebase compiles at every step and run `flutter analyze` and `flutter test` before tagging or pushing.
2. **Branching Model:**
   - Default local development branch: `develop`.
   - Production branch: `main`.
   - Release line branches: `version-1`, `version-2`, `version-3`, `version-N` (aligned with major release lines).
   - Workflow for a new release:
     1. Commit all feature/refactor/test changes on `develop`.
     2. Update `README.md` (features, architecture, branching table) and `CHANGELOG.md` (`docs(github)`).
     3. Bump `version:` in `pubspec.yaml` (`chore(release): bump version to X.Y.Z+N`).
     4. Verify with `flutter analyze` and `flutter test`.
     5. Create or update the release branch (`git branch version-N develop`).
     6. Fast-forward merge `develop` into `main` (`git checkout main; git merge --ff-only develop`).
     7. Create an annotated tag (`git tag -a vX.Y.Z -m "Release vX.Y.Z - ..."`).
     8. Push `develop`, `main`, `version-N`, and the tag `vX.Y.Z` to `origin`.
     9. Return the working copy to `develop`.

---

## 2. Android Release APK Assets (Mandatory on GitHub Releases)

Whenever creating or publishing a GitHub Release (`vX.Y.Z`):

1. **Always build fresh Release APKs AFTER bumping `pubspec.yaml`:**
   ```powershell
   flutter build apk --split-per-abi
   ```
   - Never upload stale APKs from an older `versionName`/`versionCode`, and never upload `app-debug.apk` to a production release.
2. **Rename APKs professionally and generate `SHA256SUMS.txt`:**
   - Stage copies outside the Git working tree (or in a temporary folder) with the exact naming convention:
     - `NetworkHunter-vX.Y.Z-arm64-v8a.apk`
     - `NetworkHunter-vX.Y.Z-armeabi-v7a.apk`
     - `NetworkHunter-vX.Y.Z-x86_64.apk`
     - `SHA256SUMS.txt` (lowercase SHA-256 hash followed by two spaces and the filename)
3. **Upload all 4 files as GitHub Release Assets:**
   ```powershell
   gh release upload vX.Y.Z `
     "<stage>\NetworkHunter-vX.Y.Z-arm64-v8a.apk" `
     "<stage>\NetworkHunter-vX.Y.Z-armeabi-v7a.apk" `
     "<stage>\NetworkHunter-vX.Y.Z-x86_64.apk" `
     "<stage>\SHA256SUMS.txt" `
     --clobber
   ```
4. **Verify** uploaded assets with `gh release view vX.Y.Z --json assets`.

---

## 3. GitHub Release Notes Structure (Detailed Bilingual + Arabic RTL)

Every GitHub Release must follow this exact detailed structure (modeled after `eng-aymsif/parcel` releases), with **exact commit/file metrics** from `git rev-list --count` and `git diff --shortstat`, and the entire Arabic section wrapped in `<div dir="rtl">...</div>` so Arabic renders right-to-left on GitHub:

1. **Release Title:** `vX.Y.Z` (concise tag title, with the full headline inside the body `# 🚀 Network Hunter Flutter vX.Y.Z — ...`).
2. **English Section:**
   - Headline (`# 🚀 Network Hunter Flutter vX.Y.Z — ...`) + blockquote metadata (`Release Type`, `Branch`, `Previous`, `Tag`, concise 1-sentence summary).
   - `## 📊 Summary` table (`Version`, `Previous`, `Compare Diff`, `Release Type`, `Branch`, `Commits`, `Files`, `Breaking Changes`, `APK Assets`).
   - `## ✨ Highlights` (numbered, concise technical subsections covering each major feature/refactor/fix).
   - `## 🔧 Detailed Changes` with Markdown tables for:
     - `### New Files` (`File` | `Purpose`)
     - `### Modified Files` (`File` | `Component / Symbol` | `Change and reason`)
     - `### Removed Files & Dependencies` (when applicable)
   - `## 📦 Release Assets (Android APKs)` table (`File` | `ABI` | `Size` | `SHA-256`).
   - `## 🚀 Upgrade & Installation Guide` (clear commands / Android Debug vs. Release preservation steps).
   - `## ✅ Verification` (exact `flutter analyze` / `flutter test` commands + manual verification checklist).
3. **Separator:**
   ```markdown
   ---
   ---
   ```
4. **Arabic Section (MUST be wrapped in `<div dir="rtl">` ... `</div>`):**
   - `# 🇸🇦 توثيق بالعربية — الإصدار vX.Y.Z` + blockquote metadata.
   - `## 📊 ملخص الإصدار` table.
   - `## 🌟 أبرز مميزات وتحديثات الإصدار` (numbered list).
   - `## ✨ المميزات والإصلاحات التفصيلية` (bulleted list).
   - `## 📦 ملفات التثبيت المرفقة (Android APKs)` table.
   - `## ⚠️ ملاحظات الترقية والحفاظ على البيانات` (upgrade/breaking notes if any).
   - `## ✅ التحقق` (verification steps in Arabic).
   - Close with `</div>`.
