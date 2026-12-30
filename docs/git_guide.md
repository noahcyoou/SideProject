# Git guide

Git keeps the history of the project. GitHub keeps a copy online.

## Words to know

- **Commit**: a save point with a short message. You can return to it later.
- **Push**: send your commits to GitHub.
- **Pull**: get the newest commits from GitHub.

## Daily routine

Save everything in Godot first (Ctrl+Shift+S saves all scenes).

1. Before working, get the latest version:

   ```powershell
   git pull
   ```

2. After a small piece of work, see what changed:

   ```powershell
   git status
   ```

3. Choose what goes in the commit (`.` means everything here):

   ```powershell
   git add .
   ```

4. Create the save point:

   ```powershell
   git commit -m "Add player movement"
   ```

5. Send it to GitHub:

   ```powershell
   git push
   ```

## Good habits

- Commit when something works, even if it is small.
- Say what the commit does: "Add mining sound", not "stuff".
- Commit the `.uid` and `.import` files that Godot creates. Godot needs them.
- Do not commit `.godot/`. It is a cache, and `.gitignore` already skips it.
- Move and rename game files inside Godot, so it can update the links between them.
