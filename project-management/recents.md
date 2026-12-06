# Recents — what to do next

Newest session on top. Each entry lists the date and PC, what was done, and **what to do next**. `/recent` reads this file.
Claude adds an entry at the end of every session (before the last commit). Keep about the last 10 entries and delete older ones.

---

## 2026-12-06 — main PC (no API keys here)

**Done:** tracker phone (D-104), camo ladder of 58 camos (D-105), 3D camo preview (D-106), Story mode Chapter 1 "The Hollow
Bell" (D-107), 58 generated camo textures plus camo rework part 1 (D-108). All pushed to GitHub (`831d9f4`).

**Next (on the other PC, which has the keys):**
1. `git pull`, then check that `ROBLOX_API_KEY` and `SKETCHFAB_API_TOKEN` are set.
2. **D-108 part 2, camo textures:**
   - Upload the 58 images in `content/camos/png/`.
   - Fill `IDS` in `implementation/shared/CamoTextures.luau`. If a Decal id does not work as a Texture, look up the real image id with InsertService when the game starts.
3. **D-108 part 2, guns:**
   - Find better Sketchfab gun models and show them to the owner.
   - Upload them with their textures working.
   - Record every asset in `content/asset-register.md`.
4. **Check in game:** rebuild `builds/all-maps.rbxlx`. Check the camos in game and in the CAMOS gunsmith preview, plus the phone and Story mode. None of this has been checked in Studio yet.
5. **Next feature:** ask the owner which big one comes next (list in `project-management/next-10-steps.md`): Chapter 2 on Zone-7, escape ending, lore collectibles, ping wheel, friends and spectating, or map bosses.

**Notes:**
- Pushing from the main PC fails with an SSL certificate error. Fix it with `git config --global http.sslBackend schannel`.
- The Roblox Studio MCP timed out all session.
