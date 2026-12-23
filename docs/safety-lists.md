# Safety lists

The app ships with a small list of reported platforms
(`data/safety_pack.json`). Once a signing key exists, it can also download
a list of phone numbers people have complained about.

## How it works

1. `.github/workflows/safety-lists.yml` runs each weekday. It downloads
   the last 30 days of FTC Do Not Call complaint files, which are public
   domain.
2. `tools/safety_pack/build_pack.py` keeps numbers with at least three
   complaints, removes every official number in
   `engine/lib/src/directory.dart`, and adds the reviewed platform list.
3. It stops, and the old list stays up, if there are too few files, too
   few numbers, or a sudden change in size.
4. The list is signed (ECDSA P-256, SHA-256) and pushed to the
   `data-pack` branch as `pack.json` and `pack.sig`.
5. The app downloads both files, checks the signature with Android's own
   `java.security.Signature`, refuses anything older than what it has, and
   saves it privately. The signature is checked again on every start.

A list can only add warnings. It cannot mark anything official, change a
rule, or replace the model.

## What the lists are not

- FTC complaints are not verified, and callers fake numbers. The app says
  "people have reported this number", never "this is a scammer".
- Platform names come from state regulators' complaint trackers. The
  complaints are the consumers' own and have not been proven.

## One-time setup (repository owner)

1. On your own computer:

   ```bash
   pip install cryptography
   python tools/safety_pack/make_key.py lists-key.pem
   ```

   It prints the public key.
2. GitHub → Settings → Secrets and variables → Actions:
   - secret `SAFETY_LISTS_PRIVATE_KEY`: the whole contents of
     `lists-key.pem`
   - variable `WIREBRAKE_LISTS_KEY`: the printed public key
3. Keep one offline copy of `lists-key.pem` and delete the rest. Never
   commit it.
4. Run the "Safety lists" workflow once by hand and read its output.
5. Build the app again. The key is compiled in, so builds made before
   step 2 keep their built-in lists.

If the key leaks: remove the secret, delete the `data-pack` branch, make a
new key, and release a new build. Old builds keep trusting the old key.

## Adding a platform

Edit `data/safety_pack.json` and copy it to `app/assets/safety_pack.json`
(a test fails if they differ). Add only names published by a regulator,
and put that regulator in `source`.
