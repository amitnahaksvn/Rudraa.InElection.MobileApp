# iOS: from bundle ID to App Store review

The full path Civix took to its first App Store submission (1.0.21, build 45,
submitted 16 October 2026), written so it can be repeated or renewed without
rediscovering anything. [store-release.md](store-release.md) is the shorter
overview of both stores; [push-notifications.md](push-notifications.md) covers
push in depth.

No secret values are in this file. They all live in `~/civix-signing/` on
Pavan's Mac, which has its own README listing each file. Steps marked
**(browser)** have no API and must be done by hand.

## 0. What you need

| | |
|---|---|
| Apple Developer Program | Individual membership of Pavan Kota, Team ID `PDBY98SCNB` |
| App Store Connect role | Account Holder or Admin |
| Bundle ID | `com.ampa.civix`. `com.civix.app` is owned by another team, so Apple refuses it. Android is `in.civix.app` |
| Mac | Xcode (26.5 used), Flutter 3.38.8, Ruby with the `xcodeproj` gem (comes with CocoaPods), Python 3 |
| Signing folder | `~/civix-signing/` (see its README) |
| Azure CLI | logged in to the Pay-As-You-Go subscription, for the API and website |

## 1. App Store Connect API key (browser, once)

Everything after this step runs through the API with this key.

1. App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys → **+**.
2. Name it, give it the **Admin** role, generate.
3. Download `AuthKey_<KEY_ID>.p8`. **Apple lets you download it once.** Put it in `~/civix-signing/`.
4. Note the Key ID and the Issuer ID shown above the key list.

Current key: `5CFQ88D552`. Lost key → revoke it and repeat this step, then rerun
step 3 and update the three `APPSTORE_API_*` GitHub secrets.

## 2. App record in App Store Connect (browser, once)

The API cannot create an app.

1. App Store Connect → Apps → **+** → New App.
2. Platform iOS; Name **Civix: Beyond the Headlines**; Primary language English (U.S.);
   Bundle ID `com.ampa.civix`; SKU `civix-ios`; User Access Full Access.

The app's Apple ID is `6816576981`. If the bundle ID is not in the dropdown, run step 3 first (it registers it), then come back.

## 3. Bundle ID, certificate and profile (script)

```bash
cd ~/civix-signing
ruby setup_signing.rb <KEY_ID> <ISSUER_ID>
```

`setup_signing.rb` checks the key, registers `com.ampa.civix` if needed, warns if
the app record from step 2 is missing, creates an **Apple Distribution**
certificate from a fresh private key (exported as `dist_cert.p12` with a random
password, SHA1/3DES so macOS `security import` accepts it), creates an **App
Store** provisioning profile for it, and writes every value to `secrets/`.

Then, **(browser)** in the developer portal → Identifiers → `com.ampa.civix`:

1. Turn on **Push Notifications** and **Associated Domains**, save.
2. Profiles → the "Civix App Store CI …" profile → Edit → Save, to regenerate it
   with the new capabilities. Download it into `~/civix-signing/`, then
   `base64 -i <file>.mobileprovision > secrets/IOS_PROVISIONING_PROFILE_BASE64`.

A profile made before push was enabled fails to sign with an `aps-environment`
error. The certificate and profile both expire **27 September 2027**; repeat
this step before then.

## 4. Push: APNs key into Firebase (browser, once)

1. Developer portal → Keys → **+** → enable Apple Push Notifications service → download `AuthKey_<ID>.p8` (once only). Current key: `89G8XDQAF4`.
2. Firebase console → project `civix-45bf2` → Project settings → Cloud Messaging →
   Apple app configuration → upload the key with its Key ID and Team ID.
3. The API's Firebase service account key is already in Key Vault `kv-civix`
   (`PushNotifications--FirebaseCredentialsJson`) and in `~/civix-signing/`.

## 5. GitHub secrets for CI

```bash
cd ~/civix-signing
for n in APPSTORE_API_KEY_ID APPSTORE_API_ISSUER_ID APPSTORE_API_PRIVATE_KEY \
         IOS_DIST_CERT_P12_BASE64 IOS_DIST_CERT_PASSWORD IOS_PROVISIONING_PROFILE_BASE64; do
  gh secret set "$n" -R amitnahaksvn/Rudraa.InElection.MobileApp < "secrets/$n"
done
```

GitHub secrets cannot be read back, so `~/civix-signing/` is the only readable
copy. `gh` may report `admin:false` for Pavan; `gh secret set` works anyway.

## 6. Things the review needs to reach

Do these before the first submission; they stay in place after.

| | Where | Check |
|---|---|---|
| Privacy policy | `https://www.civixapp.in/privacy.html`, from repo `amitnahaksvn/Civix.WebSite` | opens, names AmPa and `admin@ampalab.com` |
| In-app privacy link | the app opens `$kBaseUrl/legal/privacy`. The API serves it only when App Service `rudraa-webapi` has `Legal__Operator` and `Legal__ContactEmail` set; otherwise 404 | `curl -I …/legal/privacy` → 200 |
| Demo sign-in | App Service settings `DemoLogin__PhoneNumber` / `DemoLogin__Code` → Key Vault `kv-civix`. Signs in without SMS | sign in with it on the release build |
| Account deletion | in app: You → Delete account | |
| Universal links | `…/.well-known/apple-app-site-association` lists `PDBY98SCNB.com.ampa.civix` | `curl` it |

The website deploys from GitHub Actions on push to `main`. Without Actions minutes, deploy it by hand:

```bash
TOKEN=$(az staticwebapp secrets list -n civix-website -g civix --query properties.apiKey -o tsv)
npx @azure/static-web-apps-cli deploy <folder with the site files> --deployment-token "$TOKEN" --env production
```

The website's README says resource group `rg-AmPa`; the real one is **`civix`**.

## 7. Build and upload

### With CI

Tag a commit on `main`: `git tag v1.0.22 && git push origin v1.0.22`.
`.github/workflows/ios-testflight.yml` builds and uploads with the tag as the
version and the run number as the build number.

### From the Mac (no Actions minutes)

```bash
zsh ~/civix-signing/tools/ios_release.sh 1.0.22 46
```

It does what the workflow does: imports the certificate into a temporary
keychain, installs the profile, switches the Runner Release config to manual
signing (reverted at the end), builds the IPA with `flutter build ipa`, uploads
it with `xcrun altool` and the API key, and cleans up.

- **Version** (`1.0.22`) must be higher than the last version sent for review.
- **Build number** (`46`) must be higher than every earlier upload of that
  version. CI numbers come from the run number, so pick one above the latest CI
  run (`gh run list -w "iOS TestFlight" -L 1`) or CI's next upload of the same
  version will be rejected as a duplicate.
- Tag the commit you built (`git tag -a v1.0.22 <sha>`), so a later manual CI
  run picks up the right version name.

The build shows in TestFlight after Apple processes it (10–30 minutes). Check:
`python ~/civix-signing/tools/audit.py` lists builds with `VALID` once ready.

## 8. The listing (script)

```bash
cd ~/civix-signing/tools
../.venv/bin/python fill.py     # categories, text, URLs, age rating, version + build, review info
../.venv/bin/python price.py    # free, all territories (first release only)
../.venv/bin/python upload.py   # screenshots
../.venv/bin/python audit.py    # confirm
```

For a new version, App Store Connect needs a new version record first (browser:
the **+** next to iOS App, or the API). Then update the IDs at the top of
`fill.py` and `upload.py`: `audit.py` prints them.

What 1.0.21 was submitted with:

| Field | Value |
|---|---|
| Name | Civix: Beyond the Headlines |
| Subtitle | Indian politics, in context |
| Category | News; secondary Reference |
| Description, keywords, promo text, review notes | `tools/listing.py` |
| Support and marketing URL | `https://www.civixapp.in/` |
| Privacy policy URL | `https://www.civixapp.in/privacy.html` |
| Copyright | 2026 AmPa |
| Content rights | Contains third-party content (news headlines and photos) |
| Price / availability | Free; all 175 territories; new territories automatically |
| Release | Automatically after approval |

### Age rating

Everything **None** / **No**, except:

| Question | Answer | Why |
|---|---|---|
| Realistic violence | Infrequent/Mild | political news reports violence |
| Mature or suggestive themes | Infrequent/Mild | same |
| Unrestricted web access | **Yes** | the article WebView (`article_web_page.dart`) lets readers follow any link |

That gives **17+**. Restricting the WebView to the publisher's site would allow
"No" and a lower rating.

### App Review information

- Sign-in required: **No** (every feature works as a guest).
- Contact: Pavan Kota, phone and email in `fill.py`.
- Notes: how to use the demo sign-in (10 digits after the fixed +91, then the
  code; values in `~/civix-signing/secrets/DEMO_LOGIN_*`), where Delete account
  is, and that Civix is not affiliated with the Election Commission, the
  government or any party.

### Screenshots

Only the 6.9" iPhone size is required (1320×2868; the app is iPhone-only and
portrait). They are taken from the real app against the live API:

```bash
xcrun simctl boot "iPhone 17 Pro Max"
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/store_screenshots_test.dart -d <simulator id>
```

PNGs land in `build/screenshots/`. Convert to RGB (App Store rejects alpha),
copy the chosen ones to `~/civix-signing/app-store/screenshots-6.9/`, run
`upload.py`. Order used: feed → story so far → summary event → Explore →
parties → party page → map.

Pick frames by eye:

- No publisher branding or watermarks on photos (an Indian Express "explained" image was removed).
- No photos of private individuals, such as an arrested person in a crime story.
- No red-and-yellow overflow stripes. They are debug-only, but mean the release build cuts text. The summary covers overflow on the 6.9" screen (October 2026), so they were left out.

## 9. App Privacy (browser)

App Store Connect → App Privacy → Get Started → "Yes, we collect data". Tick
the types below, then for each: purpose **App Functionality**, linked as shown,
**not** used for tracking. Then **Publish**. Keep it in step with
`ios/Runner/PrivacyInfo.xcprivacy` and the website policy.

| Type | What in Civix | Linked |
|---|---|---|
| Name | profile | Yes |
| Email Address | optional reply address on feedback | Yes |
| Phone Number | sign-in | Yes |
| Other User Contact Info | social handles | Yes |
| Sensitive Info | party affiliation (Apple counts political opinion as sensitive) | Yes |
| Customer Support | feedback messages | Yes |
| User ID | the account | Yes |
| Device ID | FCM push token, only when alerts are on | No |
| Product Interaction | likes and saves | Yes |
| Other Data | gender, date of birth | Yes |

## 10. Submit (browser)

1. Apps → Civix → the version under iOS App. Check no field shows a warning
   and the build is attached.
2. Choose the release option (automatic or manual).
3. **Add for Review** → **Submit**.

`audit.py` then shows `WAITING_FOR_REVIEW`. Review usually takes 1–2 days;
questions arrive in App Review (Resolution Center) and by email to the account.
News apps need a permit in China mainland; without one, Apple keeps the app off
that storefront.

## Renewal and loss

| When | Do |
|---|---|
| Before **27 Sep 2027** | Rerun step 3 (new certificate + profile), regenerate the profile with push (step 3, browser part), then step 5 |
| API key lost or leaked | Revoke it, step 1, update `APPSTORE_API_*` secrets and `~/civix-signing/secrets/` |
| APNs key lost | Create a new one (step 4) and upload it to Firebase |
| `~/civix-signing/` lost | All of the above. Back the folder up. |
