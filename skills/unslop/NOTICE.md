# Notice

This skill is a modified copy of **unslop** by Damir Sokolovsky ([@heydamir](https://x.com/heydamir)).

- Source: https://github.com/heydamir/unslop
- Copied from commit `896748a3220f50b16070b065941d9abba9e9b4f3`
- Licence: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/) (CC BY 4.0). Changes were made, as listed below.

## Changes made for Yaup (ticket #82)

- `SKILL.md`: added the "Yaup rules" section (registered checkout, plan approval before edits, no Git, no package installs, no paid or external calls without approval, scratch files in `/private/tmp/unslop/`).
- `SKILL.md`: step 4 now puts the audit and direction into the Yaup plan and requires approval; removed the "skip the wait if the user said to just do it" shortcut.
- `SKILL.md`: step 1 requires the registered checkout and treats live pages and screenshots as read-only audit references saved to `/private/tmp/unslop/`; screenshots only if Playwright is already installed. The upstream fallback of rebuilding and redesigning a page from a live link or screenshot is removed.
- `SKILL.md`: image generation happens only with the user's approval for that run; added two checklist items for the plan and for approvals.
- `SKILL.md`: removed the "Story video" section and step 8 (needs ffmpeg and Playwright); the `description` no longer promises generated visuals; added source and adaptation metadata.
- `references/visuals.md`: the "Generate it" section requires approval of provider, prompt, size and cost, and no longer suggests connecting services.
- `references/refs.md`: removed the story video row and the link to `examples/dashboard.html`.

## Not imported

`scripts/story.mjs`, `scripts/story-path.mjs`, `refs/story-dashboard-frames.webp`, `examples/`, `test/`, `.claude-plugin/`, `CITATION.cff` and the upstream README.

## Unmodified

`scripts/snapshot.mjs`, `agents/openai.yaml`, the other `references/*.md` files and the reference images are as upstream.
