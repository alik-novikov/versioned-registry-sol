# Deployment checklist

Run through this list before a registry instance is treated as live.

## Before deploying

1. Confirm the compiler version is at or above 0.8.20 and that optimiser settings
   are recorded alongside the artifact.
2. Decide the admin account. It is immutable, so a wrong address means a redeploy.
3. Compile locally and store the artifact from `tools/compile.py --out artifacts`.
4. Compare the ABI hash against the previous release when upgrading an instance.

## After deploying

1. Call `keyCount()` and `versionCount(key)` on a known key to confirm the address.
2. Write one throwaway record and read it back through `get(key, 1)`.
3. Verify `latestVersion` returns zero for an untouched key.
4. Record the deployment block so indexers can start from a fixed height.

## Operational notes

- `freeze()` stops writes but leaves every read path open; announce it in advance.
- Keep the admin key on a separate account from the writing service.
- Re-running `tools/compile.py --check` after a redeploy catches ABI drift early.
- Never reuse a registry address for a second logical dataset.
