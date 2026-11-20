# Projects Backup

Archives of active workspace projects (source code, configs, git history, and local databases).

## Included Projects:
- `antigravity/` (RealTimeObjectTracker, penpot, goofy-euclid, splendid-franklin, clever-kepler) - split into 45MB parts to respect GitHub limits.
- `Apex/` (TypeScript / Next / React app source and configs)
- `course/` (Course repository source and documentation)
- `energy-tracker/` (Rust performance & energy tracking tool)
- `Topcoat-Shadcn/` (UI components and Tailwind setups)
- `zuppy/` (Rust command runner, local db, and sources)
- `lvkit/` (Downloads toolkit archive)

## Restoration:
To restore all projects on a new machine:
```bash
chmod +x restore_projects.sh
./restore_projects.sh
```
All projects will be unpacked directly into your home directory (`~/<project>` and `~/Downloads/lvkit`).
